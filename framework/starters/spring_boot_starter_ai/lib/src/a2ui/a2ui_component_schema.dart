/// A component of the application's A2UI catalog, as the model is told of
/// it and as its replies are checked: one kind of thing the model may put
/// on a surface, its data an `@Introspected` class [T]. No widget: what
/// draws it is the client's (the Flutter AI starter's `A2uiComponent<T>`
/// is this schema with a widget builder).
///
/// The name the model writes is [name] when given, else [T]'s class name
/// as the generated introspection keeps it; `A2uiCatalogSchema.nameOf`
/// gives it. What the model is told is [T]'s JSON schema: [description]
/// (else [T]'s `@JsonClassDescription`) describes the component, and each
/// field's `@JsonPropertyDescription` its property. A2UI's types carry no
/// JSON Schema keywords, so each field's constraints are added to its
/// description: `@Max(60)` on a field described as "The temperature in
/// degrees Celsius" gives `The temperature in degrees Celsius. It must
/// satisfy {"maximum":60}.` The catalog checks them itself, against each
/// reply of the model.
///
/// A field whose type is another component's class holds one child, and a
/// list of them its children: the model writes their ids.
///
/// [T] must be an `@Introspected` class with a constructor, which the
/// catalog makes the data with; another class fails the catalog at start
/// with a `StateError`.
///
/// ```dart
/// @Introspected()
/// @JsonClassDescription("A card with one city's weather")
/// class WeatherCard {
///   const WeatherCard({required this.city, required this.temperature});
///
///   @JsonPropertyDescription('The name of the city')
///   @NotBlank()
///   final String city;
///
///   @JsonPropertyDescription('The temperature in degrees Celsius')
///   @Min(-90)
///   @Max(60)
///   final int temperature;
/// }
///
/// // Declarative: each component a bean; the starter's a2uiCatalogSchema
/// // bean gathers them.
/// @Configuration()
/// class WeatherComponents {
///   @Bean()
///   A2uiComponentSchema<WeatherCard> weatherCard() =>
///       const A2uiComponentSchema();
/// }
///
/// // Programmatic: a catalog of its own; the mapper must know the class.
/// A2uiCatalogSchema weatherCatalog(ObjectMapper mapper) => A2uiCatalogSchema(
///   const [A2uiComponentSchema<WeatherCard>()],
///   mapper,
///   id: 'weather:a2ui/v1',
/// );
/// ```
class A2uiComponentSchema<T extends Object> {
  /// The component of [T]. [name] replaces [T]'s class name as the name
  /// the model writes, and must be an A2UI identifier (a letter or `_`
  /// first, then letters, digits or `_`); [description] replaces [T]'s
  /// `@JsonClassDescription` as what the model is told the component is.
  const A2uiComponentSchema({this.name, this.description});

  /// The name the model writes for the component, or `null` for [T]'s
  /// class name from the generated introspection. Two components of one
  /// name fail the catalog at start.
  final String? name;

  /// What the component is, as the model is told, or `null` for [T]'s
  /// `@JsonClassDescription` (no description without one).
  final String? description;

  /// [T], the class of its data.
  Type get dataType => T;

  /// Whether [data] is a [T], data of this component.
  bool accepts(Object? data) => data is T;
}
