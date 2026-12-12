// How a value of one type becomes a value of another in a mapper: a chain
// of rules asked in order, the first that knows the two types writes the
// code. The order is MapStruct's: a method chosen by name, the value as it
// is when it fits, a mapping method (the mapper's own, or one of a mapper
// it uses), then the built-in conversions, which follow the
// `DefaultConversionService` (numbers, text, enums by name, dates and
// numbers with a pattern, durations, URIs) and collections element by
// element. Each writes direct Dart code: no lookup while the mapper runs.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_provider.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:code_builder/code_builder.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';

/// A method a mapping may call: a method of the mapper (abstract or not),
/// of a class it uses ([receiver] the field holding it), or of a context
/// parameter's type ([receiver] the parameter).
final class MappingMethod {
  /// [method], called on [receiver] (`null`: the mapper itself).
  MappingMethod(this.method, this.receiver, this.owner);

  /// The method, its types those of the class it is read from.
  final MethodElement method;

  /// The field or parameter it is called on; `null` for the mapper's own.
  final String? receiver;

  /// The class it is read from, for messages.
  final String owner;

  /// Its name.
  String get name => method.name ?? '';

  /// The `@NamedMapping` names of the method and its class.
  late final Set<String> names = namesOf(method.baseElement);

  /// Its source: the parameter that is no `@MappingContext()`.
  List<FormalParameterElement> get sources => [
    for (final parameter in method.formalParameters)
      if (!mappingContextChecker.hasAnnotationOf(parameter.baseElement))
        parameter,
  ];

  /// Its `@MappingContext()` parameters.
  List<FormalParameterElement> get contexts => [
    for (final parameter in method.formalParameters)
      if (mappingContextChecker.hasAnnotationOf(parameter.baseElement))
        parameter,
  ];

  /// `owner.name`, for messages.
  String get display => '$owner.$name';
}

/// A `@MappingContext()` parameter of the method being written, passed on
/// to the methods it calls that take one of its type.
final class ContextValue {
  /// The parameter [name] of [type].
  const ContextValue(this.name, this.type);

  /// Its name.
  final String name;

  /// Its type.
  final DartType type;
}

/// What one conversion is asked for.
final class ConversionRequest {
  /// From [source] (never `null`) to [target].
  const ConversionRequest({
    required this.typeSystem,
    required this.typeProvider,
    required this.source,
    required this.target,
    required this.methods,
    required this.contexts,
    required this.patterns,
    this.dateFormat,
    this.numberFormat,
    this.qualifiedByName = const [],
  });

  /// The type system of the mapper's library.
  final TypeSystem typeSystem;

  /// Its types.
  final TypeProvider typeProvider;

  /// The value's type, without `?`.
  final DartType source;

  /// The type wanted.
  final DartType target;

  /// The methods a value may go through.
  final List<MappingMethod> methods;

  /// The context parameters there are to pass on.
  final List<ContextValue> contexts;

  /// The field of the compiled pattern of a kind (`date`, `number`), made
  /// the first time it is asked for.
  final String Function(String kind, String pattern) patterns;

  /// The pattern between text and dates.
  final String? dateFormat;

  /// The pattern between text and numbers.
  final String? numberFormat;

  /// The names the converting method must carry.
  final List<String> qualifiedByName;

  /// [target] without `?`.
  DartType get targetValue => typeSystem.promoteToNonNull(target);

  /// The same request for other types (an element of a collection).
  ConversionRequest between(DartType source, DartType target) =>
      ConversionRequest(
        typeSystem: typeSystem,
        typeProvider: typeProvider,
        source: typeSystem.promoteToNonNull(source),
        target: target,
        methods: methods,
        contexts: contexts,
        patterns: patterns,
        dateFormat: dateFormat,
        numberFormat: numberFormat,
        qualifiedByName: qualifiedByName,
      );

  /// Whether [type] is [source] or a subtype.
  bool accepts(DartType type) => typeSystem.isSubtypeOf(source, type);

  /// Whether a value of [type] fits [target].
  bool fits(DartType type) => typeSystem.isSubtypeOf(type, target);

  /// The arguments of the context parameters of [method]; `null` when the
  /// method being written has no value for one of them.
  Map<FormalParameterElement, String>? contextArguments(MappingMethod method) {
    final arguments = <FormalParameterElement, String>{};
    for (final parameter in method.contexts) {
      final value = contexts
          .where((c) => typeSystem.isSubtypeOf(c.type, parameter.type))
          .firstOrNull;
      if (value == null) {
        return null;
      }
      arguments[parameter] = value.name;
    }
    return arguments;
  }
}

/// One rule of the chain: the code of a conversion it knows, else `null`.
abstract interface class ConversionRule {
  /// The conversion of [request], asking [conversions] for the parts (the
  /// elements of a collection); `null` when the rule does not know it.
  Convert? convert(ConversionRequest request, ValueConversions conversions);
}

/// The chain of [ConversionRule]s.
final class ValueConversions {
  /// The chain of [rules], asked in order.
  const ValueConversions([this.rules = defaultRules]);

  /// The rules of every mapper, in order.
  static const defaultRules = <ConversionRule>[
    _QualifiedMethodRule(),
    _AssignableRule(),
    _MappingMethodRule(),
    _EnumByNameRule(),
    _DateFormatRule(),
    _NumberFormatRule(),
    _NumberRule(),
    _ToTextRule(),
    _FromTextRule(),
    _IterableRule(),
    _MapRule(),
  ];

  /// The rules.
  final List<ConversionRule> rules;

  /// The first rule's conversion of [request], or `null`.
  Convert? find(ConversionRequest request) {
    for (final rule in rules) {
      if (rule.convert(request, this) case final convert?) {
        return convert;
      }
    }
    return null;
  }

  /// The conversion of [request]; a [MappingProblem] for [what] (`the
  /// property total`) when no rule knows it.
  Convert require(ConversionRequest request, String what) =>
      find(request) ??
      (throw MappingProblem(
        '$what: no conversion from ${show(request.source)} to '
        '${show(request.target)}. Declare a method '
        '`${show(request.targetValue)} map(${show(request.source)} value)` '
        'in the mapper (or in a mapper of uses:), or map it with an '
        'expression.',
      ));
}

/// A call of [method] with [value] for its source and [contexts] for its
/// context parameters.
Expression callMapping(
  MappingMethod method,
  Expression value,
  Map<FormalParameterElement, String> contexts,
) {
  final receiver = method.receiver;
  final callee = receiver == null
      ? refer(method.name)
      : refer(receiver).property(method.name);
  final positional = <Expression>[];
  final named = <String, Expression>{};
  for (final parameter in method.method.formalParameters) {
    final argument = contexts.containsKey(parameter)
        ? refer(contexts[parameter]!)
        : value;
    if (parameter.isNamed) {
      named[parameter.name!] = argument;
    } else {
      positional.add(argument);
    }
  }
  return callee.call(positional, named);
}

// The methods of [request] taking its source and giving its target, from
// [candidates], the most specific first; a problem when two are as
// specific.
MappingMethod? _choose(
  ConversionRequest request,
  Iterable<MappingMethod> candidates, [
  String? what,
]) {
  final fitting = [
    for (final method in candidates)
      if (method.sources case [final source]
          when request.accepts(source.type) &&
              request.fits(method.method.returnType) &&
              request.contextArguments(method) != null)
        method,
  ];
  if (fitting.length <= 1) {
    return fitting.firstOrNull;
  }
  bool exactSource(MappingMethod m) =>
      request.typeSystem.promoteToNonNull(m.sources.single.type) ==
      request.source;
  bool exactTarget(MappingMethod m) =>
      request.typeSystem.promoteToNonNull(m.method.returnType) ==
      request.targetValue;
  for (final test in [
    (MappingMethod m) => exactSource(m) && exactTarget(m),
    exactSource,
    exactTarget,
  ]) {
    final best = fitting.where(test).toList();
    if (best.length == 1) {
      return best.single;
    }
    if (best.length > 1) {
      fitting
        ..clear()
        ..addAll(best);
      break;
    }
  }
  throw MappingProblem(
    '${what == null ? '' : '$what: '}several methods map '
    '${show(request.source)} to ${show(request.target)}: '
    '${fitting.map((m) => m.display).join(', ')}. Name one with '
    '@NamedMapping and choose it with qualifiedByName, or remove the '
    'others.',
  );
}

final class _QualifiedMethodRule implements ConversionRule {
  const _QualifiedMethodRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final wanted = request.qualifiedByName;
    if (wanted.isEmpty) {
      return null;
    }
    final named = [
      for (final method in request.methods)
        if (wanted.every(method.names.contains)) method,
    ];
    if (named.isEmpty) {
      final known = {for (final m in request.methods) ...m.names};
      final unknown = wanted.firstWhere((n) => !known.contains(n));
      final closest = closestName(unknown, known);
      throw MappingProblem(
        "qualifiedByName '$unknown': no method of the mapper or of the "
        "classes it uses carries @NamedMapping('$unknown')"
        '${closest == null ? '' : "; did you mean '$closest'?"}'
        '${known.isEmpty ? '.' : '. Named: ${known.join(', ')}.'}',
      );
    }
    final method = _choose(
      request,
      named,
      "qualifiedByName ${wanted.map((n) => "'$n'").join(', ')}",
    );
    if (method == null) {
      return null;
    }
    final contexts = request.contextArguments(method)!;
    return (code, value) => callMapping(method, value, contexts);
  }
}

final class _AssignableRule implements ConversionRule {
  const _AssignableRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) =>
      request.fits(request.source) ? (code, value) => value : null;
}

final class _MappingMethodRule implements ConversionRule {
  const _MappingMethodRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final method = _choose(request, [
      for (final method in request.methods)
        if (method.names.isEmpty) method,
    ]);
    if (method == null) {
      return null;
    }
    final contexts = request.contextArguments(method)!;
    return (code, value) => callMapping(method, value, contexts);
  }
}

// An enum to another whose constants have all the names of its own,
// constant by constant (MapStruct's implicit enum mapping).
final class _EnumByNameRule implements ConversionRule {
  const _EnumByNameRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final source = request.source;
    final target = request.targetValue;
    if (source is! InterfaceType ||
        target is! InterfaceType ||
        source.element is! EnumElement ||
        target.element is! EnumElement) {
      return null;
    }
    final names = [
      for (final constant in (source.element as EnumElement).constants)
        constant.name!,
    ];
    final targets = {
      for (final constant in (target.element as EnumElement).constants)
        constant.name,
    };
    if (!names.every(targets.contains)) {
      return null;
    }
    return (code, value) => CodeExpression(
      Block.of([
        const Code('switch ('),
        value.code,
        const Code(') {'),
        for (final name in names) ...[
          code.type(source).property(name).code,
          const Code(' => '),
          code.type(target).property(name).code,
          const Code(','),
        ],
        const Code('}'),
      ]),
    );
  }
}

final class _DateFormatRule implements ConversionRule {
  const _DateFormatRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final pattern = request.dateFormat;
    if (pattern == null) {
      return null;
    }
    final source = request.source;
    final target = request.targetValue;
    if (_isDateTime(source) && target.isDartCoreString) {
      final field = request.patterns('date', pattern);
      return (code, value) => refer(field).property('format').call([value]);
    }
    if (source.isDartCoreString && _isDateTime(target)) {
      final field = request.patterns('date', pattern);
      return (code, value) => refer(field).property('parse').call([value]);
    }
    return null;
  }
}

final class _NumberFormatRule implements ConversionRule {
  const _NumberFormatRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final pattern = request.numberFormat;
    if (pattern == null) {
      return null;
    }
    final source = request.source;
    final target = request.targetValue;
    if (_isNumber(source) && target.isDartCoreString) {
      final field = request.patterns('number', pattern);
      return (code, value) => refer(field).property('format').call([value]);
    }
    if (source.isDartCoreString && _isNumber(target)) {
      final field = request.patterns('number', pattern);
      Expression parse(Expression value) =>
          refer(field).property('parse').call([value]);
      return switch (target) {
        _ when target.isDartCoreInt => (code, value) => parse(
          value,
        ).property('toInt').call([]),
        _ when target.isDartCoreDouble => (code, value) => parse(
          value,
        ).property('toDouble').call([]),
        _ => (code, value) => parse(value),
      };
    }
    return null;
  }
}

final class _NumberRule implements ConversionRule {
  const _NumberRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final source = request.source;
    final target = request.targetValue;
    Convert method(String name) =>
        (code, value) => value.property(name).call([]);
    if (_isNumber(source)) {
      if (target.isDartCoreInt) {
        return method('toInt');
      }
      if (target.isDartCoreDouble) {
        return method('toDouble');
      }
      if (_isBigInt(target)) {
        return (code, value) =>
            refer('BigInt', 'dart:core').property('from').call([value]);
      }
      if (source.isDartCoreInt && _isDuration(target)) {
        return (code, value) => refer(
          'Duration',
          'dart:core',
        ).newInstance([], {'milliseconds': value});
      }
    }
    if (_isBigInt(source)) {
      if (target.isDartCoreInt) {
        return (code, value) => code.conversion('bigIntToInt').call([value]);
      }
      if (target.isDartCoreDouble || target.isDartCoreNum) {
        return method('toDouble');
      }
    }
    return null;
  }
}

final class _ToTextRule implements ConversionRule {
  const _ToTextRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    if (!request.targetValue.isDartCoreString) {
      return null;
    }
    final source = request.source;
    if (source is InterfaceType && source.element is EnumElement) {
      return (code, value) => value.property('name');
    }
    if (_isDateTime(source)) {
      return (code, value) => value.property('toIso8601String').call([]);
    }
    if (_isDuration(source)) {
      return (code, value) => code.conversion('formatDuration').call([value]);
    }
    if (_isNumber(source) ||
        source.isDartCoreBool ||
        _isBigInt(source) ||
        _isSdk(source, 'Uri')) {
      return (code, value) => value.property('toString').call([]);
    }
    return null;
  }
}

final class _FromTextRule implements ConversionRule {
  const _FromTextRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    if (!request.source.isDartCoreString) {
      return null;
    }
    final target = request.targetValue;
    Expression trimmed(Expression value) => value.property('trim').call([]);
    Convert parse(String type) =>
        (code, value) => refer(
          type,
          'dart:core',
        ).property('parse').call([trimmed(value)]);
    Convert helper(String name) =>
        (code, value) => code.conversion(name).call([value]);
    return switch (target) {
      _ when target.isDartCoreInt => helper('parseInt'),
      _ when target.isDartCoreDouble => parse('double'),
      _ when target.isDartCoreNum => parse('num'),
      _ when target.isDartCoreBool => helper('parseBool'),
      _ when _isBigInt(target) => parse('BigInt'),
      _ when _isDateTime(target) => parse('DateTime'),
      _ when _isSdk(target, 'Uri') => parse('Uri'),
      _ when _isDuration(target) => helper('parseDuration'),
      InterfaceType(element: EnumElement()) =>
        (code, value) => code.conversion('parseEnum').call([
          code.type(target).property('values'),
          value,
        ]),
      _ => null,
    };
  }
}

final class _IterableRule implements ConversionRule {
  const _IterableRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final source = request.source;
    final target = request.targetValue;
    if (source is! InterfaceType ||
        target is! InterfaceType ||
        !isIterable(source) ||
        !isIterable(target)) {
      return null;
    }
    final sourceElement = elementOf(source);
    final targetElement = elementOf(target);
    final skipsNull = isNullable(sourceElement) && !isNullable(targetElement);
    final element = conversions.find(
      request.between(sourceElement, targetElement),
    );
    if (element == null) {
      return null;
    }
    final keepsNull = isNullable(sourceElement) && !skipsNull;
    final open = target.isDartCoreSet ? '{' : '[';
    final close = target.isDartCoreSet ? '}' : ']';
    return (code, value) {
      final item = code.local(_itemName(sourceElement));
      final read = refer(item);
      final converted = keepsNull
          ? _orNull(code, read, (inner) => element(code, inner))
          : element(code, read);
      return CodeExpression(
        Block.of([
          const Code('<'),
          code.type(targetElement).code,
          Code('>$open for (final $item in '),
          (skipsNull ? value.property('nonNulls') : value).code,
          const Code(') '),
          converted.code,
          Code(close),
        ]),
      );
    };
  }
}

final class _MapRule implements ConversionRule {
  const _MapRule();

  @override
  Convert? convert(ConversionRequest request, ValueConversions conversions) {
    final source = request.source;
    final target = request.targetValue;
    if (source is! InterfaceType ||
        target is! InterfaceType ||
        !source.isDartCoreMap ||
        !target.isDartCoreMap) {
      return null;
    }
    final [sourceKey, sourceValue] = source.typeArguments;
    final [targetKey, targetValue] = target.typeArguments;
    if (isNullable(sourceKey) && !isNullable(targetKey)) {
      return null;
    }
    final key = conversions.find(request.between(sourceKey, targetKey));
    final valueConversion = conversions.find(
      request.between(sourceValue, targetValue),
    );
    if (key == null || valueConversion == null) {
      return null;
    }
    final valueKeepsNull = isNullable(sourceValue);
    if (valueKeepsNull && !isNullable(targetValue)) {
      return null;
    }
    return (code, value) {
      final entry = code.local('entry');
      final read = refer(entry);
      Expression part(String name, Convert convert, bool nullable) {
        final field = read.property(name);
        return nullable
            ? _orNull(code, field, (inner) => convert(code, inner))
            : convert(code, field);
      }

      return CodeExpression(
        Block.of([
          const Code('<'),
          code.type(targetKey).code,
          const Code(', '),
          code.type(targetValue).code,
          Code('>{for (final $entry in '),
          value.property('entries').code,
          const Code(') '),
          part('key', key, isNullable(sourceKey)).code,
          const Code(': '),
          part('value', valueConversion, valueKeepsNull).code,
          const Code('}'),
        ]),
      );
    };
  }
}

/// `switch (value) { final x? => convert(x), _ => null }`: [convert] of
/// a value that may be `null`, `null` for `null`.
Expression _orNull(
  MappingCode code,
  Expression value,
  Expression Function(Expression value) convert,
) {
  final name = code.local('value');
  return CodeExpression(
    Block.of([
      const Code('switch ('),
      value.code,
      Code(') { final $name? => '),
      convert(refer(name)).code,
      const Code(', _ => null }'),
    ]),
  );
}

// The name of a variable holding a value of [type]: its class's name in
// lower camel case (`orderLine`), `value` for the SDK's.
String _itemName(DartType type) {
  if (type case InterfaceType(:final element)
      when !element.library.isInSdk && element.name != null) {
    final name = element.name!;
    return '${name[0].toLowerCase()}${name.substring(1)}';
  }
  return 'value';
}

bool _isSdk(DartType type, String name) =>
    type is InterfaceType &&
    type.element.library.isInSdk &&
    type.element.name == name;

bool _isNumber(DartType type) =>
    type.isDartCoreInt || type.isDartCoreDouble || type.isDartCoreNum;

bool _isBigInt(DartType type) => _isSdk(type, 'BigInt');

bool _isDateTime(DartType type) => _isSdk(type, 'DateTime');

bool _isDuration(DartType type) => _isSdk(type, 'Duration');
