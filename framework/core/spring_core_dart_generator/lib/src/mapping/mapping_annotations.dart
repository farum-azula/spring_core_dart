// The annotations of the object mappers (`package:spring_core_dart`'s
// `src/mapping/annotations.dart`), and their values as the build reads
// them: the options of a mapper with its configuration, of one method, and
// each `@PropertyMapping`.
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

const _annotations = 'package:spring_core_dart/src/mapping/annotations.dart';

/// `@Mapper`.
const mapperChecker = TypeChecker.fromUrl('$_annotations#Mapper');

/// `@MapperConfig`.
const mapperConfigChecker = TypeChecker.fromUrl('$_annotations#MapperConfig');

/// `@PropertyMapping`.
const propertyMappingChecker = TypeChecker.fromUrl(
  '$_annotations#PropertyMapping',
);

/// `@BeanMapping`.
const beanMappingChecker = TypeChecker.fromUrl('$_annotations#BeanMapping');

/// `@InheritConfiguration`.
const inheritConfigurationChecker = TypeChecker.fromUrl(
  '$_annotations#InheritConfiguration',
);

/// `@InheritInverseConfiguration`.
const inheritInverseChecker = TypeChecker.fromUrl(
  '$_annotations#InheritInverseConfiguration',
);

/// `@ValueMapping`.
const valueMappingChecker = TypeChecker.fromUrl('$_annotations#ValueMapping');

/// `@NamedMapping`.
const namedMappingChecker = TypeChecker.fromUrl('$_annotations#NamedMapping');

/// `@MappingTarget`.
const mappingTargetChecker = TypeChecker.fromUrl(
  '$_annotations#MappingTarget',
);

/// `@MappingContext`.
const mappingContextChecker = TypeChecker.fromUrl(
  '$_annotations#MappingContext',
);

/// `@BeforeMapping`.
const beforeMappingChecker = TypeChecker.fromUrl(
  '$_annotations#BeforeMapping',
);

/// `@AfterMapping`.
const afterMappingChecker = TypeChecker.fromUrl('$_annotations#AfterMapping');

/// `@TargetFactory`.
const targetFactoryChecker = TypeChecker.fromUrl(
  '$_annotations#TargetFactory',
);

/// `@MappingCondition`.
const mappingConditionChecker = TypeChecker.fromUrl(
  '$_annotations#MappingCondition',
);

/// `@MappingConstructor`.
const mappingConstructorChecker = TypeChecker.fromUrl(
  '$_annotations#MappingConstructor',
);

/// The annotations that make a method of a mapper (or of a class it uses)
/// a helper of the mapping rather than a mapping method.
const List<TypeChecker> helperMethodCheckers = [
  beforeMappingChecker,
  afterMappingChecker,
  targetFactoryChecker,
  mappingConditionChecker,
];

/// What the build does about a property no mapping fills or reads
/// (`ReportingPolicy`).
enum Reporting {
  /// Nothing.
  ignore,

  /// A warning.
  warn,

  /// A build error.
  error,
}

/// What a method returns for sources that are all `null`
/// (`NullValueMappingStrategy`).
enum NullResult {
  /// `null`.
  returnNull,

  /// An empty target.
  returnDefault,
}

/// What an update does with a `null` source property
/// (`NullValuePropertyMappingStrategy`).
enum NullProperty {
  /// Sets `null`.
  setToNull,

  /// Sets the empty value of the type.
  setToDefault,

  /// Leaves the property.
  ignore,
}

/// When a source value is checked for `null` (`NullValueCheckStrategy`).
enum NullCheck {
  /// Where the types need it.
  onImplicitConversion,

  /// Always.
  always,
}

T? _enumValue<T extends Enum>(ConstantReader reader, String name, List<T> of) {
  final value = reader.peek(name);
  if (value == null || value.isNull) {
    return null;
  }
  final index = value.objectValue.getField('index')?.toIntValue();
  return index == null ? null : of[index];
}

List<String> _strings(ConstantReader reader, String name) => [
  for (final value in reader.peek(name)?.listValue ?? const <DartObject>[])
    ?value.toStringValue(),
];

/// The options of `@Mapper` or `@MapperConfig`, or of `@BeanMapping` and a
/// `@PropertyMapping` for the ones they have; `null` for one not set.
final class MapperOptions {
  /// The options as given.
  const MapperOptions({
    this.uses = const [],
    this.unmappedTargetPolicy,
    this.unmappedSourcePolicy,
    this.nullValueMappingStrategy,
    this.nullValuePropertyMappingStrategy,
    this.nullValueCheckStrategy,
    this.converters,
  });

  /// The options of [annotation] (a `@Mapper`, `@MapperConfig` or
  /// `@BeanMapping`).
  factory MapperOptions.read(DartObject annotation) {
    final reader = ConstantReader(annotation);
    return MapperOptions(
      uses: [
        for (final value
            in reader.peek('uses')?.listValue ?? const <DartObject>[])
          if (value.toTypeValue() case final InterfaceType type) type,
      ],
      unmappedTargetPolicy: _enumValue(
        reader,
        'unmappedTargetPolicy',
        Reporting.values,
      ),
      unmappedSourcePolicy: _enumValue(
        reader,
        'unmappedSourcePolicy',
        Reporting.values,
      ),
      nullValueMappingStrategy: _enumValue(
        reader,
        'nullValueMappingStrategy',
        NullResult.values,
      ),
      nullValuePropertyMappingStrategy: _enumValue(
        reader,
        'nullValuePropertyMappingStrategy',
        NullProperty.values,
      ),
      nullValueCheckStrategy: _enumValue(
        reader,
        'nullValueCheckStrategy',
        NullCheck.values,
      ),
      converters: reader.peek('converters')?.boolValue,
    );
  }

  /// The defaults of every mapper.
  static const defaults = MapperOptions(
    unmappedTargetPolicy: Reporting.warn,
    unmappedSourcePolicy: Reporting.ignore,
    nullValueMappingStrategy: NullResult.returnNull,
    nullValuePropertyMappingStrategy: NullProperty.setToNull,
    nullValueCheckStrategy: NullCheck.onImplicitConversion,
    converters: true,
  );

  /// The classes whose methods the mapper calls.
  final List<InterfaceType> uses;

  /// See `Mapper.unmappedTargetPolicy`.
  final Reporting? unmappedTargetPolicy;

  /// See `Mapper.unmappedSourcePolicy`.
  final Reporting? unmappedSourcePolicy;

  /// See `Mapper.nullValueMappingStrategy`.
  final NullResult? nullValueMappingStrategy;

  /// See `Mapper.nullValuePropertyMappingStrategy`.
  final NullProperty? nullValuePropertyMappingStrategy;

  /// See `Mapper.nullValueCheckStrategy`.
  final NullCheck? nullValueCheckStrategy;

  /// See `Mapper.converters`.
  final bool? converters;

  /// These options where set, else those of [fallback]; the [uses] of both.
  MapperOptions over(MapperOptions fallback) => MapperOptions(
    uses: [...uses, ...fallback.uses],
    unmappedTargetPolicy: unmappedTargetPolicy ?? fallback.unmappedTargetPolicy,
    unmappedSourcePolicy: unmappedSourcePolicy ?? fallback.unmappedSourcePolicy,
    nullValueMappingStrategy:
        nullValueMappingStrategy ?? fallback.nullValueMappingStrategy,
    nullValuePropertyMappingStrategy:
        nullValuePropertyMappingStrategy ??
        fallback.nullValuePropertyMappingStrategy,
    nullValueCheckStrategy:
        nullValueCheckStrategy ?? fallback.nullValueCheckStrategy,
    converters: converters ?? fallback.converters,
  );
}

/// One `@PropertyMapping`, as written on [method] (or inherited from it).
final class PropertyMappingModel {
  /// A mapping of [target].
  const PropertyMappingModel({
    required this.method,
    required this.target,
    this.source,
    this.ignore = false,
    this.constant,
    this.defaultValue,
    this.expression,
    this.defaultExpression,
    this.conditionExpression,
    this.dateFormat,
    this.numberFormat,
    this.qualifiedByName = const [],
    this.conditionQualifiedByName = const [],
    this.nullValuePropertyMappingStrategy,
    this.nullValueCheckStrategy,
  });

  /// The `@PropertyMapping` [annotation] of [method].
  factory PropertyMappingModel.read(
    DartObject annotation,
    MethodElement method,
  ) {
    final reader = ConstantReader(annotation);
    String? text(String name) => reader.peek(name)?.stringValue;
    return PropertyMappingModel(
      method: method,
      target: reader.read('target').stringValue,
      source: text('source'),
      ignore: reader.peek('ignore')?.boolValue ?? false,
      constant: text('constant'),
      defaultValue: text('defaultValue'),
      expression: text('expression'),
      defaultExpression: text('defaultExpression'),
      conditionExpression: text('conditionExpression'),
      dateFormat: text('dateFormat'),
      numberFormat: text('numberFormat'),
      qualifiedByName: _strings(reader, 'qualifiedByName'),
      conditionQualifiedByName: _strings(reader, 'conditionQualifiedByName'),
      nullValuePropertyMappingStrategy: _enumValue(
        reader,
        'nullValuePropertyMappingStrategy',
        NullProperty.values,
      ),
      nullValueCheckStrategy: _enumValue(
        reader,
        'nullValueCheckStrategy',
        NullCheck.values,
      ),
    );
  }

  /// The method that declares it.
  final MethodElement method;

  /// The target property.
  final String target;

  /// The source path.
  final String? source;

  /// Whether the target is left unset.
  final bool ignore;

  /// A constant, as text.
  final String? constant;

  /// The value for a `null` source, as text.
  final String? defaultValue;

  /// SpEL giving the value.
  final String? expression;

  /// SpEL giving the value for a `null` source.
  final String? defaultExpression;

  /// SpEL deciding whether the target is set.
  final String? conditionExpression;

  /// The pattern between text and dates.
  final String? dateFormat;

  /// The pattern between text and numbers.
  final String? numberFormat;

  /// The names the converting method carries.
  final List<String> qualifiedByName;

  /// The names the condition method carries.
  final List<String> conditionQualifiedByName;

  /// For this property only.
  final NullProperty? nullValuePropertyMappingStrategy;

  /// For this property only.
  final NullCheck? nullValueCheckStrategy;

  /// The mapping turned round, for `@InheritInverseConfiguration`: the
  /// source becomes the target; `null` for one that has no inverse (a
  /// constant, an expression, an ignored target, a nested source).
  PropertyMappingModel? get inverse {
    final source = this.source;
    if (ignore ||
        constant != null ||
        expression != null ||
        defaultExpression != null ||
        conditionExpression != null ||
        source == null) {
      return null;
    }
    final segments = source.split('.');
    final name =
        segments.length == 2 &&
            method.formalParameters.any((p) => p.name == segments.first)
        ? segments.last
        : segments.length == 1
        ? source
        : null;
    if (name == null) {
      return null;
    }
    return PropertyMappingModel(
      method: method,
      target: name,
      source: target,
      dateFormat: dateFormat,
      numberFormat: numberFormat,
    );
  }

  /// The attributes set besides [target], by name, for the checks of what
  /// goes together.
  List<String> get attributes => [
    if (source != null) 'source',
    if (ignore) 'ignore',
    if (constant != null) 'constant',
    if (defaultValue != null) 'defaultValue',
    if (expression != null) 'expression',
    if (defaultExpression != null) 'defaultExpression',
    if (conditionExpression != null) 'conditionExpression',
    if (dateFormat != null) 'dateFormat',
    if (numberFormat != null) 'numberFormat',
    if (qualifiedByName.isNotEmpty) 'qualifiedByName',
    if (conditionQualifiedByName.isNotEmpty) 'conditionQualifiedByName',
    if (nullValuePropertyMappingStrategy != null)
      'nullValuePropertyMappingStrategy',
    if (nullValueCheckStrategy != null) 'nullValueCheckStrategy',
  ];
}

/// The `@NamedMapping` names of [element] and of the class around it.
Set<String> namesOf(Element element) => {
  for (final declaration in [element, ?element.enclosingElement])
    if (namedMappingChecker.firstAnnotationOf(declaration) case final named?)
      ?ConstantReader(named).peek('value')?.stringValue,
};
