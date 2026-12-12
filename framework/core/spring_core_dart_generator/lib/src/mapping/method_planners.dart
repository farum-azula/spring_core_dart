// How the body of an abstract method of a mapper is planned: a chain of
// planners asked in order, the first that knows the method's kind writes
// it. Enum to enum (and enum to and from text) by `@ValueMapping`,
// collections and maps element by element, a class or record by its
// properties (bean_mapping.dart), and a value through the conversions.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/mapping/bean_mapping.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/method_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// One kind of mapping method.
abstract interface class MethodPlanner {
  /// The body of [scope]'s method, or `null` when it is not of this kind.
  /// Throws a [MappingProblem] for a method of this kind that cannot be
  /// written.
  BodyCode? plan(MethodScope scope);
}

/// The planners, in order.
const methodPlanners = <MethodPlanner>[
  EnumPlanner(),
  IterablePlanner(),
  MapPlanner(),
  BeanPlanner(),
  ValuePlanner(),
];

/// The body of [scope]'s method by the first of [planners] that knows it.
BodyCode planMethod(
  MethodScope scope, [
  List<MethodPlanner> planners = methodPlanners,
]) {
  for (final planner in planners) {
    if (planner.plan(scope) case final body?) {
      return body;
    }
  }
  throw MappingProblem(
    '${scope.display}: the build does not know how to make '
    '${showOne(scope.returnType)} of '
    '${scope.sources.map((s) => show(s.type)).join(', ')}. Return a class '
    'or record with a constructor, or map it with a method of its own.',
  );
}

const _anyRemaining = '<ANY_REMAINING>';
const _anyUnmapped = '<ANY_UNMAPPED>';
const _null = '<NULL>';
const _throw = '<THROW_EXCEPTION>';

/// Enum to enum, enum to `String` and `String` to enum, constant by
/// constant: by name, unless a `@ValueMapping` says otherwise.
final class EnumPlanner implements MethodPlanner {
  /// The planner.
  const EnumPlanner();

  @override
  BodyCode? plan(MethodScope scope) {
    if (scope.target != null || scope.sources.length != 1) {
      return null;
    }
    final sourceType = scope.mapper.nonNull(scope.source.type);
    final targetType = scope.mapper.nonNull(scope.returnType);
    final sourceEnum = _enumOf(sourceType);
    final targetEnum = _enumOf(targetType);
    if ((sourceEnum == null && !sourceType.isDartCoreString) ||
        (targetEnum == null && !targetType.isDartCoreString) ||
        (sourceEnum == null && targetEnum == null)) {
      if (scope.valueMappings.isNotEmpty) {
        throw MappingProblem(
          '${scope.display}: @ValueMapping maps the constants of an enum '
          '(or text to and from one), and the method maps '
          '${show(scope.source.type)} to ${show(scope.returnType)}. Remove '
          'it, or map an enum.',
        );
      }
      return null;
    }
    final display = scope.display;
    final sourceNames = sourceEnum == null
        ? null
        : [for (final c in sourceEnum.constants) c.name!];
    final targetNames = targetEnum == null
        ? null
        : [for (final c in targetEnum.constants) c.name!];
    String? fallback;
    String? fallbackKind;
    String? nullTarget;
    final explicit = <String, String>{};
    for (final mapping in scope.valueMappings) {
      final source = mapping.source;
      if (source == _anyRemaining || source == _anyUnmapped) {
        if (fallbackKind != null) {
          throw MappingProblem(
            '$display: @ValueMapping with $fallbackKind and $source; keep '
            'one, they both map the remaining constants.',
          );
        }
        fallbackKind = source;
        fallback = _checkTarget(mapping.target, targetNames, display);
        continue;
      }
      if (source == _null) {
        nullTarget = _checkTarget(mapping.target, targetNames, display);
        continue;
      }
      if (sourceNames != null && !sourceNames.contains(source)) {
        final closest = closestName(source, sourceNames);
        throw MappingProblem(
          "$display: @ValueMapping(source: '$source'): ${show(sourceType)} "
          'has no such constant'
          '${closest == null ? '' : "; did you mean '$closest'?"} '
          'Constants: ${sourceNames.join(', ')}.',
        );
      }
      if (explicit.containsKey(source)) {
        throw MappingProblem(
          "$display: two @ValueMapping of source '$source'. Keep one.",
        );
      }
      explicit[source] = _checkTarget(mapping.target, targetNames, display);
    }
    final cases = <String, String>{...explicit};
    if (sourceNames != null) {
      final unmapped = <String>[];
      for (final name in sourceNames) {
        if (cases.containsKey(name)) {
          continue;
        }
        if (fallbackKind == _anyUnmapped) {
          cases[name] = fallback!;
        } else if (targetNames == null || targetNames.contains(name)) {
          cases[name] = name;
        } else if (fallbackKind == _anyRemaining) {
          cases[name] = fallback!;
        } else {
          unmapped.add(name);
        }
      }
      if (unmapped.isNotEmpty) {
        throw MappingProblem(
          '$display: the constants ${unmapped.join(', ')} of '
          '${show(sourceType)} have no constant of that name in '
          '${show(targetType)}. Map them with @ValueMapping(source: '
          "'${unmapped.first}', target: '...'), or map every remaining "
          'one with @ValueMapping(source: MappingConstants.anyRemaining, '
          "target: '...').",
        );
      }
    } else if (fallbackKind != _anyUnmapped) {
      for (final name in targetNames!) {
        cases.putIfAbsent(name, () => name);
      }
    }
    final mayBeNull =
        cases.values.contains(_null) ||
        fallback == _null ||
        (isNullable(scope.source.type) &&
            (nullTarget == null || nullTarget == _null));
    if (mayBeNull && !scope.returnsNullable) {
      throw MappingProblem(
        '$display: some values map to null (<NULL>, or a null source '
        'without @ValueMapping(source: MappingConstants.nullValue, ...)), '
        'and the method returns ${show(scope.returnType)}. Return '
        '${show(targetType)}?, or map them to a constant.',
      );
    }
    final parameter = scope.source.name!;
    return (code) {
      Expression value(String name) => switch (name) {
        _null => literalNull,
        _throw => code.conversion('unmappedValue').call([
          refer(parameter),
          code.emission.string(show(targetType)),
        ]),
        _ when targetEnum != null => code.type(targetType).property(name),
        _ => code.emission.string(name),
      };
      Code pattern(String name) => sourceEnum != null
          ? code.type(sourceType).property(name).code
          : code.emission.string(name).code;
      final arms = <Code>[
        if (isNullable(scope.source.type)) ...[
          const Code('null => '),
          value(nullTarget ?? _null).code,
          const Code(','),
        ],
        for (final MapEntry(key: source, value: target) in cases.entries) ...[
          pattern(source),
          const Code(' => '),
          value(target).code,
          const Code(','),
        ],
        if (sourceEnum == null) ...[
          const Code('_ => '),
          value(fallback ?? _throw).code,
          const Code(','),
        ],
      ];
      return [
        const Code('return switch ('),
        refer(parameter).code,
        const Code(') {'),
        ...arms,
        const Code('};'),
      ];
    };
  }

  String _checkTarget(String target, List<String>? names, String display) {
    if (target == _null || target == _throw) {
      return target;
    }
    if (names != null && !names.contains(target)) {
      final closest = closestName(target, names);
      throw MappingProblem(
        "$display: @ValueMapping(target: '$target'): the target has no such "
        'constant${closest == null ? '' : "; did you mean '$closest'?"} '
        'Constants: ${names.join(', ')}.',
      );
    }
    return target;
  }

  static EnumElement? _enumOf(DartType type) => switch (type) {
    InterfaceType(:final EnumElement element) => element,
    _ => null,
  };
}

/// A `List`, `Set` or `Iterable` of another, element by element; into a
/// `@MappingTarget` collection, which it empties first.
final class IterablePlanner implements MethodPlanner {
  /// The planner.
  const IterablePlanner();

  @override
  BodyCode? plan(MethodScope scope) => _collection(
    scope,
    isIterable,
    (code, type) => CodeExpression(
      Block.of([
        const Code('<'),
        code.type(elementOf(type as InterfaceType)).code,
        Code(type.isDartCoreSet ? '>{}' : '>[]'),
      ]),
    ),
  );
}

/// A `Map` of another, entry by entry.
final class MapPlanner implements MethodPlanner {
  /// The planner.
  const MapPlanner();

  @override
  BodyCode? plan(MethodScope scope) => _collection(
    scope,
    (type) => type is InterfaceType && type.isDartCoreMap,
    (code, type) {
      final [key, value] = (type as InterfaceType).typeArguments;
      return CodeExpression(
        Block.of([
          const Code('<'),
          code.type(key).code,
          const Code(', '),
          code.type(value).code,
          const Code('>{}'),
        ]),
      );
    },
  );
}

BodyCode? _collection(
  MethodScope scope,
  bool Function(DartType type) isKind,
  Expression Function(MappingCode code, DartType type) empty,
) {
  if (scope.sources.length != 1) {
    return null;
  }
  final source = scope.source;
  final target = scope.target;
  final targetType = scope.mapper.nonNull(target?.type ?? scope.returnType);
  final sourceType = scope.mapper.nonNull(source.type);
  if (!isKind(sourceType) || !isKind(targetType)) {
    return null;
  }
  scope.checkNullResult(hasDefault: true);
  final convert = const ValueConversions().require(
    scope.request(
      sourceType,
      targetType,
      qualifiedByName: scope.beanMapping.qualifiedByName,
      exceptSelf: true,
    ),
    '${scope.display}: the elements',
  );
  final parameter = refer(source.name!);
  return (code) {
    final guard = scope.nullGuard(
      code,
      empty: (code) => empty(code, targetType),
    );
    final value = convert(code, parameter);
    if (target == null) {
      return [...guard, value.returned.statement];
    }
    final into = refer(target.name!);
    return [
      ...guard,
      into.cascade('clear').call([]).cascade('addAll').call([value]).statement,
      if (scope.returnType is! VoidType) into.returned.statement,
    ];
  };
}

/// A value through the conversions: a mapping method of another, a
/// built-in conversion (`String` of a number).
final class ValuePlanner implements MethodPlanner {
  /// The planner.
  const ValuePlanner();

  @override
  BodyCode? plan(MethodScope scope) {
    if (scope.target != null || scope.sources.length != 1) {
      return null;
    }
    final source = scope.source;
    scope.checkNullResult(hasDefault: false);
    final convert = const ValueConversions().find(
      scope.request(
        source.type,
        scope.returnType,
        qualifiedByName: scope.beanMapping.qualifiedByName,
        exceptSelf: true,
      ),
    );
    if (convert == null) {
      return null;
    }
    return (code) => [
      ...scope.nullGuard(code),
      convert(code, refer(source.name!)).returned.statement,
    ];
  }
}
