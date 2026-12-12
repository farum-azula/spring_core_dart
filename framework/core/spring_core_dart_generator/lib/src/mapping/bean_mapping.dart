// A mapping method into a class or a record: each property of the target
// (the constructor's parameters first, then its setters) gets the value
// of its `@PropertyMapping` (a source path, a constant, an expression) or
// of the source property of its name, converted to its type, with the
// fallbacks for a `null` source and the conditions. Then the lifecycle
// methods around it, and the checks of what stays unmapped.
//
// ```dart
// // Input:
// @PropertyMapping(target: 'customerName', source: 'customer.name')
// @PropertyMapping(target: 'currency', defaultValue: 'EUR')
// OrderView toView(Order order);
//
// // Output:
// @override
// OrderView toView(Order order) => OrderView(
//   id: order.id,
//   customerName: order.customer.name,
//   currency: order.currency ?? 'EUR',
// );
// ```
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart' hide RecordType;
import 'package:source_gen/source_gen.dart' show TypeChecker;
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/mapping/constant_values.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_expressions.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/method_planners.dart';
import 'package:spring_core_dart_generator/src/mapping/method_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// A class (by its constructor and setters), a record, or the
/// `@MappingTarget` of an update.
final class BeanPlanner implements MethodPlanner {
  /// The planner.
  const BeanPlanner();

  @override
  BodyCode? plan(MethodScope scope) {
    final mapper = scope.mapper;
    final target = scope.target;
    final targetType = mapper.nonNull(target?.type ?? scope.returnType);
    if (target != null) {
      if (targetType is! InterfaceType || isValueType(targetType)) {
        throw MappingProblem(
          '${scope.display}: the @MappingTarget ${target.name} is '
          '${showOne(target.type)}, which has no properties to set. Update a '
          'class with setters (or a List, Set or Map).',
        );
      }
      final result = scope.returnType;
      if (result is! VoidType &&
          !mapper.typeSystem.isSubtypeOf(targetType, result)) {
        throw MappingProblem(
          '${scope.display}: an update returns its @MappingTarget '
          '${target.name}, ${showOne(targetType)}, or nothing (void); it '
          'returns ${show(result)}.',
        );
      }
    } else if (targetType is! RecordType &&
        (targetType is! InterfaceType || isValueType(targetType))) {
      return null;
    }
    return _BeanMapping(scope, targetType).plan();
  }
}

// What a property gets.
final class _ValuePlan {
  _ValuePlan.always(this.always)
    : read = null,
      readNullable = false,
      convert = null,
      fallback = null,
      condition = null;

  _ValuePlan.sourced({
    required this.read,
    required this.readNullable,
    required this.convert,
    required this.fallback,
    required this.condition,
  }) : always = null;

  // A value set as it is (a constant, an expression).
  final ValueCode? always;

  // The source value.
  final ValueCode? read;
  final bool readNullable;

  // Its conversion; `null` for the value as it is.
  final Convert? convert;

  // The value for a `null` source (or a condition that is false); `null`
  // to leave the property as it is (a setter only).
  final ValueCode? fallback;

  // A condition of the non-null value.
  final Expression Function(MappingCode code, Expression value)? condition;

  bool get _isNullFallback => fallback == _nullValue;
}

Expression _nullValue(MappingCode code) => literalNull;

// Why a property gets no value.
enum _Absence {
  // No source property has its name.
  unmapped,
  // Its mapping says `ignore: true`.
  ignored,
  // `ignoreByDefault`, and no mapping of the method names it.
  notListed,
}

final class _BeanMapping {
  _BeanMapping(this.scope, this.targetType);

  final MethodScope scope;
  final DartType targetType;

  MapperScope get mapper => scope.mapper;
  String get display => scope.display;
  bool get isUpdate => scope.target != null;

  late final Map<String, PropertyMappingModel> _byTarget = {
    for (final mapping in scope.mappings) mapping.target: mapping,
  };

  // The first property read of each source parameter, for the
  // unmapped-source check.
  final _read = <String, Set<String>>{};

  late final bool _skipsGuard =
      !isUpdate &&
      scope.options.nullValueMappingStrategy == NullResult.returnDefault;

  BodyCode plan() {
    scope.checkNullResult(hasDefault: true);
    _checkQualifiers();
    final (shape, factory) = _shape();
    _checkMappings(shape);
    final parameters = shape.parameters;
    final constructorValues = <TargetParameter, _ValuePlan?>{};
    final setterValues = <TargetSetter, _ValuePlan>{};
    final unmapped = <String>[];
    for (final parameter in parameters) {
      final plan = _property(
        parameter.name,
        parameter.type,
        parameter: parameter,
        unmapped: unmapped,
      );
      constructorValues[parameter] = plan;
    }
    for (final setter in shape.setters) {
      if (parameters.any((p) => p.name == setter.name)) {
        continue;
      }
      if (_property(setter.name, setter.type, unmapped: unmapped)
          case final plan?) {
        setterValues[setter] = plan;
      }
    }
    _report(
      unmapped,
      scope.options.unmappedTargetPolicy!,
      'unmapped target properties of ${show(targetType)}',
      'Map them with @PropertyMapping(target: '
          "'${unmapped.firstOrNull}', ...), ignore them with "
          "@PropertyMapping(target: '${unmapped.firstOrNull}', ignore: "
          'true), or set unmappedTargetPolicy: ReportingPolicy.ignore.',
    );
    _reportUnmappedSources();
    final before = _lifecycle(beforeMappingChecker);
    final after = _lifecycle(afterMappingChecker);
    return (code) => _body(
      code,
      shape,
      factory,
      constructorValues,
      setterValues,
      before,
      after,
    );
  }

  // How the target is made: by its constructor, a record literal, a
  // `@TargetFactory()` method, or not at all (an update).
  (TargetShape, (MappingMethod, List<String>)?) _shape() {
    final type = targetType;
    if (isUpdate) {
      return (filledShape(type as InterfaceType), null);
    }
    if (type is RecordType) {
      return (RecordShape(type), null);
    }
    final factory = _factory();
    if (factory != null) {
      return (filledShape(type as InterfaceType), factory);
    }
    try {
      return (constructedShape(type as InterfaceType), null);
    } on MappingProblem catch (problem) {
      throw MappingProblem('$display: ${problem.message}');
    }
  }

  // The `@TargetFactory()` method that makes the target, with the
  // arguments of its parameters.
  (MappingMethod, List<String>)? _factory() {
    final candidates = <(MappingMethod, List<String>)>[];
    for (final helper in scope.helpers) {
      if (!targetFactoryChecker.hasAnnotationOf(helper.method.baseElement)) {
        continue;
      }
      if (!_qualifies(helper)) {
        continue;
      }
      final result = mapper.nonNull(helper.method.returnType);
      if (!mapper.typeSystem.isSubtypeOf(result, targetType) ||
          isNullable(helper.method.returnType)) {
        continue;
      }
      if (_arguments(helper, target: null) case final arguments?) {
        candidates.add((helper, arguments));
      }
    }
    if (candidates.length > 1) {
      final exact = [
        for (final c in candidates)
          if (mapper.nonNull(c.$1.method.returnType) == targetType) c,
      ];
      if (exact.length == 1) {
        return exact.single;
      }
      throw MappingProblem(
        '$display: several @TargetFactory() methods make '
        '${showOne(targetType)}: '
        '${candidates.map((c) => c.$1.display).join(', ')}. Keep one.',
      );
    }
    return candidates.firstOrNull;
  }

  // The arguments of [helper]'s parameters: the target ([target], for a
  // `@MappingTarget` parameter), a source or a context of its type; `null`
  // when one has none.
  List<String>? _arguments(MappingMethod helper, {required String? target}) {
    final arguments = <String>[];
    final ts = mapper.typeSystem;
    for (final parameter in helper.method.formalParameters) {
      if (parameter.isNamed && !parameter.isRequired) {
        continue;
      }
      if (mappingTargetChecker.hasAnnotationOf(parameter.baseElement)) {
        if (target == null || !ts.isSubtypeOf(targetType, parameter.type)) {
          return null;
        }
        arguments.add(target);
        continue;
      }
      final source = [
        ...scope.sources,
        ...scope.contexts,
      ].where((s) => ts.isSubtypeOf(s.type, parameter.type)).firstOrNull;
      if (source == null) {
        return null;
      }
      arguments.add(source.name!);
    }
    return arguments;
  }

  // The `@BeforeMapping()` or `@AfterMapping()` methods that apply, with
  // whether they take the target, and their arguments (`<target>` for
  // it).
  List<(MappingMethod, List<String>, bool)> _lifecycle(TypeChecker checker) {
    final result = <(MappingMethod, List<String>, bool)>[];
    for (final helper in scope.helpers) {
      if (!checker.hasAnnotationOf(helper.method.baseElement) ||
          !_qualifies(helper)) {
        continue;
      }
      final arguments = _arguments(helper, target: _targetMarker);
      if (arguments != null) {
        result.add((helper, arguments, arguments.contains(_targetMarker)));
      }
    }
    return result;
  }

  static const _targetMarker = '<target>';

  // The names of `@BeanMapping(qualifiedByName:)`.
  List<String> get _qualifiers => scope.beanMapping.qualifiedByName;

  // Whether the `@TargetFactory()`, `@BeforeMapping()` or `@AfterMapping()`
  // method [helper] applies: without `@BeanMapping(qualifiedByName:)` one
  // without `@NamedMapping` names (on it or its class), with it one that
  // carries every name, as MapStruct selects by qualifiers.
  bool _qualifies(MappingMethod helper) => _qualifiers.isEmpty
      ? helper.names.isEmpty
      : _qualifiers.every(helper.names.contains);

  // `@BeanMapping(qualifiedByName:)` naming what no factory or lifecycle
  // method carries fails, as a typo would otherwise choose nothing.
  void _checkQualifiers() {
    if (_qualifiers.isEmpty) {
      return;
    }
    final named = [
      for (final helper in scope.helpers)
        if (const [
          targetFactoryChecker,
          beforeMappingChecker,
          afterMappingChecker,
        ].any((c) => c.hasAnnotationOf(helper.method.baseElement)))
          helper,
    ];
    if (named.any(_qualifies)) {
      return;
    }
    final known = {for (final helper in named) ...helper.names};
    final unknown = _qualifiers.firstWhere(
      (name) => !known.contains(name),
      orElse: () => _qualifiers.first,
    );
    final closest = closestName(unknown, known);
    throw MappingProblem(
      '$display: @BeanMapping(qualifiedByName: '
      "${_qualifiers.map((n) => "'$n'").join(', ')}): no @TargetFactory(), "
      '@BeforeMapping() or @AfterMapping() method of the mapper or of the '
      'classes it uses carries '
      "${_qualifiers.map((n) => "@NamedMapping('$n')").join(' and ')}"
      '${closest == null ? '' : "; did you mean '$closest'?"}'
      '${known.isEmpty ? '.' : ' Named: ${known.join(', ')}.'}',
    );
  }

  void _checkMappings(TargetShape shape) {
    final properties = isUpdate
        ? {for (final setter in shape.setters) setter.name: setter.type}
        : shape.properties;
    for (final mapping in scope.mappings) {
      final target = mapping.target;
      final where = "$display: @PropertyMapping(target: '$target')";
      if (target.contains('.')) {
        throw MappingProblem(
          '$where: a target is a property of ${show(targetType)}, not a '
          'path. Map the nested object with a method of its own, which '
          'this method calls for the property.',
        );
      }
      if (!properties.containsKey(target)) {
        final closest = closestName(target, properties.keys);
        final names = properties.keys.join(', ');
        throw MappingProblem(
          '$where: ${show(targetType)} has no property $target '
          '${isUpdate ? 'with a setter ' : ''}to set'
          '${closest == null ? '' : "; did you mean '$closest'?"}'
          '${properties.isEmpty ? '' : ' Properties: $names.'}',
        );
      }
      _checkAttributes(mapping, where);
    }
  }

  void _checkAttributes(PropertyMappingModel mapping, String where) {
    final set = mapping.attributes;
    const alone = ['ignore'];
    const valueKinds = ['source', 'constant', 'expression'];
    const withSourceOnly = [
      'defaultValue',
      'defaultExpression',
      'conditionExpression',
      'conditionQualifiedByName',
      'nullValuePropertyMappingStrategy',
      'nullValueCheckStrategy',
    ];
    void refuse(String a, String b) => throw MappingProblem(
      '$where sets both $a and $b, which exclude each other. Keep one.',
    );
    for (final name in alone) {
      if (set.contains(name) && set.length > 1) {
        throw MappingProblem(
          '$where sets ignore and ${set.where((a) => a != name).join(', ')}: '
          'an ignored target gets no value. Remove ignore or the others.',
        );
      }
    }
    final kinds = valueKinds.where(set.contains).toList();
    if (kinds.length > 1) {
      refuse(kinds[0], kinds[1]);
    }
    for (final pair in const [
      ('defaultValue', 'defaultExpression'),
      ('conditionExpression', 'conditionQualifiedByName'),
    ]) {
      if (set.contains(pair.$1) && set.contains(pair.$2)) {
        refuse(pair.$1, pair.$2);
      }
    }
    if (kinds.isNotEmpty && kinds.single != 'source') {
      for (final name in withSourceOnly) {
        if (set.contains(name)) {
          refuse(kinds.single, name);
        }
      }
    }
    if (set.contains('expression')) {
      for (final name in const [
        'dateFormat',
        'numberFormat',
        'qualifiedByName',
      ]) {
        if (set.contains(name)) {
          refuse('expression', name);
        }
      }
    }
  }

  // The value of the property [name] of [type]; for a constructor
  // [parameter], `null` leaves it out of the call. A property nothing
  // maps goes to [unmapped].
  _ValuePlan? _property(
    String name,
    DartType type, {
    required List<String> unmapped,
    TargetParameter? parameter,
  }) {
    final mapping = _byTarget[name];
    final where = "$display, target property '$name'";
    try {
      if (mapping != null && mapping.ignore) {
        return _absent(name, type, parameter, _Absence.ignored);
      }
      // `ignoreByDefault`: only the properties of its mappings get a value.
      if (mapping == null && scope.beanMapping.ignoreByDefault) {
        return _absent(name, type, parameter, _Absence.notListed);
      }
      if (mapping?.constant case final constant?) {
        return _ValuePlan.always(
          _constant(constant, type, mapping!, 'constant'),
        );
      }
      if (mapping?.expression case final expression?) {
        return _ValuePlan.always(
          _expression(expression, type, 'expression', mustBeNonNull: true),
        );
      }
      final read = mapping?.source != null
          ? _path(mapping!.source!)
          : _implicit(name);
      if (read == null) {
        if (mapping?.defaultValue case final value?) {
          return _ValuePlan.always(
            _constant(value, type, mapping!, 'defaultValue'),
          );
        }
        if (mapping?.defaultExpression case final expression?) {
          return _ValuePlan.always(
            _expression(
              expression,
              type,
              'defaultExpression',
              mustBeNonNull: true,
            ),
          );
        }
        if (mapping != null) {
          throw MappingProblem(
            '$where: no source property is named $name. Name it: '
            "@PropertyMapping(target: '$name', source: '...').",
          );
        }
        unmapped.add(name);
        return _absent(name, type, parameter, _Absence.unmapped);
      }
      return _sourced(read, name, type, mapping, parameter, where);
    } on MappingProblem catch (problem) {
      if (problem.message.startsWith(display)) {
        rethrow;
      }
      throw MappingProblem('$where: ${problem.message}');
    }
  }

  // A property that gets no value: left out of the call (an optional
  // parameter), `null` (a nullable one), nothing (a setter).
  _ValuePlan? _absent(
    String name,
    DartType type,
    TargetParameter? parameter,
    _Absence absence,
  ) {
    if (parameter == null || parameter.isOptional) {
      return null;
    }
    if (isNullable(type)) {
      return _ValuePlan.always(_nullValue);
    }
    final required =
        '${show(targetType)} requires $name '
        '(${showOne(type)}) in its constructor';
    throw MappingProblem(switch (absence) {
      _Absence.unmapped =>
        '$required, and no source property has that name. Map it: '
            "@PropertyMapping(target: '$name', source: '...'), or with a "
            'constant, defaultValue or expression.',
      _Absence.ignored =>
        '$required, so it cannot be ignored. Map it, or make the parameter '
            'optional or nullable.',
      _Absence.notListed =>
        '$required, and @BeanMapping(ignoreByDefault: true) maps only the '
            "targets of the method's @PropertyMappings. Add "
            "@PropertyMapping(target: '$name', ...), or make the parameter "
            'optional or nullable.',
    });
  }

  ValueCode _constant(
    String text,
    DartType type,
    PropertyMappingModel mapping,
    String attribute,
  ) => constantValue(
    mapper,
    text,
    type,
    attribute: attribute,
    request: (source, target) => scope.request(
      source,
      target,
      qualifiedByName: mapping.qualifiedByName,
    ),
    dateFormat: mapping.dateFormat,
    numberFormat: mapping.numberFormat,
  );

  // An expression giving a value for [type]: as it is when its type fits,
  // else through a conversion.
  ValueCode _expression(
    String text,
    DartType type,
    String attribute, {
    required bool mustBeNonNull,
  }) {
    final compiled = compileMappingExpression(
      mapper,
      text,
      attribute: attribute,
      parameters: scope.method.formalParameters,
      nonNull: _promoted,
    );
    final ts = mapper.typeSystem;
    if (ts.isSubtypeOf(compiled.type, type)) {
      return (code) => compiled.code;
    }
    if (isNullable(compiled.type) && !isNullable(type)) {
      throw MappingProblem(
        "$attribute '$text' gives ${show(compiled.type)}, which may be null, "
        'and the target is ${showOne(type)}. Give a value for null in the '
        "expression: '... ?: <value>'.",
      );
    }
    final convert = const ValueConversions().find(
      scope.request(compiled.type, type),
    );
    if (convert == null) {
      throw MappingProblem(
        "$attribute '$text' gives ${show(compiled.type)}, and the target is "
        '${showOne(type)}, with no conversion between them. Make the '
        'expression give ${showOne(type)}.',
      );
    }
    return (code) => convert(code, compiled.code);
  }

  _ValuePlan _sourced(
    _SourceRead read,
    String name,
    DartType type,
    PropertyMappingModel? mapping,
    TargetParameter? parameter,
    String where,
  ) {
    final ts = mapper.typeSystem;
    final sourceType = read.type;
    final nonNullSource = mapper.nonNull(sourceType);
    final Convert? convert;
    if (ts.isSubtypeOf(nonNullSource, type) &&
        (mapping?.qualifiedByName ?? const []).isEmpty) {
      convert = null;
    } else {
      convert = const ValueConversions().require(
        scope.request(
          nonNullSource,
          type,
          dateFormat: mapping?.dateFormat,
          numberFormat: mapping?.numberFormat,
          qualifiedByName: mapping?.qualifiedByName ?? const [],
        ),
        'the source ${read.text} (${show(sourceType)})',
      );
    }
    final condition = _condition(mapping, nonNullSource);
    final fallback = (read.nullable || condition != null)
        ? _fallback(
            name,
            type,
            mapping,
            parameter,
            read,
            condition: condition != null,
          )
        : null;
    return _ValuePlan.sourced(
      read: read.code,
      readNullable: read.nullable,
      convert: convert,
      fallback: fallback,
      condition: condition,
    );
  }

  // The value for a `null` source; `null` to set nothing.
  ValueCode? _fallback(
    String name,
    DartType type,
    PropertyMappingModel? mapping,
    TargetParameter? parameter,
    _SourceRead read, {
    required bool condition,
  }) {
    if (mapping?.defaultValue case final value?) {
      return _constant(value, type, mapping!, 'defaultValue');
    }
    if (mapping?.defaultExpression case final expression?) {
      return _expression(
        expression,
        type,
        'defaultExpression',
        mustBeNonNull: true,
      );
    }
    final nullable = isNullable(type);
    if (isUpdate) {
      final strategy =
          mapping?.nullValuePropertyMappingStrategy ??
          scope.options.nullValuePropertyMappingStrategy!;
      return switch (strategy) {
        NullProperty.setToNull => nullable ? _nullValue : null,
        NullProperty.setToDefault => _empty(type),
        NullProperty.ignore => null,
      };
    }
    if (parameter == null) {
      final check =
          mapping?.nullValueCheckStrategy ??
          scope.options.nullValueCheckStrategy!;
      return nullable && check != NullCheck.always ? _nullValue : null;
    }
    if (nullable) {
      return _nullValue;
    }
    if (parameter.defaultValue case final value?) {
      return (code) => code.emission.constant(value, mapper.element);
    }
    final when = switch ((read.nullable, condition)) {
      (true, true) => 'may be null or fail its condition',
      (true, false) => 'may be null',
      _ => 'may fail its condition',
    };
    throw MappingProblem(
      'the source ${read.text} $when, and the constructor of '
      '${show(targetType)} needs ${showOne(type)} for $name. Give it a '
      'defaultValue or defaultExpression, make the parameter nullable, or '
      'map a source that is never null.',
    );
  }

  // The empty value of [type], for nullValuePropertyMappingStrategy
  // setToDefault.
  ValueCode _empty(DartType type) {
    final value = mapper.nonNull(type);
    if (value.isDartCoreString) {
      return (code) => literalString('');
    }
    if (value.isDartCoreInt || value.isDartCoreNum) {
      return (code) => literalNum(0);
    }
    if (value.isDartCoreDouble) {
      return (code) => literalNum(0.0);
    }
    if (value.isDartCoreBool) {
      return (code) => literalFalse;
    }
    if (value is InterfaceType) {
      if (value.isDartCoreList || value.isDartCoreIterable) {
        return (code) => CodeExpression(
          Block.of([
            const Code('<'),
            code.type(elementOf(value)).code,
            const Code('>[]'),
          ]),
        );
      }
      if (value.isDartCoreSet) {
        return (code) => CodeExpression(
          Block.of([
            const Code('<'),
            code.type(elementOf(value)).code,
            const Code('>{}'),
          ]),
        );
      }
      if (value.isDartCoreMap) {
        final [key, item] = value.typeArguments;
        return (code) => CodeExpression(
          Block.of([
            const Code('<'),
            code.type(key).code,
            const Code(', '),
            code.type(item).code,
            const Code('>{}'),
          ]),
        );
      }
      final unnamed = value.constructors.where(
        (c) =>
            (c.name == null || c.name == '' || c.name == 'new') &&
            c.isPublic &&
            !(value.element is ClassElement &&
                (value.element as ClassElement).isAbstract &&
                !c.isFactory) &&
            c.formalParameters.every((p) => p.isOptional),
      );
      if (unnamed.isNotEmpty) {
        return (code) => code.type(value).newInstance([]);
      }
    }
    throw MappingProblem(
      'nullValuePropertyMappingStrategy setToDefault: ${show(value)} has no '
      'empty value (no constructor without arguments). Give a defaultValue '
      'or defaultExpression, or choose another strategy.',
    );
  }

  // The condition of a source value: the conditionExpression, or the
  // `@MappingCondition()` method that applies.
  Expression Function(MappingCode code, Expression value)? _condition(
    PropertyMappingModel? mapping,
    DartType valueType,
  ) {
    if (mapping?.conditionExpression case final text?) {
      final compiled = compileMappingExpression(
        mapper,
        text,
        attribute: 'conditionExpression',
        parameters: scope.method.formalParameters,
        nonNull: _promoted,
      );
      if (!compiled.type.isDartCoreBool || isNullable(compiled.type)) {
        throw MappingProblem(
          "conditionExpression '$text' gives ${show(compiled.type)}, not "
          'bool.',
        );
      }
      return (code, value) => compiled.code;
    }
    final wanted = mapping?.conditionQualifiedByName ?? const [];
    final ts = mapper.typeSystem;
    final candidates = <(MappingMethod, Map<FormalParameterElement, String>)>[];
    for (final helper in scope.helpers) {
      if (!mappingConditionChecker.hasAnnotationOf(helper.method.baseElement)) {
        continue;
      }
      if (wanted.isEmpty
          ? helper.names.isNotEmpty
          : !wanted.every(helper.names.contains)) {
        continue;
      }
      final values = helper.sources;
      if (values.length != 1 ||
          !ts.isSubtypeOf(valueType, values.single.type)) {
        continue;
      }
      final contexts = scope
          .request(valueType, valueType)
          .contextArguments(helper);
      if (contexts != null) {
        candidates.add((helper, contexts));
      }
    }
    if (candidates.isEmpty) {
      if (wanted.isNotEmpty) {
        throw MappingProblem(
          'conditionQualifiedByName ${wanted.map((n) => "'$n'").join(', ')}: '
          'no @MappingCondition() method with those @NamedMapping names '
          'takes ${showOne(valueType)}.',
        );
      }
      return null;
    }
    if (candidates.length > 1) {
      throw MappingProblem(
        'several @MappingCondition() methods take ${showOne(valueType)}: '
        '${candidates.map((c) => c.$1.display).join(', ')}. Name them with '
        '@NamedMapping and choose with conditionQualifiedByName.',
      );
    }
    final (helper, contexts) = candidates.single;
    return (code, value) => callMapping(helper, value, contexts);
  }

  // The source of a path: `customer.name` of the single source,
  // `order.customer.name` of the parameter order, `customer` of the
  // source that has the property (of several).
  _SourceRead _path(String path) {
    final segments = path.split('.');
    final sources = scope.sources;
    FormalParameterElement start;
    var rest = segments;
    final byName = sources.where((s) => s.name == segments.first);
    if (byName.isNotEmpty) {
      start = byName.single;
      rest = segments.sublist(1);
    } else if (sources.length == 1) {
      start = sources.single;
    } else {
      final having = [
        for (final source in sources)
          if (readableProperties(
            mapper.typeSystem,
            source.type,
          ).containsKey(segments.first))
            source,
      ];
      if (having.length > 1) {
        throw MappingProblem(
          "source '$path': ${having.map((s) => s.name).join(' and ')} both "
          'have ${segments.first}. Prefix it with the parameter: '
          "'${having.first.name}.$path'.",
        );
      }
      if (having.isEmpty) {
        final known = [
          for (final source in sources) ...[
            source.name!,
            ...readableProperties(mapper.typeSystem, source.type).keys,
          ],
        ];
        final closest = closestName(segments.first, known);
        throw MappingProblem(
          "source '$path': no source parameter or property is named "
          '${segments.first}'
          '${closest == null ? '' : "; did you mean '$closest'?"}',
        );
      }
      start = having.single;
    }
    return _walk(start, rest, path);
  }

  _SourceRead _walk(
    FormalParameterElement start,
    List<String> segments,
    String path,
  ) {
    var nullable = isNullable(start.type) && !_guarded;
    var type = start.type;
    final names = <String>[];
    final readNullable = <bool>[];
    for (final (index, segment) in segments.indexed) {
      final properties = readableProperties(mapper.typeSystem, type);
      final value = mapper.nonNull(type);
      if (properties.isEmpty) {
        final through = [start.name, ...names].join('.');
        throw MappingProblem(
          "source '$path': $through is ${showOne(type)}, which has no "
          'property $segment.',
        );
      }
      final property = properties[segment];
      if (property == null) {
        final closest = closestName(segment, properties.keys);
        throw MappingProblem(
          "source '$path': ${show(value)} has no property $segment"
          '${closest == null ? '' : "; did you mean '$closest'?"} '
          'Properties: ${properties.keys.join(', ')}.',
        );
      }
      if (index == 0) {
        (_read[start.name!] ??= {}).add(segment);
      }
      names.add(segment);
      // A later segment reads through a nullable one with `?.`.
      readNullable.add(nullable);
      type = property.type;
      nullable = nullable || isNullable(property.type);
    }
    final steps = segments;
    final parameter = start.name!;
    return _SourceRead(
      code: (code) {
        Expression value = refer(parameter);
        for (final (index, segment) in steps.indexed) {
          value = readNullable[index]
              ? value.nullSafeProperty(segment)
              : value.property(segment);
        }
        return value;
      },
      type: nullable ? _nullableOf(type) : type,
      nullable: nullable,
      text: [parameter, ...steps].join('.'),
    );
  }

  DartType _nullableOf(DartType type) => isNullable(type)
      ? type
      : mapper.typeSystem.leastUpperBound(
          type,
          mapper.typeProvider.nullType,
        );

  bool get _guarded => scope.guardsSource && !_skipsGuard;

  // The source an expression sees as non-null: the one [_guarded] returns
  // for.
  Set<String> get _promoted => {if (_guarded) scope.sources.single.name!};

  // The source of a target property nothing maps: the property of its
  // name of the single source (or of the one source of several that has
  // it), or a source parameter of its name.
  _SourceRead? _implicit(String name) {
    final sources = scope.sources;
    final candidates = <_SourceRead>[];
    for (final source in sources) {
      final properties = readableProperties(mapper.typeSystem, source.type);
      if (properties.containsKey(name)) {
        candidates.add(_walk(source, [name], name));
      } else if (source.name == name &&
          (sources.length > 1 || properties.isEmpty)) {
        candidates.add(_walk(source, const [], name));
      }
    }
    if (candidates.length > 1) {
      throw MappingProblem(
        'the sources ${candidates.map((c) => c.text).join(' and ')} both '
        "give $name. Choose one: @PropertyMapping(target: '$name', source: "
        "'${candidates.first.text}').",
      );
    }
    return candidates.firstOrNull;
  }

  void _reportUnmappedSources() {
    final policy = scope.options.unmappedSourcePolicy!;
    if (policy == Reporting.ignore) {
      return;
    }
    final ignored = scope.beanMapping.ignoreUnmappedSourceProperties.toSet();
    for (final source in scope.sources) {
      final properties = readableProperties(mapper.typeSystem, source.type);
      if (properties.isEmpty) {
        continue;
      }
      final read = _read[source.name!] ?? const {};
      final unmapped = [
        for (final name in properties.keys)
          if (!read.contains(name) && !ignored.contains(name)) name,
      ];
      _report(
        unmapped,
        policy,
        'unmapped source properties of ${show(source.type)} '
            '(${source.name})',
        'Map them, list them in @BeanMapping(ignoreUnmappedSourceProperties: '
            "['${unmapped.firstOrNull}']), or set unmappedSourcePolicy: "
            'ReportingPolicy.ignore.',
      );
    }
  }

  void _report(
    List<String> names,
    Reporting policy,
    String what,
    String fix,
  ) {
    if (names.isEmpty || policy == Reporting.ignore) {
      return;
    }
    final message = '$display: $what: ${names.join(', ')}. $fix';
    if (policy == Reporting.error) {
      throw MappingProblem(message);
    }
    mapper.warnings.add(message);
  }

  List<Code> _body(
    MappingCode code,
    TargetShape shape,
    (MappingMethod, List<String>)? factory,
    Map<TargetParameter, _ValuePlan?> constructorValues,
    Map<TargetSetter, _ValuePlan> setterValues,
    List<(MappingMethod, List<String>, bool)> before,
    List<(MappingMethod, List<String>, bool)> after,
  ) {
    final statements = <Code>[
      if (!_skipsGuard) ...scope.nullGuard(code),
    ];
    Code call((MappingMethod, List<String>, bool) lifecycle, String target) {
      final (helper, arguments, _) = lifecycle;
      return _helperCall(helper, [
        for (final argument in arguments)
          refer(argument == _targetMarker ? target : argument),
      ]).statement;
    }

    for (final lifecycle in before) {
      if (!lifecycle.$3) {
        statements.add(call(lifecycle, ''));
      }
    }
    final made = _made(code, shape, factory, constructorValues);
    final hasMore =
        setterValues.isNotEmpty ||
        before.any((l) => l.$3) ||
        after.isNotEmpty ||
        isUpdate;
    if (!hasMore) {
      return [...statements, made!.returned.statement];
    }
    final String target;
    if (isUpdate) {
      target = scope.target!.name!;
    } else {
      target = code.local(_variableName(targetType));
      statements.add(
        declareFinal(target).assign(made!).statement,
      );
    }
    for (final lifecycle in before) {
      if (lifecycle.$3) {
        statements.add(call(lifecycle, target));
      }
    }
    for (final MapEntry(key: setter, value: plan) in setterValues.entries) {
      statements.addAll(_set(code, refer(target).property(setter.name), plan));
    }
    for (final lifecycle in after) {
      statements.add(call(lifecycle, target));
    }
    if (scope.returnType is! VoidType) {
      statements.add(refer(target).returned.statement);
    }
    return statements;
  }

  Expression _helperCall(MappingMethod helper, List<Expression> arguments) {
    final receiver = helper.receiver;
    final callee = receiver == null
        ? refer(helper.name)
        : refer(receiver).property(helper.name);
    final positional = <Expression>[];
    final named = <String, Expression>{};
    var index = 0;
    for (final parameter in helper.method.formalParameters) {
      if (parameter.isNamed && !parameter.isRequired) {
        continue;
      }
      final argument = arguments[index++];
      if (parameter.isNamed) {
        named[parameter.name!] = argument;
      } else {
        positional.add(argument);
      }
    }
    return callee.call(positional, named);
  }

  // The new target: the constructor's call, the record, the factory's
  // call; `null` for an update.
  Expression? _made(
    MappingCode code,
    TargetShape shape,
    (MappingMethod, List<String>)? factory,
    Map<TargetParameter, _ValuePlan?> values,
  ) {
    if (isUpdate) {
      return null;
    }
    if (factory != null) {
      return _helperCall(factory.$1, [
        for (final argument in factory.$2) refer(argument),
      ]);
    }
    final positional = <Expression>[];
    final named = <String, Expression>{};
    final pending = <Expression>[];
    for (final MapEntry(key: parameter, value: plan) in values.entries) {
      final value = plan == null ? null : _argument(code, plan);
      if (parameter.isNamed) {
        if (value != null) {
          named[parameter.name] = value;
        }
        continue;
      }
      if (value == null) {
        // An optional positional one, passed only before a later one.
        pending.add(
          parameter.defaultValue == null
              ? literalNull
              : code.emission.constant(parameter.defaultValue!, mapper.element),
        );
        continue;
      }
      positional
        ..addAll(pending)
        ..add(value);
      pending.clear();
    }
    switch (shape) {
      case RecordShape():
        return literalRecord(positional, named);
      case ClassShape(:final constructorName):
        final type = code.type(targetType);
        return constructorName == null
            ? type.newInstance(positional, named)
            : type.newInstanceNamed(constructorName, positional, named);
    }
  }

  // The argument of a constructor parameter.
  Expression _argument(MappingCode code, _ValuePlan plan) {
    if (plan.always case final always?) {
      return always(code);
    }
    final read = plan.read!(code);
    final convert = plan.convert;
    final condition = plan.condition;
    Expression converted(Expression value) =>
        convert == null ? value : convert(code, value);
    if (!plan.readNullable && condition == null) {
      return converted(read);
    }
    if (plan.readNullable &&
        condition == null &&
        convert == null &&
        plan._isNullFallback) {
      return read;
    }
    final fallback = plan.fallback!(code);
    if (!plan.readNullable) {
      return condition!(code, read).conditional(converted(read), fallback);
    }
    final name = code.local('value');
    final value = refer(name);
    return CodeExpression(
      Block.of([
        const Code('switch ('),
        read.code,
        Code(') { final $name? '),
        if (condition != null) ...[
          const Code('when '),
          condition(code, value).code,
          const Code(' '),
        ],
        const Code('=> '),
        converted(value).code,
        const Code(', _ => '),
        fallback.code,
        const Code(' }'),
      ]),
    );
  }

  // The statements setting [property].
  List<Code> _set(MappingCode code, Expression property, _ValuePlan plan) {
    if (plan.always case final always?) {
      return [property.assign(always(code)).statement];
    }
    final read = plan.read!(code);
    final convert = plan.convert;
    final condition = plan.condition;
    Expression converted(Expression value) =>
        convert == null ? value : convert(code, value);
    if (!plan.readNullable && condition == null) {
      return [property.assign(converted(read)).statement];
    }
    if (plan.readNullable &&
        condition == null &&
        convert == null &&
        plan._isNullFallback) {
      return [property.assign(read).statement];
    }
    if (!plan.readNullable) {
      return [
        const Code('if ('),
        condition!(code, read).code,
        const Code(') {'),
        property.assign(converted(read)).statement,
        const Code('}'),
      ];
    }
    final name = code.local('value');
    final value = refer(name);
    final assign = property.assign(converted(value)).statement;
    return [
      const Code('if ('),
      read.code,
      Code(' case final $name?) {'),
      if (condition != null) ...[
        const Code('if ('),
        condition(code, value).code,
        const Code(') {'),
        assign,
        const Code('}'),
      ] else
        assign,
      const Code('}'),
      if (plan.fallback case final fallback?) ...[
        const Code(' else {'),
        property.assign(fallback(code)).statement,
        const Code('}'),
      ],
    ];
  }
}

// A source value: the code reading it, its type, and the path as text.
final class _SourceRead {
  const _SourceRead({
    required this.code,
    required this.type,
    required this.nullable,
    required this.text,
  });

  final ValueCode code;
  final DartType type;
  final bool nullable;
  final String text;
}

String _variableName(DartType type) {
  final name = switch (type) {
    InterfaceType(:final element) => element.displayName,
    _ => 'target',
  };
  return name.isEmpty
      ? 'target'
      : '${name[0].toLowerCase()}${name.substring(1)}';
}
