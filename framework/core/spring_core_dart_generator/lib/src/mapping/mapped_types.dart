// What a mapping reads of a source type (its readable properties) and how
// it makes and fills a target type (the constructor it calls, the
// properties it sets after).
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:spring_core_dart_generator/src/core/builder/indefinite_article.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_annotations.dart';

/// A problem of a mapping the build reports, with what to change.
final class MappingProblem implements Exception {
  /// The problem [message].
  const MappingProblem(this.message);

  /// What is wrong, and the fix.
  final String message;

  @override
  String toString() => message;
}

/// [type] without its `?`, in [typeSystem].
DartType nonNullable(TypeSystem typeSystem, DartType type) =>
    typeSystem.promoteToNonNull(type);

/// Whether a value of [type] may be `null`.
bool isNullable(DartType type) =>
    type is DynamicType ||
    type.nullabilitySuffix == NullabilitySuffix.question ||
    (type is InterfaceType && type.isDartCoreNull);

/// The type as messages write it (`List<Order>?`).
String show(DartType type) => type.getDisplayString();

/// The type as messages write it, after its article (`an int`, `a String`).
String showOne(DartType type) => IndefiniteArticle.before(show(type));

/// Whether [type] is a class of the Dart SDK's `dart:core` holding a single
/// value (a number, text, a date): a path does not go through it, and a
/// mapping method does not take it apart.
bool isValueType(DartType type) {
  if (type is! InterfaceType) {
    return true;
  }
  final element = type.element;
  return element is EnumElement ||
      type.isDartCoreString ||
      type.isDartCoreNum ||
      type.isDartCoreInt ||
      type.isDartCoreDouble ||
      type.isDartCoreBool ||
      type.isDartCoreObject ||
      type.isDartCoreFunction ||
      type.isDartAsyncFuture ||
      type.isDartAsyncStream ||
      type.isDartCoreIterable ||
      type.isDartCoreList ||
      type.isDartCoreSet ||
      type.isDartCoreMap ||
      (element.library.isInSdk &&
          const {
            'BigInt',
            'DateTime',
            'Duration',
            'Uri',
            'RegExp',
            'Type',
            'Symbol',
          }.contains(element.name));
}

/// Whether [type] is a `List`, `Set` or `Iterable`.
bool isIterable(DartType type) =>
    type is InterfaceType &&
    (type.isDartCoreList || type.isDartCoreSet || type.isDartCoreIterable);

/// The element type of an iterable [type] (`Order` of `List<Order>`).
DartType elementOf(InterfaceType type) {
  final iterable = type.isDartCoreIterable
      ? type
      : type.allSupertypes.firstWhere((t) => t.isDartCoreIterable);
  return iterable.typeArguments.single;
}

/// A property a mapping reads: a getter (a field's or a declared one) of a
/// class, or a field of a record.
final class SourceProperty {
  /// The property [name] of [type].
  const SourceProperty(this.name, this.type);

  /// Its name.
  final String name;

  /// The type of its value.
  final DartType type;
}

/// The readable properties of [type], by name: the public instance
/// getters of a class and its supertypes (without `hashCode` and
/// `runtimeType`), the fields of a record. Empty for a type no path goes
/// through.
Map<String, SourceProperty> readableProperties(
  TypeSystem typeSystem,
  DartType type,
) {
  final properties = <String, SourceProperty>{};
  switch (nonNullable(typeSystem, type)) {
    case final RecordType record:
      for (final (index, field) in record.positionalFields.indexed) {
        properties['\$${index + 1}'] = SourceProperty(
          '\$${index + 1}',
          field.type,
        );
      }
      for (final field in record.namedFields) {
        properties[field.name] = SourceProperty(field.name, field.type);
      }
    case final InterfaceType interface when !isValueType(interface):
      for (final current in [interface, ...interface.allSupertypes]) {
        if (current.isDartCoreObject) {
          continue;
        }
        for (final getter in current.getters) {
          final name = getter.name;
          if (name == null ||
              getter.isStatic ||
              getter.isPrivate ||
              name == 'hashCode' ||
              name == 'runtimeType' ||
              properties.containsKey(name)) {
            continue;
          }
          properties[name] = SourceProperty(name, getter.returnType);
        }
      }
    case _:
      break;
  }
  return properties;
}

/// One value a target's constructor takes.
final class TargetParameter {
  /// The parameter [name] of [type].
  const TargetParameter({
    required this.name,
    required this.type,
    required this.isNamed,
    required this.isRequired,
    this.defaultValue,
  });

  /// The name the property has (the field of `this.name`).
  final String name;

  /// Its type.
  final DartType type;

  /// Whether it is named.
  final bool isNamed;

  /// Whether a call must pass it: a positional one without a default, a
  /// `required` named one.
  final bool isRequired;

  /// Its default value, when it has one.
  final DartObject? defaultValue;

  /// Whether it is optional (may be left out of the call).
  bool get isOptional => !isRequired;
}

/// A property a mapping sets after the target is made: a setter, the
/// setter of a field that is not final.
final class TargetSetter {
  /// The setter [name] taking [type].
  const TargetSetter(this.name, this.type);

  /// Its name.
  final String name;

  /// The type of the value it takes.
  final DartType type;
}

/// How a target is made and filled.
sealed class TargetShape {
  const TargetShape();

  /// The constructor's values, in their order.
  List<TargetParameter> get parameters;

  /// The properties set after.
  List<TargetSetter> get setters;

  /// Every property, by name: the constructor's first.
  Map<String, DartType> get properties => {
    for (final parameter in parameters) parameter.name: parameter.type,
    for (final setter in setters)
      if (!parameters.any((p) => p.name == setter.name))
        setter.name: setter.type,
  };
}

/// A class made by a constructor.
final class ClassShape extends TargetShape {
  /// The class [type], made by [constructor] (`null`: made by a
  /// `@TargetFactory()` method, or filled as an update's target).
  const ClassShape(this.type, this.constructor, this.parameters, this.setters);

  /// The class.
  final InterfaceType type;

  /// The constructor called.
  final ConstructorElement? constructor;

  @override
  final List<TargetParameter> parameters;

  @override
  final List<TargetSetter> setters;

  /// The constructor's name, `null` for the unnamed one.
  String? get constructorName => switch (constructor?.name) {
    null || '' || 'new' => null,
    final name => name,
  };
}

/// A record, written as a literal.
final class RecordShape extends TargetShape {
  /// The record [type].
  RecordShape(this.type);

  /// The record type.
  final RecordType type;

  @override
  List<TargetParameter> get parameters => [
    for (final (index, field) in type.positionalFields.indexed)
      TargetParameter(
        name: '\$${index + 1}',
        type: field.type,
        isNamed: false,
        isRequired: true,
      ),
    for (final field in type.namedFields)
      TargetParameter(
        name: field.name,
        type: field.type,
        isNamed: true,
        isRequired: true,
      ),
  ];

  @override
  List<TargetSetter> get setters => const [];
}

/// The setters of [type] and its supertypes that a mapping may call:
/// public, of an instance, not of `Object`.
List<TargetSetter> writableProperties(InterfaceType type) {
  final setters = <String, TargetSetter>{};
  for (final current in [type, ...type.allSupertypes]) {
    if (current.isDartCoreObject) {
      continue;
    }
    for (final setter in current.setters) {
      final name = setter.name;
      if (name == null ||
          setter.isStatic ||
          setter.isPrivate ||
          setters.containsKey(name)) {
        continue;
      }
      setters[name] = TargetSetter(
        name,
        setter.formalParameters.single.type,
      );
    }
  }
  return setters.values.toList();
}

/// How a mapping makes [type] with a constructor: the one marked
/// `@MappingConstructor()`, the only public one, else the unnamed one.
/// Throws a [MappingProblem] when the choice is not clear, or when the
/// class cannot be made.
ClassShape constructedShape(InterfaceType type) {
  final element = type.element;
  final constructors = [
    for (final constructor in type.constructors)
      if (constructor.isPublic &&
          !(element is ClassElement &&
              element.isAbstract &&
              !constructor.isFactory))
        constructor,
  ];
  final marked = [
    for (final constructor in constructors)
      if (mappingConstructorChecker.hasAnnotationOf(constructor)) constructor,
  ];
  final name = element.displayName;
  if (marked.length > 1) {
    throw MappingProblem(
      '$name has several constructors marked @MappingConstructor(): '
      '${marked.map(_constructorText).join(', ')}. Keep one.',
    );
  }
  final ConstructorElement chosen;
  if (marked.isNotEmpty) {
    chosen = marked.single;
  } else if (constructors.length == 1) {
    chosen = constructors.single;
  } else if (constructors.where(_isUnnamed).firstOrNull case final unnamed?) {
    chosen = unnamed;
  } else if (constructors.isEmpty) {
    throw MappingProblem(
      element is ClassElement && element.isAbstract
          ? '$name is abstract, so a mapping cannot make one. Return a '
                'class that can be made, or add a @TargetFactory() method '
                'returning $name to the mapper.'
          : '$name has no public constructor a mapping can call. Add one, '
                'or a @TargetFactory() method returning $name to the '
                'mapper.',
    );
  } else {
    final texts = constructors.map(_constructorText).join(', ');
    throw MappingProblem(
      '$name has several constructors ($texts) '
      'and none is unnamed, so the mapping does not know which to call. '
      'Mark one @MappingConstructor().',
    );
  }
  final parameters = [
    for (final parameter in chosen.formalParameters)
      TargetParameter(
        name: _propertyName(parameter),
        type: parameter.type,
        isNamed: parameter.isNamed,
        isRequired: parameter.isRequiredPositional || parameter.isRequiredNamed,
        defaultValue: parameter.hasDefaultValue
            ? parameter.computeConstantValue()
            : null,
      ),
  ];
  return ClassShape(type, chosen, parameters, writableProperties(type));
}

/// How a mapping fills [type] without making it: an update's target, or
/// what a `@TargetFactory()` method made.
ClassShape filledShape(InterfaceType type) =>
    ClassShape(type, null, const [], writableProperties(type));

bool _isUnnamed(ConstructorElement constructor) =>
    constructor.name == null ||
    constructor.name == '' ||
    constructor.name == 'new';

String _constructorText(ConstructorElement constructor) =>
    _isUnnamed(constructor)
    ? '${constructor.enclosingElement.displayName}()'
    : '${constructor.enclosingElement.displayName}.${constructor.name}()';

// The property a constructor parameter fills: its name, which is the
// field's for `this.x` and `super.x`.
String _propertyName(FormalParameterElement parameter) => parameter.name ?? '';
