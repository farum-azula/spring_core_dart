// The scan of the `@Mapper` classes: each becomes a bean made as its
// generated class when its library is scanned (so the core checks it with
// the others), and its methods are planned once every library is (the
// beans its expressions name are known then).
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';
import 'package:spring_core_dart_generator/src/core/spel/spel_beans.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_placements.dart';
import 'package:spring_core_dart_generator/src/mapping/method_planners.dart';
import 'package:spring_core_dart_generator/src/mapping/method_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// Reads the mappers of a module.
final class MapperScanner {
  /// The scanner of [scan]'s module.
  MapperScanner(this.scan);

  /// The module's scan.
  final ModuleScan scan;

  MappingModuleModel get _model => MappingModuleModel.of(scan.module);

  /// Whether [element] is a mapper, whose bean this part makes; a class
  /// that cannot be one is claimed too (its placement fails the build), so
  /// the core does not read it as a component.
  bool claim(ClassElement element) {
    if (!mapperChecker.hasAnnotationOf(element)) {
      return false;
    }
    if (mapperClassProblem(element) != null) {
      return true;
    }
    final model = MapperModel(element, '_\$${element.name}Impl');
    // Its methods are `ValueConverter` beans, unless it says otherwise:
    // the context then has a `conversionService` expressions may name.
    final converters = ConstantReader(
      mapperChecker.firstAnnotationOf(element),
    ).peek('converters');
    if (converters == null || converters.isNull || converters.boolValue) {
      scan.module.valueConverters = true;
    }
    scan.collectErrors(() => _superConstructor(model));
    _model.mappers.add(model);
    scan.addGeneratedBean(element, MapperCreation(model));
    return true;
  }

  // The constructor the generated class calls: the unnamed one, or the
  // only public generative one.
  void _superConstructor(MapperModel model) {
    final element = model.element;
    if (element.isInterface) {
      return;
    }
    final generative = [
      for (final constructor in element.constructors)
        if (!constructor.isFactory && constructor.isPublic) constructor,
    ];
    final chosen =
        generative
            .where((c) => c.name == null || c.name == '' || c.name == 'new')
            .firstOrNull ??
        (generative.length == 1 ? generative.single : null);
    if (chosen == null) {
      throw InvalidGenerationSource(
        generative.isEmpty
            ? '@Mapper on ${element.name}: the generated implementation '
                  'extends it, and it has no public generative constructor. '
                  'Add one, or declare it `abstract interface class`.'
            : '@Mapper on ${element.name}: the generated implementation '
                  'extends it, and it has several named constructors '
                  '(${generative.map((c) => c.name).join(', ')}). Add an '
                  'unnamed one, or keep one.',
        element: element,
      );
    }
    final parameters = <ProxyParameter>[];
    for (final (index, parameter) in chosen.formalParameters.indexed) {
      if (parameter.isOptionalPositional) {
        throw InvalidGenerationSource(
          '@Mapper on ${element.name}: its constructor has the optional '
          'positional parameter ${parameter.displayName}, which the '
          'generated constructor cannot forward after the beans it takes. '
          'Make it named or required.',
          element: chosen,
        );
      }
      parameters.add(
        ProxyParameter(
          name: parameter.isNamed ? parameter.name! : 'p$index',
          type: parameter.type,
          isNamed: parameter.isNamed,
          isRequired: parameter.isRequired,
        ),
      );
    }
    model
      ..superConstructor = chosen
      ..superParameters = parameters
      ..superArguments = scan.constructorArguments(chosen);
  }

  /// Plans the methods of the module's mappers, once every library is
  /// scanned; their expressions may name the module's beans and
  /// [otherBeans] (the context's own, those of the starters).
  void planModule([Map<String, SpelBean> otherBeans = const {}]) {
    final beans = {for (final bean in scan.module.beans) bean.name: bean};
    for (final model in _model.mappers) {
      scan.collectErrors(() => _planMapper(model, beans, otherBeans));
    }
    scan.collectErrors(_checkCycles);
  }

  void _planMapper(
    MapperModel model,
    Map<String, BeanModel> beans,
    Map<String, SpelBean> otherBeans,
  ) {
    final element = model.element;
    final annotation = mapperChecker.firstAnnotationOf(element)!;
    var options = MapperOptions.defaults;
    final configType = ConstantReader(annotation).peek('config')?.typeValue;
    if (configType != null) {
      final configElement = configType.element;
      final config = configElement == null
          ? null
          : mapperConfigChecker.firstAnnotationOf(configElement);
      if (config == null) {
        throw InvalidGenerationSource(
          '@Mapper(config: ${configType.getDisplayString()}) on '
          '${element.name}: ${configType.getDisplayString()} has no '
          '@MapperConfig. Add @MapperConfig(...) to it.',
          element: element,
        );
      }
      options = MapperOptions.read(config).over(options);
    }
    options = MapperOptions.read(annotation).over(options);
    final scope = MapperScope(
      scan: scan,
      model: model,
      options: options,
      beans: beans,
      otherBeans: otherBeans,
    );
    _readMethods(scope);
    final abstract = _abstractMethods(element);
    final hierarchy = [element.thisType, ...element.allSupertypes];
    final inherited = _Inheritance(scope, abstract);
    for (final method in abstract) {
      scan.collectErrors(() {
        try {
          _planMethod(scope, method, hierarchy, inherited);
        } on MappingProblem catch (problem) {
          throw InvalidGenerationSource(problem.message, element: method);
        }
      });
    }
    scope.warnings.forEach(log.warning);
  }

  // The methods values may go through, and the helper methods: the
  // mapper's and those of the classes it uses.
  void _readMethods(MapperScope scope) {
    final element = scope.element;
    void read(InterfaceType type, String? receiver) {
      for (final method in publicMethodsOf(type)) {
        final candidate = MappingMethod(
          method,
          receiver,
          type.element.displayName,
        );
        if (helperMethodCheckers.any(
          (c) => c.hasAnnotationOf(method.baseElement),
        )) {
          scope.helpers.add(candidate);
        } else if (_convertsOne(method)) {
          scope.methods.add(candidate);
        }
      }
    }

    read(element.thisType, null);
    for (final used in scope.options.uses) {
      if (used.element == element) {
        throw InvalidGenerationSource(
          '@Mapper on ${element.name} lists itself in uses:; its own methods '
          'are used without it. Remove it.',
          element: element,
        );
      }
      if (used.element.isPrivate) {
        throw InvalidGenerationSource(
          '@Mapper on ${element.name}: ${used.element.name} of uses: is '
          'private, and the generated class lives in another library. Make '
          'it public.',
          element: element,
        );
      }
      read(used, scope.useField(used));
    }
  }

  // Whether [method] turns one value into another: one source (besides
  // the context parameters), a result, no `@MappingTarget`, no type
  // parameters.
  static bool _convertsOne(MethodElement method) {
    if (method.returnType is VoidType || method.typeParameters.isNotEmpty) {
      return false;
    }
    var sources = 0;
    for (final parameter in method.formalParameters) {
      if (mappingTargetChecker.hasAnnotationOf(parameter.baseElement)) {
        return false;
      }
      if (!mappingContextChecker.hasAnnotationOf(parameter.baseElement)) {
        if (parameter.isOptional && !parameter.isRequired) {
          continue;
        }
        sources++;
      }
    }
    return sources == 1;
  }

  // The methods the generated class implements: those without a body in
  // the class and its superclasses.
  List<MethodElement> _abstractMethods(ClassElement element) {
    final type = element.thisType;
    final library = element.library;
    final result = <MethodElement>[];
    for (final method in publicMethodsOf(type)) {
      // A helper without a body fails its placement.
      if (helperMethodCheckers.any(
        (c) => c.hasAnnotationOf(method.baseElement),
      )) {
        continue;
      }
      final concrete = element.isInterface
          ? null
          : type.lookUpMethod(method.name!, library, concrete: true);
      if (concrete == null || concrete.isAbstract) {
        result.add(method);
      } else if (element.isInterface) {
        result.add(method);
      }
    }
    if (element.isInterface) {
      final withBody = [
        for (final method in result)
          if (!method.isAbstract) method.name,
      ];
      if (withBody.isNotEmpty) {
        throw InvalidGenerationSource(
          '@Mapper on ${element.name}: an interface class is implemented, '
          'so its methods with a body (${withBody.join(', ')}) would have '
          'to be written again. Declare it `abstract class ${element.name}`, '
          'whose implementation extends it.',
          element: element,
        );
      }
    }
    for (final current in [type, ...type.allSupertypes]) {
      if (current.isDartCoreObject) {
        continue;
      }
      for (final accessor in [...current.getters, ...current.setters]) {
        if (accessor.isStatic || accessor.isPrivate || !accessor.isAbstract) {
          continue;
        }
        final name = accessor.name!;
        final implemented = accessor is GetterElement
            ? type.lookUpGetter(name, library, concrete: true)
            : type.lookUpSetter(name, library, concrete: true);
        if (element.isInterface ||
            implemented == null ||
            implemented.isAbstract) {
          throw InvalidGenerationSource(
            '@Mapper on ${element.name}: ${accessor.displayName} is an '
            'abstract ${accessor is GetterElement ? 'getter' : 'setter'}, '
            'and the build writes mapping methods only. Give it a body, '
            'or make it a method.',
            element: accessor,
          );
        }
      }
    }
    return result;
  }

  void _planMethod(
    MapperScope scope,
    MethodElement method,
    List<InterfaceType> hierarchy,
    _Inheritance inherited,
  ) {
    final display = '${scope.name}.${method.name}';
    if (method.typeParameters.isNotEmpty) {
      throw MappingProblem(
        '$display is generic, and the build writes one mapping per type. '
        'Declare a method for each type, without type parameters.',
      );
    }
    scan.requireDefinedSignature(method);
    final result = method.returnType;
    if (result is InterfaceType &&
        (result.isDartAsyncFuture || result.isDartAsyncFutureOr)) {
      throw MappingProblem(
        '$display returns ${show(result)}; a mapping runs at once. Return '
        '${show(result.typeArguments.single)}.',
      );
    }
    final sources = <FormalParameterElement>[];
    final contexts = <FormalParameterElement>[];
    final targets = <FormalParameterElement>[];
    for (final parameter in method.formalParameters) {
      final name = parameter.name;
      if (name == null || name.isEmpty || name == '_') {
        throw MappingProblem(
          '$display: a parameter has no name, and the mappings name the '
          'parameters. Name it.',
        );
      }
      if (mappingTargetChecker.hasAnnotationOf(parameter)) {
        targets.add(parameter);
      } else if (mappingContextChecker.hasAnnotationOf(parameter)) {
        contexts.add(parameter);
      } else {
        sources.add(parameter);
      }
    }
    if (targets.length > 1) {
      throw MappingProblem(
        '$display has several @MappingTarget() parameters '
        '(${targets.map((t) => t.name).join(', ')}); an update has one '
        'target.',
      );
    }
    if (sources.isEmpty) {
      throw MappingProblem(
        '$display has no source parameter, so there is nothing to map. '
        'Take the value to map (a parameter without @MappingTarget or '
        '@MappingContext).',
      );
    }
    final target = targets.firstOrNull;
    if (result is VoidType && target == null) {
      throw MappingProblem(
        '$display returns nothing and has no @MappingTarget() parameter, '
        'so its result would be lost. Return the target type, or mark the '
        'parameter to update with @MappingTarget().',
      );
    }
    final member = scan.proxyMember(
      method,
      hierarchy,
      scope.element.name!,
    );
    if (member == null) {
      throw MappingProblem(
        '$display: its types or default values cannot be written in the '
        'generated library (a private type, a private constant). Make '
        'them public.',
      );
    }
    final beanAnnotation = beanMappingChecker.firstAnnotationOf(method);
    final beanReader = ConstantReader(beanAnnotation);
    final options = beanAnnotation == null
        ? scope.options
        : MapperOptions.read(beanAnnotation).over(scope.options);
    List<String> strings(String name) => [
      for (final value
          in beanReader.peek(name)?.listValue ?? const <DartObject>[])
        ?value.toStringValue(),
    ];
    final beanMapping = beanAnnotation == null
        ? const BeanMappingModel()
        : BeanMappingModel(
            ignoreByDefault:
                beanReader.peek('ignoreByDefault')?.boolValue ?? false,
            ignoreUnmappedSourceProperties: strings(
              'ignoreUnmappedSourceProperties',
            ),
            qualifiedByName: strings('qualifiedByName'),
          );
    final methodScope = MethodScope(
      mapper: scope,
      method: method,
      member: member,
      sources: sources,
      target: target,
      contexts: contexts,
      options: options,
      beanMapping: beanMapping,
      mappings: inherited.mappingsOf(method),
      valueMappings: [
        for (final annotation in valueMappingChecker.annotationsOf(method))
          ValueMappingModel(
            ConstantReader(annotation).read('source').stringValue,
            ConstantReader(annotation).read('target').stringValue,
          ),
      ],
    );
    final body = planMethod(methodScope);
    scope.model.methods.add(MapperMethodPlan(method, member, body));
    if (options.converters ?? true) {
      if (_converter(methodScope) case final converter?) {
        scope.model.converters.add(converter);
      }
    }
  }

  // The method as a `ValueConverter` bean, when it is one: one source and
  // nothing else, a result, no name (a named method is chosen on purpose),
  // and a source of the application's own (a converter from `String` or
  // `int` would take over the application's conversions of those).
  MapperConverter? _converter(MethodScope scope) {
    final method = scope.method;
    if (scope.target != null ||
        scope.contexts.isNotEmpty ||
        scope.sources.length != 1 ||
        method.formalParameters.length != 1 ||
        method.returnType is VoidType ||
        namesOf(method).isNotEmpty) {
      return null;
    }
    final source = scope.mapper.nonNull(scope.source.type);
    final target = scope.mapper.nonNull(method.returnType);
    if (!_ownType(source) || _hasTypeParameter(target)) {
      return null;
    }
    return MapperConverter(method.name!, source, target);
  }

  static bool _ownType(DartType type) => switch (type) {
    InterfaceType(:final element, :final typeArguments) =>
      !element.library.isInSdk || typeArguments.any(_ownType),
    RecordType() => false,
    _ => false,
  };

  static bool _hasTypeParameter(DartType type) =>
      type is TypeParameterType ||
      (type is InterfaceType && type.typeArguments.any(_hasTypeParameter));

  // Mappers that use each other cannot be made: each needs the other in
  // its constructor.
  void _checkCycles() {
    final mappers = {
      for (final model in _model.mappers) model.element: model,
    };
    final edges = <ClassElement, List<ClassElement>>{
      for (final model in _model.mappers)
        model.element: [
          for (final dependency in model.dependencies)
            if (dependency.point.type.element case final ClassElement used
                when mapperChecker.hasAnnotationOf(used))
              used,
        ],
    };
    final reported = <ClassElement>{};
    for (final start in mappers.keys) {
      final path = _cycle(start, edges, [start]);
      if (path == null || path.any(reported.contains)) {
        continue;
      }
      reported.addAll(path);
      final names = [...path, start].map((e) => e.name).join(' -> ');
      scan.collectErrors(
        () => throw InvalidGenerationSource(
          '@Mapper on ${start.name}: the mappers use each other ($names), '
          'so none can be made first. Move the methods they share into a '
          'mapper that uses neither.',
          element: start,
        ),
      );
    }
  }

  List<ClassElement>? _cycle(
    ClassElement start,
    Map<ClassElement, List<ClassElement>> edges,
    List<ClassElement> path,
  ) {
    for (final next in edges[path.last] ?? const <ClassElement>[]) {
      if (next == start) {
        return path;
      }
      if (path.contains(next)) {
        continue;
      }
      if (_cycle(start, edges, [...path, next]) case final found?) {
        return found;
      }
    }
    return null;
  }
}

// The `@PropertyMapping`s of each method: its own over those it inherits
// (`@InheritConfiguration`) or inverts (`@InheritInverseConfiguration`).
final class _Inheritance {
  _Inheritance(this.scope, this.methods);

  final MapperScope scope;
  final List<MethodElement> methods;
  final _resolved = <MethodElement, List<PropertyMappingModel>>{};
  final _resolving = <MethodElement>{};

  String _display(MethodElement method) => '${scope.name}.${method.name}';

  List<PropertyMappingModel> mappingsOf(MethodElement method) {
    if (_resolved[method] case final done?) {
      return done;
    }
    if (!_resolving.add(method)) {
      throw MappingProblem(
        '${_display(method)} inherits its configuration from itself, '
        'through @InheritConfiguration. Break the loop.',
      );
    }
    final own = <String, PropertyMappingModel>{};
    for (final annotation in propertyMappingChecker.annotationsOf(method)) {
      final mapping = PropertyMappingModel.read(annotation, method);
      if (own.containsKey(mapping.target)) {
        throw MappingProblem(
          '${_display(method)}: two @PropertyMapping of target '
          "'${mapping.target}'. Keep one.",
        );
      }
      own[mapping.target] = mapping;
    }
    final result = <String, PropertyMappingModel>{};
    if (inheritConfigurationChecker.firstAnnotationOf(method)
        case final annotation?) {
      final name = ConstantReader(annotation).peek('name')?.stringValue;
      final from = _choose(method, name, inverse: false);
      final parameter = _sourceOf(from)?.name;
      final mine = _sourceOf(method)?.name;
      for (final mapping in mappingsOf(from)) {
        result[mapping.target] = _renamed(mapping, parameter, mine, method);
      }
    }
    if (inheritInverseChecker.firstAnnotationOf(method)
        case final annotation?) {
      final name = ConstantReader(annotation).peek('name')?.stringValue;
      final from = _choose(method, name, inverse: true);
      for (final mapping in mappingsOf(from)) {
        if (mapping.inverse case final inverse?) {
          result[inverse.target] = inverse;
        }
      }
    }
    result.addAll(own);
    _resolving.remove(method);
    return _resolved[method] = result.values.toList();
  }

  // [mapping] of another method, its source path starting with that
  // method's parameter [from] renamed to [to].
  PropertyMappingModel _renamed(
    PropertyMappingModel mapping,
    String? from,
    String? to,
    MethodElement method,
  ) {
    final source = mapping.source;
    final renamed =
        source != null &&
            from != null &&
            to != null &&
            (source == from || source.startsWith('$from.'))
        ? '$to${source.substring(from.length)}'
        : source;
    return PropertyMappingModel(
      method: method,
      target: mapping.target,
      source: renamed,
      ignore: mapping.ignore,
      constant: mapping.constant,
      defaultValue: mapping.defaultValue,
      expression: mapping.expression,
      defaultExpression: mapping.defaultExpression,
      conditionExpression: mapping.conditionExpression,
      dateFormat: mapping.dateFormat,
      numberFormat: mapping.numberFormat,
      qualifiedByName: mapping.qualifiedByName,
      conditionQualifiedByName: mapping.conditionQualifiedByName,
      nullValuePropertyMappingStrategy:
          mapping.nullValuePropertyMappingStrategy,
      nullValueCheckStrategy: mapping.nullValueCheckStrategy,
    );
  }

  FormalParameterElement? _sourceOf(MethodElement method) => method
      .formalParameters
      .where(
        (p) =>
            !mappingTargetChecker.hasAnnotationOf(p) &&
            !mappingContextChecker.hasAnnotationOf(p),
      )
      .firstOrNull;

  // The target type of [method]: its `@MappingTarget`'s, else its result.
  DartType _targetOf(MethodElement method) => scope.nonNull(
    method.formalParameters
            .where((p) => mappingTargetChecker.hasAnnotationOf(p))
            .firstOrNull
            ?.type ??
        method.returnType,
  );

  MethodElement _choose(
    MethodElement method,
    String? name, {
    required bool inverse,
  }) {
    final annotation = inverse
        ? '@InheritInverseConfiguration'
        : '@InheritConfiguration';
    final ts = scope.typeSystem;
    final source = _sourceOf(method);
    final sourceType = source == null ? null : scope.nonNull(source.type);
    final targetType = _targetOf(method);
    bool fits(MethodElement other) {
      final otherSource = _sourceOf(other);
      if (otherSource == null || sourceType == null) {
        return false;
      }
      final otherSourceType = scope.nonNull(otherSource.type);
      final otherTarget = _targetOf(other);
      return inverse
          ? otherSourceType == targetType && otherTarget == sourceType
          : ts.isSubtypeOf(sourceType, otherSourceType) &&
                ts.isSubtypeOf(targetType, otherTarget);
    }

    final others = [
      for (final other in methods)
        if (other != method) other,
    ];
    if (name != null) {
      final named = others.where((o) => o.name == name).firstOrNull;
      if (named == null) {
        final closest = closestName(name, [for (final o in others) o.name!]);
        throw MappingProblem(
          "${_display(method)}: $annotation(name: '$name'): the mapper has "
          'no mapping method of that name'
          '${closest == null ? '' : "; did you mean '$closest'?"}',
        );
      }
      if (!fits(named)) {
        throw MappingProblem(
          "${_display(method)}: $annotation(name: '$name'): $name maps "
          '${_signature(named)}, which does not fit ${_signature(method)}'
          '${inverse ? ' turned round' : ''}.',
        );
      }
      return named;
    }
    final fitting = others.where(fits).toList();
    if (fitting.length == 1) {
      return fitting.single;
    }
    final from = sourceType == null ? '?' : show(sourceType);
    final to = show(targetType);
    throw MappingProblem(
      fitting.isEmpty
          ? '${_display(method)}: $annotation, and no other mapping method '
                'maps ${inverse ? '$to to $from' : '$from to $to'}. '
                'Remove it, or declare that method.'
          : '${_display(method)}: $annotation, and several methods fit: '
                '${fitting.map((m) => m.name).join(', ')}. Choose one: '
                "$annotation(name: '${fitting.first.name}').",
    );
  }

  String _signature(MethodElement method) =>
      '${_sourceOf(method)?.type.getDisplayString() ?? '?'} to '
      '${_targetOf(method).getDisplayString()}';
}
