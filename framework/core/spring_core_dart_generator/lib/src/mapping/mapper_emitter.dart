// Writes what the scan of the mappers planned: each mapper's generated
// class, the creation of its bean, and a `ValueConverter` bean per method
// that is a converter too.
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';

/// Writes the mappers of one module.
final class MapperEmitter {
  /// The writer of [model] in [emission].
  const MapperEmitter(this.emission, this.model);

  /// The module's emission.
  final ModuleEmission emission;

  /// The module's mappers.
  final MappingModuleModel model;

  /// The generated classes.
  Iterable<Spec> classes() => [
    for (final mapper in model.mappers) _class(mapper),
  ];

  /// `_$OrderMapperImpl(r.dependency<CustomerMapper>(), ...)`.
  Expression creation(MapperModel mapper) {
    final (positional, named) = emission.arguments(
      MapperCreation(mapper).arguments,
      mapper.element,
    );
    return refer(mapper.className).newInstance(positional, named);
  }

  /// A `ValueConverter` bean per converter method, under the conditions of
  /// its mapper's bean.
  Iterable<Expression> converterDefinitions() sync* {
    for (final mapper in model.mappers) {
      if (mapper.converters.isEmpty) {
        continue;
      }
      final bean = emission.module.beans
          .where(
            (b) => switch (b.creation) {
              MapperCreation(model: final m) => m == mapper,
              _ => false,
            },
          )
          .firstOrNull;
      if (bean == null) {
        continue;
      }
      for (final converter in mapper.converters) {
        yield _converter(mapper, bean, converter);
      }
    }
  }

  Expression _converter(
    MapperModel mapper,
    BeanModel bean,
    MapperConverter converter,
  ) {
    final element = mapper.element;
    final source = emission.anyType(converter.source, element);
    final target = emission.anyType(converter.target, element);
    final generic = emission.spring('ValueConverter');
    final type = TypeReference(
      (t) => t
        ..symbol = generic.symbol
        ..url = generic.url
        ..types.addAll([source, target]),
    );
    final method = mapper.methods
        .firstWhere((m) => m.method.name == converter.method)
        .method;
    final mapperBean = refer('r')
        .property('dependency')
        .call(
          [],
          {'qualifier': emission.string(bean.name)},
          [emission.type(mapper.element.thisType, element)],
        );
    final Expression convert;
    if (method.returnType.nullabilitySuffix == NullabilitySuffix.question) {
      convert = emission.closure(
        ['source'],
        mapperBean
            .property(converter.method)
            .call([refer('source')])
            .nullChecked
            .code,
        lambda: true,
      );
    } else {
      convert = mapperBean.property(converter.method);
    }
    return emission
        .spring('BeanDefinition')
        .newInstance(
          [],
          {
            'name': emission.string('${bean.name}#${converter.method}'),
            'source': emission.string('${bean.source}.${converter.method}'),
            'types': literalList([type, generic]),
            if (bean.conditions.isNotEmpty)
              'conditions': literalList([
                for (final condition in bean.conditions)
                  emission.condition(condition, element),
              ]),
            'create': emission.closure(
              ['r'],
              type.property('of').call([convert]).code,
              lambda: true,
            ),
          },
          [type],
        );
  }

  Class _class(MapperModel mapper) {
    final element = mapper.element;
    final type = element.thisType;
    final isInterface = mapper.superConstructor == null;
    return Class(
      (c) => c
        ..docs.add(
          '/// The implementation of [${element.name}] the build writes '
          'from its mappings.',
        )
        ..modifier = ClassModifier.final$
        ..name = mapper.className
        ..extend = isInterface ? null : emission.type(type, element)
        ..implements.addAll([if (isInterface) emission.type(type, element)])
        ..constructors.add(_constructor(mapper))
        ..fields.addAll([
          for (final dependency in mapper.dependencies)
            Field(
              (f) => f
                ..modifier = FieldModifier.final$
                ..name = dependency.name
                ..type = dependency.provider
                    ? _provider(emission.anyType(dependency.type, element))
                    : emission.anyType(dependency.type, element),
            ),
          for (final field in mapper.fields)
            Field(
              (f) => f
                ..static = true
                ..modifier = FieldModifier.final$
                ..name = field.name
                ..type = field.type(_code(mapper, const []))
                ..assignment = field.value(_code(mapper, const [])).code,
            ),
        ])
        ..methods.addAll([
          for (final plan in mapper.methods) _method(mapper, plan),
        ]),
    );
  }

  // `ObjectProvider<type>`.
  Reference _provider(Reference type) {
    final provider = emission.spring('ObjectProvider');
    return TypeReference(
      (t) => t
        ..symbol = provider.symbol
        ..url = provider.url
        ..types.add(type),
    );
  }

  Constructor _constructor(MapperModel mapper) {
    Parameter forwarded(ProxyParameter parameter) => Parameter(
      (p) => p
        ..name = parameter.name
        ..toSuper = true
        ..named = parameter.isNamed
        ..required = parameter.isNamed && parameter.isRequired,
    );
    final name = mapper.superConstructor?.name;
    return Constructor(
      (k) => k
        ..requiredParameters.addAll([
          for (final dependency in mapper.dependencies)
            Parameter(
              (p) => p
                ..name = dependency.name
                ..toThis = true,
            ),
          for (final parameter in mapper.superParameters)
            if (!parameter.isNamed) forwarded(parameter),
        ])
        ..optionalParameters.addAll([
          for (final parameter in mapper.superParameters)
            if (parameter.isNamed) forwarded(parameter),
        ])
        ..initializers.addAll([
          if (name != null && name.isNotEmpty && name != 'new')
            refer('super').property(name).call([]).code,
        ]),
    );
  }

  MappingCode _code(MapperModel mapper, Iterable<String> taken) =>
      MappingCode(emission, mapper.element, LocalNames(taken));

  Method _method(MapperModel mapper, MapperMethodPlan plan) {
    final element = mapper.element;
    final member = plan.member;
    final parameters = member.parameters;
    final code = _code(mapper, [for (final p in parameters) p.name]);
    final body = plan.body(code);
    return Method(
      (m) => m
        ..annotations.add(refer('override'))
        ..returns = emission.anyType(member.returnType, element)
        ..name = member.name
        ..requiredParameters.addAll([
          for (final parameter in parameters)
            if (!parameter.isNamed && parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..optionalParameters.addAll([
          for (final parameter in parameters)
            if (parameter.isNamed || !parameter.isRequired)
              emission.parameter(parameter, element),
        ])
        ..body = Block.of(body),
    );
  }
}
