// What the planning of one abstract method of a mapper reads: its
// parameters by role (sources, the `@MappingTarget`, the
// `@MappingContext`s), its options over the mapper's, its
// `@PropertyMapping`s (its own and those it inherits) and
// `@ValueMapping`s.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_model.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// One `@ValueMapping` of an enum method.
final class ValueMappingModel {
  /// [source] mapped to [target].
  const ValueMappingModel(this.source, this.target);

  /// A constant's name, or one of `MappingConstants`.
  final String source;

  /// A constant's name, or `<NULL>` or `<THROW_EXCEPTION>`.
  final String target;
}

/// The `@BeanMapping` of a method, beside the options it shares with
/// `@Mapper`.
final class BeanMappingModel {
  /// The options as given.
  const BeanMappingModel({
    this.ignoreByDefault = false,
    this.ignoreUnmappedSourceProperties = const [],
    this.qualifiedByName = const [],
  });

  /// Whether only the targets of a `@PropertyMapping` are set.
  final bool ignoreByDefault;

  /// Source properties the unmapped-source check leaves out.
  final List<String> ignoreUnmappedSourceProperties;

  /// The names of the lifecycle methods and of the element method (of a
  /// collection method) to use.
  final List<String> qualifiedByName;
}

/// The planning of one abstract method of a mapper.
final class MethodScope {
  /// The plan of [method] (with the signature [member]) of [mapper].
  MethodScope({
    required this.mapper,
    required this.method,
    required this.member,
    required this.sources,
    required this.target,
    required this.contexts,
    required this.options,
    required this.beanMapping,
    required this.mappings,
    required this.valueMappings,
  });

  /// The mapper.
  final MapperScope mapper;

  /// The method.
  final MethodElement method;

  /// Its signature, as the override repeats it.
  final ProxyMember member;

  /// The parameters values are read from.
  final List<FormalParameterElement> sources;

  /// The `@MappingTarget` parameter, for an update.
  final FormalParameterElement? target;

  /// The `@MappingContext` parameters.
  final List<FormalParameterElement> contexts;

  /// The method's options, the mapper's beneath.
  final MapperOptions options;

  /// Its `@BeanMapping`.
  final BeanMappingModel beanMapping;

  /// Its `@PropertyMapping`s, the inherited ones included.
  final List<PropertyMappingModel> mappings;

  /// Its `@ValueMapping`s.
  final List<ValueMappingModel> valueMappings;

  /// `OrderMapper.toView`, for messages.
  String get display => '${mapper.name}.${method.name}';

  /// The declared result.
  DartType get returnType => method.returnType;

  /// Whether the result may be `null`.
  bool get returnsNullable => isNullable(returnType);

  /// The single source; a [MappingProblem] when there are several.
  FormalParameterElement get source => sources.length == 1
      ? sources.single
      : throw MappingProblem(
          '$display takes ${sources.length} sources '
          '(${sources.map((s) => s.name).join(', ')}); this kind of '
          'mapping reads one. Keep one source, or map into a class.',
        );

  /// The context parameters as values to pass on.
  List<ContextValue> get contextValues => [
    for (final context in contexts) ContextValue(context.name!, context.type),
  ];

  /// The helper methods of the mapper, of the classes it uses and of the
  /// context parameters' types.
  late final List<MappingMethod> helpers = [
    ...mapper.helpers,
    for (final context in contexts)
      if (mapper.nonNull(context.type) case final InterfaceType type)
        for (final method in _publicMethods(type))
          if (helperMethodCheckers.any(
            (c) => c.hasAnnotationOf(method.baseElement),
          ))
            MappingMethod(method, context.name, type.element.displayName),
  ];

  /// A conversion from [source] (never `null`) to [target]; [exceptSelf]
  /// leaves this method out of the methods it may call (a method whose
  /// result is its whole conversion).
  ConversionRequest request(
    DartType source,
    DartType target, {
    String? dateFormat,
    String? numberFormat,
    List<String> qualifiedByName = const [],
    bool exceptSelf = false,
  }) => ConversionRequest(
    typeSystem: mapper.typeSystem,
    typeProvider: mapper.typeProvider,
    source: mapper.nonNull(source),
    target: target,
    methods: [
      for (final candidate in mapper.methods)
        if (!exceptSelf || candidate.method.baseElement != method.baseElement)
          candidate,
    ],
    contexts: contextValues,
    patterns: mapper.pattern,
    dateFormat: dateFormat,
    numberFormat: numberFormat,
    qualifiedByName: qualifiedByName,
  );

  /// `if (a == null) return null;` (or the default) for sources that are
  /// all `null`, when there are nullable ones; [empty] gives the default
  /// result for `returnDefault`, `null` when the method has none and goes
  /// on with `null` sources. Whether the single source is known non-null
  /// after it is [guardsSource].
  List<Code> nullGuard(
    MappingCode code, {
    Expression Function(MappingCode code)? empty,
  }) {
    final nullable = [
      for (final source in sources)
        if (isNullable(source.type)) source,
    ];
    if (nullable.isEmpty || nullable.length != sources.length) {
      return const [];
    }
    final condition = nullable
        .map((s) => refer(s.name!).equalTo(literalNull))
        .reduce((a, b) => a.and(b));
    final Code result;
    if (target case final target?) {
      result = returnType is VoidType
          ? const Code('return;')
          : refer(target.name!).returned.statement;
    } else if (options.nullValueMappingStrategy == NullResult.returnDefault &&
        empty != null) {
      result = empty(code).returned.statement;
    } else {
      result = literalNull.returned.statement;
    }
    return [
      const Code('if ('),
      condition.code,
      const Code(') {'),
      result,
      const Code('}'),
    ];
  }

  /// Whether [nullGuard] returns for `null` sources, so a single source is
  /// non-null after it.
  bool get guardsSource =>
      sources.length == 1 &&
      isNullable(sources.single.type) &&
      (target != null ||
          options.nullValueMappingStrategy != NullResult.returnDefault);

  /// Fails when [nullGuard] would return `null` from a method whose result
  /// may not be `null`.
  void checkNullResult({required bool hasDefault}) {
    if (target != null || returnsNullable) {
      return;
    }
    final nullable = [
      for (final source in sources)
        if (isNullable(source.type)) source.name,
    ];
    if (nullable.isEmpty || nullable.length != sources.length) {
      return;
    }
    if (options.nullValueMappingStrategy == NullResult.returnDefault &&
        hasDefault) {
      return;
    }
    throw MappingProblem(
      '$display: ${nullable.join(' and ')} may be null, and then the '
      'method returns null (nullValueMappingStrategy returnNull), but it '
      'returns ${show(returnType)}. Return ${show(returnType)}?, make the '
      'source non-null, or set nullValueMappingStrategy: '
      'NullValueMappingStrategy.returnDefault.',
    );
  }
}

/// The public instance methods of [type] and its supertypes, the first
/// declaration of a name winning.
List<MethodElement> publicMethodsOf(InterfaceType type) => _publicMethods(type);

List<MethodElement> _publicMethods(InterfaceType type) {
  final methods = <String, MethodElement>{};
  for (final current in [type, ...type.allSupertypes]) {
    if (current.isDartCoreObject) {
      continue;
    }
    for (final method in current.methods) {
      final name = method.name;
      if (name == null ||
          method.isStatic ||
          method.isPrivate ||
          method.isOperator) {
        continue;
      }
      methods.putIfAbsent(name, () => method);
    }
  }
  return methods.values.toList();
}
