// The annotations of the object mappers. They are plain const classes;
// `spring_core_dart_generator` reads them at build time and writes each
// mapper's implementation, a class of direct Dart code: no reflection, no
// property names read at run time.

/// Marks an abstract class (or abstract interface class) as an object
/// mapper: a bean whose implementation the build writes, one method per
/// abstract method, each copying the properties of its sources into a new
/// object or into the `@MappingTarget()` it is given.
///
/// A method maps a source to a target by the names of their properties,
/// converting the values on the way (numbers, text, enums, dates,
/// durations, URIs, collections element by element) and calling the
/// mapper's other methods, or those of the mappers in [uses], for the
/// nested objects. What the names do not say goes in [PropertyMapping]s.
/// Inject the mapper as any bean; each method with one source is also a
/// `ValueConverter` of the context's `ConversionService` (see
/// [converters]).
///
/// ```dart
/// @Mapper(uses: [CustomerMapper])
/// abstract class OrderMapper {
///   @PropertyMapping(target: 'total', source: 'amount')
///   @PropertyMapping(
///     target: 'currency',
///     source: 'currency',
///     defaultExpression: r'${shop.currency:EUR}',
///   )
///   OrderView toView(Order order);
///
///   List<OrderView> toViews(List<Order> orders);
/// }
///
/// @Service()
/// class Orders {
///   Orders(this.mapper);
///   final OrderMapper mapper;
///   OrderView show(Order order) => mapper.toView(order);
/// }
/// ```
///
/// The policies left `null` come from [config], else from the defaults:
/// an unmapped target property is a build warning, an unmapped source
/// property is ignored, a `null` source gives `null`.
///
/// Spring (Java), with MapStruct:
/// ```java
/// @Mapper(componentModel = "spring", uses = CustomerMapper.class)
/// interface OrderMapper {
///   @Mapping(target = "total", source = "amount")
///   OrderView toView(Order order);
/// }
/// ```
class Mapper {
  /// Declares a mapper whose implementation the build writes.
  const Mapper({
    this.uses = const [],
    this.config,
    this.unmappedTargetPolicy,
    this.unmappedSourcePolicy,
    this.nullValueMappingStrategy,
    this.nullValuePropertyMappingStrategy,
    this.nullValueCheckStrategy,
    this.converters,
  });

  /// Other mappers (classes with `@Mapper()`) whose methods this one calls
  /// for nested objects; the container injects them. Their own [uses] are
  /// not followed; a cycle fails the build.
  final List<Type> uses;

  /// A class with `@MapperConfig()` whose options this mapper takes where
  /// it sets none itself.
  final Type? config;

  /// What a target property no source fills is: [ReportingPolicy.warn]
  /// when `null` here and in [config].
  final ReportingPolicy? unmappedTargetPolicy;

  /// What a source property no target reads is: [ReportingPolicy.ignore]
  /// when `null` here and in [config].
  final ReportingPolicy? unmappedSourcePolicy;

  /// What a method returns when its sources are all `null`:
  /// [NullValueMappingStrategy.returnNull] when `null` here and in
  /// [config].
  final NullValueMappingStrategy? nullValueMappingStrategy;

  /// What an update method (with a `@MappingTarget()`) does with a source
  /// property that is `null`: [NullValuePropertyMappingStrategy.setToNull]
  /// when `null` here and in [config].
  final NullValuePropertyMappingStrategy? nullValuePropertyMappingStrategy;

  /// When a property's value is checked for `null` before it is set:
  /// [NullValueCheckStrategy.onImplicitConversion] when `null` here and in
  /// [config].
  final NullValueCheckStrategy? nullValueCheckStrategy;

  /// Whether each method with one source and a result is a
  /// `ValueConverter` bean, which the context adds to its
  /// `ConversionService`, so `conversionService.convert<OrderView>(order)`
  /// calls it. `true` when `null` here and in [config]. The cost: one bean
  /// definition per such method, made when the context starts; `false`
  /// leaves them out.
  final bool? converters;
}

/// Options several mappers share: a mapper names the class in
/// `@Mapper(config: ...)` and takes each option it sets none of itself.
///
/// ```dart
/// @MapperConfig(unmappedTargetPolicy: ReportingPolicy.error)
/// abstract class StrictMappers {}
///
/// @Mapper(config: StrictMappers)
/// abstract class OrderMapper { ... }
/// ```
///
/// Spring (Java), with MapStruct:
/// ```java
/// @MapperConfig(unmappedTargetPolicy = ReportingPolicy.ERROR)
/// interface StrictMappers {}
/// ```
class MapperConfig {
  /// Declares shared mapper options.
  const MapperConfig({
    this.uses = const [],
    this.unmappedTargetPolicy,
    this.unmappedSourcePolicy,
    this.nullValueMappingStrategy,
    this.nullValuePropertyMappingStrategy,
    this.nullValueCheckStrategy,
    this.converters,
  });

  /// Mappers every mapper of this configuration uses, after its own.
  final List<Type> uses;

  /// See [Mapper.unmappedTargetPolicy].
  final ReportingPolicy? unmappedTargetPolicy;

  /// See [Mapper.unmappedSourcePolicy].
  final ReportingPolicy? unmappedSourcePolicy;

  /// See [Mapper.nullValueMappingStrategy].
  final NullValueMappingStrategy? nullValueMappingStrategy;

  /// See [Mapper.nullValuePropertyMappingStrategy].
  final NullValuePropertyMappingStrategy? nullValuePropertyMappingStrategy;

  /// See [Mapper.nullValueCheckStrategy].
  final NullValueCheckStrategy? nullValueCheckStrategy;

  /// See [Mapper.converters].
  final bool? converters;
}

/// How one target property of a mapper method is filled, where the names
/// alone do not say it. Repeat it for each property.
///
/// One of [source], [constant], [expression] or [ignore] says where the
/// value comes from; without any, the source property of the same name.
///
/// - [source]: a property of the source, or a path (`customer.address.city`,
///   read with `?.` where a step may be `null`); with several sources the
///   path starts with a parameter's name (`order.number`).
/// - [constant]: text converted to the property's type by the build
///   (`'42'` for an `int`, `'paid'` for an enum, `'PT5M'` for a
///   `Duration`).
/// - [expression]: SpEL, evaluated for each call. It sees the method's
///   parameters (`#order`), its `@MappingContext()` parameters, the
///   mapper's own members by their bare names, the beans (`@clock.now()`)
///   and property placeholders (`${shop.currency:EUR}`, a `String`). The
///   build compiles it to Dart and checks it.
/// - [defaultValue] and [defaultExpression]: the value when the source
///   value is `null`.
/// - [conditionExpression]: SpEL giving a `bool`; when `false` the
///   property is not set.
/// - [dateFormat] and [numberFormat]: the pattern for a conversion between
///   text and a `DateTime` (`yyyy-MM-dd`) or a number (`#,##0.00`).
/// - [qualifiedByName]: the `@NamedMapping` method that converts the value.
///
/// ```dart
/// @PropertyMapping(target: 'city', source: 'customer.address.city')
/// @PropertyMapping(target: 'status', constant: 'open')
/// @PropertyMapping(
///   target: 'placed',
///   source: 'placedAt',
///   dateFormat: 'yyyy-MM-dd',
/// )
/// @PropertyMapping(target: 'shippedAt', expression: '@clock.now()')
/// @PropertyMapping(target: 'internalNote', ignore: true)
/// OrderView toView(Order order);
/// ```
///
/// Spring (Java), with MapStruct: `@Mapping`, whose expressions are Java
/// (`expression = "java(...)"`); here they are SpEL.
class PropertyMapping {
  /// Maps the property [target].
  const PropertyMapping({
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

  /// The name of the target property: a constructor parameter, a field or
  /// a setter of the target class.
  final String target;

  /// The source property or path; `null` for the property named [target].
  final String? source;

  /// Leaves [target] unset, and out of the unmapped properties.
  final bool ignore;

  /// A value for [target] whatever the sources hold, as text converted to
  /// its type.
  final String? constant;

  /// The value, as text converted to the type, when the source is `null`.
  final String? defaultValue;

  /// SpEL computing the value; used without [source].
  final String? expression;

  /// SpEL computing the value when the source is `null`.
  final String? defaultExpression;

  /// SpEL deciding, for each call, whether [target] is set.
  final String? conditionExpression;

  /// The pattern between text and a `DateTime` (the letters of Java's
  /// `DateTimeFormatter`: `yyyy-MM-dd HH:mm`); text without an offset is
  /// read as UTC, and a date is written in its own time zone.
  final String? dateFormat;

  /// The pattern between text and a number (Java's `DecimalFormat`:
  /// `#,##0.00`, `0.#%`).
  final String? numberFormat;

  /// The names (`@NamedMapping`) the method converting the value carries,
  /// on itself or on its class.
  final List<String> qualifiedByName;

  /// The names (`@NamedMapping`) of the `@MappingCondition()` method that
  /// decides whether [target] is set.
  final List<String> conditionQualifiedByName;

  /// For this property, in place of the method's and the mapper's.
  final NullValuePropertyMappingStrategy? nullValuePropertyMappingStrategy;

  /// For this property, in place of the method's and the mapper's.
  final NullValueCheckStrategy? nullValueCheckStrategy;
}

/// Options of one mapper method as a whole.
///
/// ```dart
/// // Only what is named is copied.
/// @BeanMapping(ignoreByDefault: true)
/// @PropertyMapping(target: 'number')
/// OrderSummary summarize(Order order);
/// ```
///
/// Spring (Java), with MapStruct: `@BeanMapping`.
class BeanMapping {
  /// Options of the method.
  const BeanMapping({
    this.ignoreByDefault = false,
    this.ignoreUnmappedSourceProperties = const [],
    this.unmappedTargetPolicy,
    this.unmappedSourcePolicy,
    this.nullValueMappingStrategy,
    this.nullValuePropertyMappingStrategy,
    this.nullValueCheckStrategy,
    this.qualifiedByName = const [],
  });

  /// Maps only the targets of the method's [PropertyMapping]s (inherited
  /// ones too); every other property is left as an ignored one is: out of
  /// the constructor call (or `null` for a nullable parameter), its setter
  /// not called, and nothing reported as unmapped. A required parameter of
  /// the constructor needs a [PropertyMapping] of its own.
  final bool ignoreByDefault;

  /// Source properties never reported as unmapped.
  final List<String> ignoreUnmappedSourceProperties;

  /// In place of the mapper's.
  final ReportingPolicy? unmappedTargetPolicy;

  /// In place of the mapper's.
  final ReportingPolicy? unmappedSourcePolicy;

  /// In place of the mapper's.
  final NullValueMappingStrategy? nullValueMappingStrategy;

  /// In place of the mapper's.
  final NullValuePropertyMappingStrategy? nullValuePropertyMappingStrategy;

  /// In place of the mapper's.
  final NullValueCheckStrategy? nullValueCheckStrategy;

  /// The names (`@NamedMapping`) that choose the `@TargetFactory()` method
  /// making the target and the `@BeforeMapping()` and `@AfterMapping()`
  /// methods called around the mapping: with names, only those carrying
  /// all of them (on the method or its class); without, only those
  /// carrying none. A name no such method carries fails the build.
  ///
  /// On a method mapping a `List`, `Set` or `Map`, the names choose the
  /// method that maps each element (in MapStruct,
  /// `@IterableMapping(qualifiedByName)` and `@MapMapping`); on a method
  /// returning a value that another method converts, that method.
  final List<String> qualifiedByName;
}

/// Takes the [PropertyMapping]s of another method of the mapper with the
/// same source and target types (the one called [name] when several are),
/// before the method's own, which win for a target they name too.
///
/// ```dart
/// @PropertyMapping(target: 'total', source: 'amount')
/// OrderView toView(Order order);
///
/// @InheritConfiguration()
/// void updateView(Order order, @MappingTarget() OrderView view);
/// ```
///
/// Spring (Java), with MapStruct: `@InheritConfiguration`.
class InheritConfiguration {
  /// Inherits from the method [name], or the only one that fits.
  const InheritConfiguration({this.name});

  /// The method to inherit from; `null` for the only one that fits.
  final String? name;
}

/// Takes the [PropertyMapping]s of the method mapping the other way (its
/// source is this method's target and its target this method's source),
/// turned round: `target: 'total', source: 'amount'` becomes
/// `target: 'amount', source: 'total'`. Mappings with a constant or an
/// expression, and ignored ones, have no inverse and are left out.
///
/// ```dart
/// @PropertyMapping(target: 'total', source: 'amount')
/// OrderView toView(Order order);
///
/// @InheritInverseConfiguration()
/// Order toOrder(OrderView view);
/// ```
///
/// Spring (Java), with MapStruct: `@InheritInverseConfiguration`.
class InheritInverseConfiguration {
  /// Inherits from the method [name], or the only one that fits.
  const InheritInverseConfiguration({this.name});

  /// The method to inherit from; `null` for the only one that fits.
  final String? name;
}

/// Maps one value of a source enum to one of the target enum, on a method
/// whose source and result are enums. The other values map by name.
/// [MappingConstants] gives the special sources and targets.
///
/// ```dart
/// @ValueMapping(source: 'cancelled', target: 'closed')
/// @ValueMapping(source: MappingConstants.anyRemaining, target: 'open')
/// PublicStatus toPublic(OrderStatus status);
/// ```
///
/// Spring (Java), with MapStruct: `@ValueMapping`.
class ValueMapping {
  /// Maps the source value [source] to the target value [target].
  const ValueMapping({required this.source, required this.target});

  /// The name of a value of the source enum, or one of
  /// [MappingConstants.anyRemaining], [MappingConstants.anyUnmapped] and
  /// [MappingConstants.nullValue].
  final String source;

  /// The name of a value of the target enum, or
  /// [MappingConstants.nullValue] or [MappingConstants.throwException].
  final String target;
}

/// The special values of [ValueMapping].
///
/// Spring (Java), with MapStruct: `MappingConstants`.
abstract final class MappingConstants {
  /// As a [ValueMapping.source]: every source value no other mapping
  /// names and whose name the target lacks.
  static const anyRemaining = '<ANY_REMAINING>';

  /// As a [ValueMapping.source]: every source value no other mapping
  /// names, whatever the target has.
  static const anyUnmapped = '<ANY_UNMAPPED>';

  /// As a [ValueMapping.source]: a `null` source; as a target: `null`.
  static const nullValue = '<NULL>';

  /// As a [ValueMapping.target]: the method throws an `ArgumentError`.
  static const throwException = '<THROW_EXCEPTION>';
}

/// Names a method of a mapper (or the mapper itself) so that a
/// [PropertyMapping.qualifiedByName] can choose it (a
/// [BeanMapping.qualifiedByName], for a `@TargetFactory()`,
/// `@BeforeMapping()` or `@AfterMapping()` method). A named method is used
/// only where it is chosen so.
///
/// ```dart
/// @NamedMapping('cents')
/// int toCents(double amount) => (amount * 100).round();
///
/// @PropertyMapping(
///   target: 'cents',
///   source: 'amount',
///   qualifiedByName: ['cents'],
/// )
/// PriceView toView(Price price);
/// ```
///
/// Spring (Java), with MapStruct: `@Named` (a name `Named` has here
/// already: Jakarta's stereotype).
class NamedMapping {
  /// The name [value].
  const NamedMapping(this.value);

  /// The name.
  final String value;
}

/// The parameter of a mapper method that is the object to fill, instead
/// of a new one. The method returns `void` or the target.
///
/// ```dart
/// void update(OrderForm form, @MappingTarget() Order order);
/// ```
///
/// Spring (Java), with MapStruct: `@MappingTarget`.
class MappingTarget {
  /// Marks the target parameter.
  const MappingTarget();
}

/// A parameter of a mapper method that is no source: it is passed on to
/// the methods it calls that take one of its type, to the
/// `@BeforeMapping()` and `@AfterMapping()` methods and to the
/// expressions (`#locale`).
///
/// ```dart
/// OrderView toView(Order order, @MappingContext() Locale locale);
/// ```
///
/// Spring (Java), with MapStruct: `@Context`.
class MappingContext {
  /// Marks a context parameter.
  const MappingContext();
}

/// A method of a mapper (of a mapper it uses, or of the class of a
/// `@MappingContext()` parameter) called at the start of every mapper
/// method whose parameters can fill its own: sources by type, the
/// `@MappingTarget()` (an update's, or the new target once it is made) and
/// the context parameters. It returns `void`. One with a [NamedMapping] is
/// called only by the methods whose [BeanMapping.qualifiedByName] names
/// it, and those call only the named ones.
///
/// ```dart
/// @BeforeMapping()
/// void check(Order order) => order.validate();
/// ```
///
/// Spring (Java), with MapStruct: `@BeforeMapping`.
class BeforeMapping {
  /// Marks a method called before mapping.
  const BeforeMapping();
}

/// A method called at the end of every mapper method whose parameters can
/// fill its own, as [BeforeMapping] says; it returns `void`.
///
/// ```dart
/// @AfterMapping()
/// void mark(@MappingTarget() OrderView view) => view.mapped = true;
/// ```
///
/// Spring (Java), with MapStruct: `@AfterMapping`.
class AfterMapping {
  /// Marks a method called after mapping.
  const AfterMapping();
}

/// A method of a mapper (or of a mapper it uses) that makes the targets of
/// its result type, instead of a constructor: every property is then set
/// on what it returns. It takes no parameters, or sources and context
/// parameters of the mapper method. One with a [NamedMapping] makes the
/// targets only of the methods whose [BeanMapping.qualifiedByName] names
/// it, and those use only the named ones.
///
/// ```dart
/// @TargetFactory()
/// OrderView newView() => OrderView.blank();
/// ```
///
/// Spring (Java), with MapStruct: `@ObjectFactory`.
class TargetFactory {
  /// Marks a factory of targets.
  const TargetFactory();
}

/// A method returning a `bool` that decides whether a property is set: its
/// parameter takes the source value. Without a [NamedMapping] it applies
/// to every property whose value it can take; with one, only where
/// [PropertyMapping.conditionQualifiedByName] names it.
///
/// ```dart
/// @MappingCondition()
/// bool isPresent(String? value) => value != null && value.isNotEmpty;
/// ```
///
/// Spring (Java), with MapStruct: `@Condition`.
class MappingCondition {
  /// Marks a condition method.
  const MappingCondition();
}

/// The constructor of a target class that mappers call, when the class has
/// several. Without it: the only public generative constructor, else the
/// unnamed one.
///
/// ```dart
/// class OrderView {
///   OrderView.empty();
///
///   @MappingConstructor()
///   OrderView(this.number, this.total);
///   ...
/// }
/// ```
///
/// Spring (Java), with MapStruct: `@Default` on a constructor.
class MappingConstructor {
  /// Marks the constructor mappers call.
  const MappingConstructor();
}

/// What the build does about a property no mapping fills or reads.
///
/// Spring (Java), with MapStruct: `ReportingPolicy`.
enum ReportingPolicy {
  /// Nothing.
  ignore,

  /// A warning of the build.
  warn,

  /// A build error.
  error,
}

/// What a mapper method returns when its sources are all `null`.
///
/// Spring (Java), with MapStruct: `NullValueMappingStrategy`.
enum NullValueMappingStrategy {
  /// `null`; the method's result must be nullable.
  returnNull,

  /// An empty target: a new object with no property set, an empty list,
  /// set or map.
  returnDefault,
}

/// What an update method does with a source property that is `null`.
///
/// Spring (Java), with MapStruct: `NullValuePropertyMappingStrategy`.
enum NullValuePropertyMappingStrategy {
  /// Sets the target property to `null` (leaves it as it is when it cannot
  /// be `null`).
  setToNull,

  /// Sets the empty value of its type: `''`, `0`, `false`, an empty
  /// collection, a new object of a class with a constructor taking no
  /// arguments.
  setToDefault,

  /// Leaves the target property as it is.
  ignore,
}

/// When the value of a source property is checked for `null`.
///
/// Spring (Java), with MapStruct: `NullValueCheckStrategy`.
enum NullValueCheckStrategy {
  /// Where a `null` could not be converted or assigned (the types decide);
  /// a `null` the target property accepts is set.
  onImplicitConversion,

  /// Always: a `null` source value leaves the property unset (or to its
  /// constructor's default).
  always,
}
