import 'dart:convert';

import 'package:spring_core_dart/src/beans/introspection.dart';
import 'package:spring_core_dart/src/beans/type_info.dart';
import 'package:spring_core_dart/src/core/convert/default_conversion_service.dart';
import 'package:spring_core_dart/src/json/annotations.dart';
import 'package:spring_core_dart/src/json/date_format.dart';
import 'package:spring_core_dart/src/json/json_exception.dart';
import 'package:spring_core_dart/src/json/json_mapper.dart';
import 'package:spring_core_dart/src/json/json_node.dart';
import 'package:spring_core_dart/src/json/json_serializer.dart';
import 'package:spring_core_dart/src/json/naming.dart';
import 'package:spring_core_dart/src/json/schema/json_schema.dart';
import 'package:spring_core_dart/src/json/schema/json_schema_source.dart';
import 'package:spring_core_dart/src/json/stream_constraints.dart';

/// Converts Dart objects to JSON and back: the one place where models,
/// JSON text, decoded maps and [JsonNode] trees meet.
///
/// Dart has no runtime reflection, so turning a class into JSON usually
/// takes hand-written or generated `toJson` / `fromJson` code per class.
/// The mapper instead reads metadata the generator writes for classes
/// marked `@Introspected()`, so it also works in AOT, Flutter, the web and
/// minified builds. Use it wherever JSON crosses a boundary: files,
/// message queues, caches, HTTP clients written by hand. The web and
/// RestClient starters already use it for request and response bodies, so a
/// controller or client only declares the model types. In Spring Boot the
/// mapper is a bean configured from `spring.json.*`: inject it rather
/// than creating one, so every part of the application writes the same
/// JSON.
///
/// A class becomes JSON-ready with `@Introspected()`; classes of the same
/// package that it uses (property and constructor types) are introspected
/// too. Immutable classes are created through their constructor (`final`
/// fields, `required` and default values; a missing optional property
/// keeps its default); classes with setters and a no-argument constructor
/// work too. A class with its own `fromJson` / `toJson` (from
/// `json_serializable` or `freezed`, say) is converted with those. Generic
/// classes (`Page<T>`) are read with their type arguments:
/// `readValue(json, GenericType<Page<Book>>([ClassType<Book>()]))`.
/// Failures throw a [JsonMappingException] naming the place, such as
/// `items[2].price: expected a number, got "abc"`.
///
/// ```dart
/// @Introspected()
/// class Book {
///   const Book({
///     required this.isbn,
///     required this.title,
///     this.tags = const [],
///   });
///   final String isbn;
///   final String title;
///   final List<String> tags;
/// }
///
/// // Store books in a file and load them back.
/// final mapper = context.getBean<ObjectMapper>(); // or JsonMapper.builder()...build()
/// final json = mapper.writeValueAsString(book);   // {"isbn":"1","tags":[],"title":"Dune"}
/// final again = mapper.readValue<Book>(json);
/// final books = mapper.readList<Book>('[{"isbn":"1","title":"Dune"}]');
/// final tree = mapper.readTree(json);             // JsonNode
/// ```
///
/// Built-in conversions: `String`, `int` (a number with a fraction is
/// truncated, like Jackson's `ACCEPT_FLOAT_AS_INT`; out of range fails),
/// `double`, `num` (`NaN` and infinities as the strings `"NaN"`,
/// `"Infinity"`, `"-Infinity"`, like Jackson), `bool`, `DateTime`,
/// `Duration`, `Uri`, `BigInt` (as a string), enums (by name or
/// `@JsonValue`; read also by index), `List`, `Set`, `Map`, nullable types
/// (`""` reads as `null` for nullable numbers, booleans, dates and
/// durations), [JsonNode] trees and nested objects. `Map<String, dynamic>`,
/// `List<dynamic>` and `Object?` read without a type are the plain decoded
/// JSON. Anything else needs a [JsonSerializer] / [JsonDeserializer].
///
/// A `DateTime` is ISO-8601, as Jackson writes an `OffsetDateTime`:
/// `2026-01-01T12:00:00.000+02:00` for a local time, `Z` for UTC,
/// converted to [timeZone] when set. It is read strictly; text without an
/// offset is in [timeZone], else UTC. With [writeDatesAsTimestamps] it is a
/// number instead: seconds with the fraction (`1767268800.5`) like Jackson
/// 3, or milliseconds without [writeDateTimestampsAsNanoseconds]. A
/// `Duration` is ISO-8601 such as `PT1M30S` (also read from `90s`), or
/// seconds / milliseconds the same way with [writeDurationsAsTimestamps].
///
/// Annotations: `@JsonProperty`, `@JsonAlias`, `@JsonIgnore`,
/// `@JsonIgnoreProperties`, `@JsonInclude`, `@JsonPropertyOrder`,
/// `@JsonCreator`, `@JsonValue`, `@JsonFormat`, `@JsonNaming`,
/// `@JsonView`, `@JsonUnwrapped`, `@JsonAnyGetter` / `@JsonAnySetter`,
/// polymorphism with `@JsonTypeInfo` / `@JsonSubTypes` / `@JsonTypeName`,
/// and `@JsonRootName` for documents that wrap their object
/// ([unwrapRootValue], [wrapRootValue], [ObjectReader.withRootName]).
///
/// Spring (Java):
/// ```java
/// JsonMapper mapper = JsonMapper.builder().build();
/// String json = mapper.writeValueAsString(book);
/// Book again = mapper.readValue(json, Book.class);
/// List<Book> books =
///     mapper.readValue(json, new TypeReference<List<Book>>() {});
/// ```
class ObjectMapper {
  /// A mapper reading class metadata from [introspector] (the context's one
  /// in an application; [Introspector.shared] by default). Every setting
  /// is optional; the defaults are those of Jackson 3 and Spring Boot.
  ///
  /// - [namingStrategy] turns Dart names into JSON names.
  /// - [inclusion] decides which values are written.
  /// - [failOnUnknownProperties] rejects JSON properties a class does not
  ///   have (off, like Spring Boot).
  /// - [acceptFloatAsInt] truncates numbers with a fraction read into an
  ///   `int` (on, like Jackson).
  /// - [failOnNullForPrimitives] rejects a JSON `null` or a missing
  ///   constructor parameter for a non-nullable `int`, `double`, `num` or
  ///   `bool` (on, like Jackson 3; off reads them as `0` / `false`).
  /// - [writeDatesAsTimestamps] / [writeDurationsAsTimestamps] write
  ///   `DateTime` / `Duration` as numbers (off, like Jackson 3), in seconds
  ///   with the fraction ([writeDateTimestampsAsNanoseconds], on) or
  ///   milliseconds. Numbers are read as seconds when
  ///   [readDateTimestampsAsNanoseconds] (on), else as milliseconds; a
  ///   number with a fraction is always seconds.
  /// - [timeZone] (`UTC`, `Z` or a fixed offset such as `+02:00` or
  ///   `GMT+2`) is the offset dates are written in and dates without an
  ///   offset are read in; a named zone throws an [ArgumentError].
  /// - [indentOutput] pretty-prints.
  /// - [wrapRootValue] / [unwrapRootValue] write and read a root object of
  ///   an introspected class wrapped in an object with one property,
  ///   named by its `@JsonRootName` or else after the class (off, like
  ///   Jackson).
  /// - [sortPropertiesAlphabetically] writes the properties of an object
  ///   sorted by JSON name (Jackson 3's default,
  ///   `MapperFeature.SORT_PROPERTIES_ALPHABETICALLY`), a class's
  ///   constructor parameters first (like `SORT_CREATOR_PROPERTIES_FIRST`);
  ///   `false` writes them in declaration order (Jackson 2's, superclass
  ///   first). `@JsonPropertyOrder` wins either way.
  /// - [defaultViewInclusion] includes properties without `@JsonView` when a
  ///   view is active (off, like Jackson 3).
  /// - [serializers] and [deserializers] handle types the mapper does not
  ///   know; those of [modules] come after them.
  /// - [schemaResolver] finds the JSON Schema of a class marked
  ///   `@JsonSchemaSource`, which its JSON is checked against before it is
  ///   read (none by default: nothing is checked).
  /// - [streamReadConstraints] and [streamWriteConstraints] limit the
  ///   JSON read and written (nesting depth 500, numbers of 1 000 digits,
  ///   ... as Jackson 3).
  ObjectMapper({
    Introspector? introspector,
    this.namingStrategy = PropertyNamingStrategy.lowerCamelCase,
    this.inclusion = JsonInclusion.always,
    this.failOnUnknownProperties = false,
    this.acceptFloatAsInt = true,
    this.failOnNullForPrimitives = true,
    this.writeDatesAsTimestamps = false,
    this.writeDurationsAsTimestamps = false,
    this.writeDateTimestampsAsNanoseconds = true,
    this.readDateTimestampsAsNanoseconds = true,
    this.timeZone,
    this.indentOutput = false,
    this.wrapRootValue = false,
    this.unwrapRootValue = false,
    this.sortPropertiesAlphabetically = true,
    this.defaultViewInclusion = false,
    Iterable<JsonSerializer<Object>> serializers = const [],
    Iterable<JsonDeserializer<Object>> deserializers = const [],
    Iterable<JsonModule> modules = const [],
    this.schemaResolver,
    this.streamReadConstraints = const StreamReadConstraints(),
    this.streamWriteConstraints = const StreamWriteConstraints(),
  }) : introspector = introspector ?? Introspector.shared,
       _offset = timeZone == null ? null : parseTimeZone(timeZone),
       _view = null,
       _rootName = null,
       serializers = List.unmodifiable([
         ...serializers,
         for (final module in modules) ...module.serializers,
       ]),
       deserializers = List.unmodifiable([
         ...deserializers,
         for (final module in modules) ...module.deserializers,
       ]);

  // A copy of [other] for a reader or a writer: with a view, or a root name
  // of its own, else those of [other].
  ObjectMapper._derived(ObjectMapper other, {Type? view, String? rootName})
    : _view = view ?? other._view,
      _rootName = rootName ?? other._rootName,
      wrapRootValue = other.wrapRootValue,
      unwrapRootValue = other.unwrapRootValue,
      introspector = other.introspector,
      namingStrategy = other.namingStrategy,
      inclusion = other.inclusion,
      failOnUnknownProperties = other.failOnUnknownProperties,
      acceptFloatAsInt = other.acceptFloatAsInt,
      failOnNullForPrimitives = other.failOnNullForPrimitives,
      writeDatesAsTimestamps = other.writeDatesAsTimestamps,
      writeDurationsAsTimestamps = other.writeDurationsAsTimestamps,
      writeDateTimestampsAsNanoseconds = other.writeDateTimestampsAsNanoseconds,
      readDateTimestampsAsNanoseconds = other.readDateTimestampsAsNanoseconds,
      timeZone = other.timeZone,
      _offset = other._offset,
      indentOutput = other.indentOutput,
      sortPropertiesAlphabetically = other.sortPropertiesAlphabetically,
      defaultViewInclusion = other.defaultViewInclusion,
      serializers = other.serializers,
      deserializers = other.deserializers,
      schemaResolver = other.schemaResolver,
      streamReadConstraints = other.streamReadConstraints,
      streamWriteConstraints = other.streamWriteConstraints;

  /// Where class metadata comes from: the generated introspections of the
  /// `@Introspected` classes.
  final Introspector introspector;

  /// How Dart property names become JSON names, for classes without
  /// `@JsonNaming` and properties without a `@JsonProperty` name.
  final PropertyNamingStrategy namingStrategy;

  /// Which property values are written, for properties and classes without
  /// `@JsonInclude`.
  final JsonInclusion inclusion;

  /// Whether a JSON property a class does not have is an error rather than
  /// skipped; `@JsonIgnoreProperties(ignoreUnknown: true)` and
  /// `@JsonAnySetter` override it per class.
  final bool failOnUnknownProperties;

  /// Whether a number with a fraction read into an `int` is truncated
  /// (Jackson's `ACCEPT_FLOAT_AS_INT`); otherwise it is an error.
  final bool acceptFloatAsInt;

  /// Whether a JSON `null` (or a missing constructor parameter) for a
  /// non-nullable `int`, `double`, `num` or `bool` is an error (Jackson's
  /// `FAIL_ON_NULL_FOR_PRIMITIVES`, on by default since Jackson 3);
  /// otherwise it is read as `0` / `false`.
  final bool failOnNullForPrimitives;

  /// Whether `DateTime` is written as a number instead of ISO-8601 text.
  final bool writeDatesAsTimestamps;

  /// Whether `Duration` is written as a number instead of ISO-8601 text.
  final bool writeDurationsAsTimestamps;

  /// Whether timestamps are written as seconds with the fraction (Jackson
  /// 3's `WRITE_DATE_TIMESTAMPS_AS_NANOSECONDS`), not milliseconds.
  final bool writeDateTimestampsAsNanoseconds;

  /// Whether integer timestamps are read as seconds (Jackson 3's
  /// `READ_DATE_TIMESTAMPS_AS_NANOSECONDS`), not milliseconds.
  final bool readDateTimestampsAsNanoseconds;

  /// The time zone dates are written in and dates without an offset are
  /// read in (Jackson's `setTimeZone`, `spring.json.time-zone`): `UTC`,
  /// `Z` or a fixed offset; `null` writes each `DateTime` in its own zone
  /// (local or UTC) and reads in UTC.
  final String? timeZone;

  final Duration? _offset;

  /// Whether [writeValueAsString] indents its output for people to read.
  final bool indentOutput;

  /// Whether [writeValueAsString] wraps a root object of an introspected
  /// class in an object with one property, named by the class's
  /// `@JsonRootName` or else after the class (Jackson's
  /// `WRAP_ROOT_VALUE`). [valueToTree] never wraps.
  final bool wrapRootValue;

  /// Whether a root object of an introspected class is read out of the
  /// object with one property that wraps it, named by the class's
  /// `@JsonRootName` or else after the class (Jackson's
  /// `UNWRAP_ROOT_VALUE`): [readValue], [treeToValue] and what reads
  /// through them. [convertValue] never unwraps.
  final bool unwrapRootValue;

  /// Whether the properties of an object are written sorted by JSON name
  /// (constructor parameters first), instead of in declaration order;
  /// `spring.json.mapper.sort-properties-alphabetically`.
  final bool sortPropertiesAlphabetically;

  /// Whether properties without `@JsonView` are included when a view is
  /// active (Jackson's `DEFAULT_VIEW_INCLUSION`).
  final bool defaultViewInclusion;

  /// The custom serializers, including those of the modules, tried in order
  /// before the built-in conversions.
  final List<JsonSerializer<Object>> serializers;

  /// The custom deserializers, including those of the modules, tried in
  /// order before the built-in conversions.
  final List<JsonDeserializer<Object>> deserializers;

  /// Finds the JSON Schema of a `@JsonSchemaSource` location; `null` (the
  /// default) checks no JSON against a schema.
  ///
  /// When a class whose introspection carries `@JsonSchemaSource` is read
  /// (the whole document, or a property, list element or map value of
  /// that class) and the resolver gives a schema for its location, the
  /// decoded JSON of that value is checked before it is read; violations
  /// throw a [JsonSchemaValidationException] listing them. A class read
  /// by a [JsonDeserializer] is not checked. The resolver is asked once
  /// per location; a `null` answer checks nothing.
  ///
  /// ```dart
  /// final mapper = ObjectMapper(
  ///   schemaResolver: (location) => schemas[location],
  /// );
  /// ```
  final JsonSchemaResolver? schemaResolver;

  /// The limits a JSON text must stay within to be read: a text over one
  /// is refused before it is decoded
  /// (`spring.json.factory.constraints.read.*`).
  final StreamReadConstraints streamReadConstraints;

  /// The limits of the JSON this mapper writes: an object graph nested
  /// deeper fails the write (`spring.json.factory.constraints.write.*`).
  final StreamWriteConstraints streamWriteConstraints;

  final _schemas = <String, JsonSchema?>{};

  final Type? _view;

  // The property every root value is wrapped in, whatever its type and
  // the features: an [ObjectReader.withRootName] or
  // [ObjectWriter.withRootName].
  final String? _rootName;

  static final _conversion = DefaultConversionService();
  static final _patterns = <String, DatePattern>{};
  final _classes = <Introspection<Object>, _ClassInfo>{};
  final _polymorphisms = <Introspection<Object>, _Polymorphism>{};

  // dart2js: every number is a double, `int` is exact up to 2^53.
  static const bool _web = identical(0, 0.0);
  static const double _intLimit = _web
      ? 9007199254740992.0
      : 9223372036854775808.0;

  /// Whether [feature] is on in this mapper; a feature this mapper does not
  /// know gives its default.
  bool isEnabled(JsonFeature feature) => switch (feature) {
    SerializationFeature.indentOutput => indentOutput,
    SerializationFeature.wrapRootValue => wrapRootValue,
    DeserializationFeature.unwrapRootValue => unwrapRootValue,
    DeserializationFeature.failOnUnknownProperties => failOnUnknownProperties,
    DeserializationFeature.acceptFloatAsInt => acceptFloatAsInt,
    DeserializationFeature.failOnNullForPrimitives => failOnNullForPrimitives,
    DateTimeFeature.writeDatesAsTimestamps => writeDatesAsTimestamps,
    DateTimeFeature.writeDurationsAsTimestamps => writeDurationsAsTimestamps,
    DateTimeFeature.writeDateTimestampsAsNanoseconds =>
      writeDateTimestampsAsNanoseconds,
    DateTimeFeature.readDateTimestampsAsNanoseconds =>
      readDateTimestampsAsNanoseconds,
    MapperFeature.sortPropertiesAlphabetically => sortPropertiesAlphabetically,
    MapperFeature.defaultViewInclusion => defaultViewInclusion,
    _ => feature.enabledByDefault,
  };

  /// Returns a builder holding this mapper's settings, serializers and
  /// deserializers, to derive a variant; this mapper stays unchanged
  /// (Jackson 3's `rebuild()`).
  ///
  /// ```dart
  /// // The same JSON, but strict about unknown properties.
  /// final strict = mapper.rebuild()
  ///     .enable(DeserializationFeature.failOnUnknownProperties)
  ///     .build();
  /// ```
  JsonMapperBuilder rebuild() => JsonMapperBuilder()
      .introspector(introspector)
      .propertyNamingStrategy(namingStrategy)
      .defaultPropertyInclusion(inclusion)
      .defaultTimeZone(timeZone)
      .configure(SerializationFeature.indentOutput, indentOutput)
      .configure(SerializationFeature.wrapRootValue, wrapRootValue)
      .configure(DeserializationFeature.unwrapRootValue, unwrapRootValue)
      .configure(
        DeserializationFeature.failOnUnknownProperties,
        failOnUnknownProperties,
      )
      .configure(DeserializationFeature.acceptFloatAsInt, acceptFloatAsInt)
      .configure(
        DeserializationFeature.failOnNullForPrimitives,
        failOnNullForPrimitives,
      )
      .configure(DateTimeFeature.writeDatesAsTimestamps, writeDatesAsTimestamps)
      .configure(
        DateTimeFeature.writeDurationsAsTimestamps,
        writeDurationsAsTimestamps,
      )
      .configure(
        DateTimeFeature.writeDateTimestampsAsNanoseconds,
        writeDateTimestampsAsNanoseconds,
      )
      .configure(
        DateTimeFeature.readDateTimestampsAsNanoseconds,
        readDateTimestampsAsNanoseconds,
      )
      .configure(
        MapperFeature.sortPropertiesAlphabetically,
        sortPropertiesAlphabetically,
      )
      .configure(MapperFeature.defaultViewInclusion, defaultViewInclusion)
      .addSerializers(serializers)
      .addDeserializers(deserializers)
      .schemaResolver(schemaResolver)
      .streamReadConstraints(streamReadConstraints)
      .streamWriteConstraints(streamWriteConstraints);

  /// Returns a writer that writes only the properties of [view] (see
  /// `@JsonView`), with this mapper's settings.
  ///
  /// ```dart
  /// // The public form of a user, for an unauthenticated caller.
  /// mapper.writerWithView(Public).writeValueAsString(user);
  /// ```
  ObjectWriter writerWithView(Type view) =>
      ObjectWriter._(ObjectMapper._derived(this, view: view));

  /// Returns a reader that reads only the properties of [view] (see
  /// `@JsonView`); the other properties in the JSON are skipped, so a
  /// client cannot set them.
  ObjectReader readerWithView(Type view) =>
      ObjectReader._(ObjectMapper._derived(this, view: view));

  /// Returns a writer with this mapper's settings, to derive one that
  /// writes otherwise, such as [ObjectWriter.withRootName].
  // Jackson's name.
  // ignore: use_to_and_as_if_applicable
  ObjectWriter writer() => ObjectWriter._(this);

  /// Returns a reader with this mapper's settings, to derive one that
  /// reads otherwise, such as [ObjectReader.withRootName].
  // Jackson's name.
  // ignore: use_to_and_as_if_applicable
  ObjectReader reader() => ObjectReader._(this);

  // -------------------------------------------------------------------
  // Writing
  // -------------------------------------------------------------------

  /// Returns [value] as JSON text, indented when [indentOutput] is on, and
  /// wrapped when [wrapRootValue] is (see `@JsonRootName`).
  ///
  /// [type] is the declared type, as in [valueToTree]; it also names the
  /// wrapper, else the value's class does. Throws a [JsonMappingException]
  /// when a value cannot be written (a class that is not introspected and
  /// has no `toJson` or serializer, or a cycle).
  ///
  /// ```dart
  /// mapper.writeValueAsString(Book(isbn: '1', title: 'Dune')); // {"isbn":"1",...}
  /// ```
  String writeValueAsString(Object? value, [TypeInfo<Object?>? type]) {
    final tree = valueToTree(value, type);
    final rootName = value == null
        ? null
        : _rootNameOf(wrapRootValue, type, value);
    final document = rootName == null ? tree : {rootName: tree};
    return indentOutput
        ? const JsonEncoder.withIndent('  ').convert(document)
        : jsonEncode(document);
  }

  /// Returns [value] as decoded JSON: `null`, bools, numbers, strings, lists
  /// and maps, what `jsonDecode` returns. Use it to hand JSON to an API that
  /// takes maps, or to change it before encoding.
  ///
  /// [type] helps with enums that use `@JsonValue`. Use
  /// `JsonNode.from(mapper.valueToTree(value))` for a [JsonNode]. Throws
  /// like [writeValueAsString].
  Object? valueToTree(Object? value, [TypeInfo<Object?>? type]) =>
      _write(value, _Path.root, Set.identity(), type);

  // -------------------------------------------------------------------
  // Reading
  // -------------------------------------------------------------------

  /// Returns a [T] read from the JSON text [json].
  ///
  /// Pass [type] for generic types, whose type arguments Dart cannot see at
  /// runtime: `readValue(json, const ListType<Book>(ClassType<Book>()))`, or
  /// use [readList] / [readMap]. Throws a [JsonMappingException] for text
  /// that is not JSON or does not fit [T].
  ///
  /// ```dart
  /// final book = mapper.readValue<Book>('{"isbn":"1","title":"Dune"}');
  /// ```
  T readValue<T>(String json, [TypeInfo<T>? type]) =>
      treeToValue<T>(_decode(json), type);

  Object? _decode(String json) {
    streamReadConstraints.check(json);
    try {
      return jsonDecode(json);
    } on FormatException catch (error) {
      throw JsonMappingException(
        'invalid JSON: ${error.message}',
        cause: error,
      );
    }
  }

  /// Returns the JSON text [json] as a tree of [JsonNode]s, to read parts of
  /// a document without a class (Jackson's `readTree`). Throws a
  /// [JsonMappingException] for text that is not JSON.
  ///
  /// ```dart
  /// mapper.readTree('{"a":[1,2]}').at('/a/1').intValue(); // 2
  /// ```
  JsonNode readTree(String json) => JsonNode.from(_decode(json));

  /// Returns a new empty [ObjectNode], to build JSON by hand.
  ObjectNode createObjectNode() => ObjectNode();

  /// Returns a new empty [ArrayNode], to build JSON by hand.
  ArrayNode createArrayNode() => ArrayNode();

  /// Returns a [T] read from decoded JSON [tree] (such as what an HTTP
  /// client or a message library already decoded) or from a [JsonNode].
  /// [type] is as in [readValue]. A wrapped root is unwrapped first, as in
  /// [readValue] (see [unwrapRootValue]).
  T treeToValue<T>(Object? tree, [TypeInfo<T>? type]) {
    final target = type ?? _classType<T>();
    final (json, path) = _unwrapRoot(tree, target);
    return _read(
      json is JsonNode && !_isNodeType<T>() ? json.toJson() : json,
      target,
      path,
    ) as T;
  }

  /// Returns a `List<E>` read from the JSON array [json]; [element]
  /// describes a generic element type.
  ///
  /// ```dart
  /// final books = mapper.readList<Book>('[{"isbn":"1","title":"Dune"}]');
  /// ```
  List<E> readList<E>(String json, [TypeInfo<E>? element]) =>
      readValue(json, ListType<E>(element ?? _classType<E>()));

  /// Returns a `Map<String, V>` read from the JSON object [json]; [value]
  /// describes a generic value type.
  Map<String, V> readMap<V>(String json, [TypeInfo<V>? value]) => readValue(
    json,
    MapType<String, V>(const ClassType<String>(), value ?? _classType<V>()),
  );

  /// Returns [value] converted to [T] by writing it as JSON and reading it
  /// back, like Jackson's `convertValue`.
  ///
  /// Use it to turn a `Map` into an object, an object into another class
  /// with the same properties (an entity into a DTO), or anything into a
  /// [JsonNode]. Root wrapping does not apply.
  T convertValue<T>(Object? value, [TypeInfo<T>? type]) =>
      _read(valueToTree(value), type ?? _classType<T>(), _Path.root) as T;

  // -------------------------------------------------------------------
  // Implementation: the root's wrapper
  // -------------------------------------------------------------------

  // The property a root of [type] or [value]'s class is wrapped in: this
  // reader's or writer's own, else, with the feature [enabled], the
  // class's @JsonRootName or its name. A list, a map or a plain value has
  // no name of its own.
  String? _rootNameOf(bool enabled, TypeInfo<Object?>? type, Object? value) {
    if (_rootName case final name?) {
      return name;
    }
    if (!enabled) {
      return null;
    }
    final introspection =
        type?.accept(_IntrospectionOf(introspector)) ??
        (value == null ? null : introspector.findIntrospection(value));
    if (introspection == null) {
      return null;
    }
    return introspection.annotations
            .whereType<JsonRootName>()
            .firstOrNull
            ?.value ??
        introspection.className;
  }

  // [tree] without the wrapper of a root of [type], and the path of what
  // it holds.
  (Object?, _Path) _unwrapRoot(Object? tree, TypeInfo<Object?> type) {
    final name = tree == null ? null : _rootNameOf(unwrapRootValue, type, null);
    if (name == null) {
      return (tree, _Path.root);
    }
    final json = tree is JsonNode ? tree.toJson() : tree;
    final source = _rootName != null
        ? 'ObjectReader.withRootName'
        : 'DeserializationFeature.unwrapRootValue';
    final wrapper =
        "an object whose single property '$name' wraps the $type ($source)";
    if (json is! Map<Object?, Object?>) {
      throw _expected(wrapper, json, _Path.root);
    }
    if (json.length != 1 || !json.containsKey(name)) {
      final properties = json.keys.map((key) => "'$key'").join(', ');
      throw JsonMappingException(
        'expected $wrapper, got an object with '
        '${json.isEmpty ? 'no properties' : 'the properties $properties'}',
      );
    }
    return (json[name], _Path.root.key(name));
  }

  // -------------------------------------------------------------------
  // Implementation: writing
  // -------------------------------------------------------------------

  static ClassType<T> _classType<T>() => ClassType<T>(nullable: null is T);

  // [S] is [B] or `B?`.
  static bool _is<S, B>() => S == B || (<S>[] is List<B?> && <B?>[] is List<S>);

  static bool _isNodeType<T>() => <T>[] is List<JsonNode?>;

  _ClassInfo _info(Introspection<Object> introspection) =>
      _classes[introspection] ??= _ClassInfo(introspection, this);

  _Polymorphism _polymorphism(Introspection<Object> base) =>
      _polymorphisms[base] ??= _Polymorphism(this, base);

  // Whether the view class [active] extends [view] (both introspected).
  bool _extendsView(Type active, Type view) {
    final a = introspector.forType(active);
    final b = introspector.forType(view);
    return a != null && b != null && a.isSubtypeOf(b);
  }

  Object? _write(
    Object? value,
    _Path path,
    Set<Object> seen, [
    TypeInfo<Object?>? type,
    JsonFormat? format,
  ]) {
    if (value == null) {
      return null;
    }
    for (final serializer in serializers) {
      if (serializer.handles(value)) {
        final result = serializer.write(value, this);
        return result is Map || result is Iterable
            ? _write(result, path, seen)
            : result;
      }
    }
    final asString = format?.shape == JsonFormatShape.string;
    switch (value) {
      case String():
        return value;
      // Before `int`: on the web, infinities are ints too.
      case double() when !value.isFinite:
        // Jackson's WRITE_NAN_AS_STRINGS: "NaN", "Infinity", "-Infinity".
        return value.toString();
      case bool() || int():
        return asString ? '$value' : value;
      case double():
        return asString ? value.toString() : value;
      case DateTime():
        return _writeDateTime(value, format);
      case Duration():
        return _writeDuration(value, format);
      case Uri() || BigInt():
        return value.toString();
      case Enum():
        if (format?.shape == JsonFormatShape.number) {
          return value.index;
        }
        // Without an EnumType here (a top-level value, an `Object?`
        // property, a map value): the one registered for the enum.
        return switch (type) {
          final EnumType<Enum> enumType => enumType.toJsonValue(value),
          _ =>
            introspector.enumTypeFor(value.runtimeType)?.toJsonValue(value) ??
                value.name,
        };
      case JsonNode():
        return value.toJson();
    }
    if (!seen.add(value)) {
      throw JsonMappingException(
        'cycle: ${value.runtimeType} refers back to itself',
        path: '$path',
      );
    }
    // An array or an object one level below [path].
    if (path.depth >= streamWriteConstraints.maxNestingDepth) {
      seen.remove(value);
      throw JsonMappingException(
        'arrays and objects nested deeper than '
        '${streamWriteConstraints.maxNestingDepth}',
        path: '$path',
      );
    }
    try {
      if (value case final Map<Object?, Object?> map) {
        final (keyType, valueType) = type is MapType
            ? (type.key, type.value)
            : (null, null);
        return {
          for (final MapEntry(:key, value: item) in map.entries)
            _writeKey(key, path, keyType): _write(
              item,
              path.key(_writeKey(key, path, keyType)),
              seen,
              valueType,
              format,
            ),
        };
      }
      if (value case final Iterable<Object?> items) {
        final elementType = switch (type) {
          ListType(:final element) || SetType(:final element) => element,
          _ => null,
        };
        var index = 0;
        return [
          for (final item in items)
            _write(item, path.index(index++), seen, elementType, format),
        ];
      }
      final introspection = introspector.findIntrospection(value);
      if (introspection != null) {
        if (introspection.hasToJson) {
          return _write(introspection.toJson(value), path, seen);
        }
        return _info(introspection).write(value, path, seen);
      }
      return _write(_dynamicToJson(value, path), path, seen);
    } finally {
      seen.remove(value);
    }
  }

  // Objects that are not introspected may still have a `toJson()` (the
  // convention `jsonEncode` relies on too).
  Object? _dynamicToJson(Object value, _Path path) {
    try {
      return (value as dynamic).toJson();
    } on NoSuchMethodError {
      throw JsonMappingException(
        '${value.runtimeType} cannot be written as JSON: mark it '
        '@Introspected(), give it a toJson() method, or register a '
        'JsonSerializer',
        path: '$path',
      );
    }
  }

  String _writeKey(Object? key, _Path path, [TypeInfo<Object?>? keyType]) =>
      switch (key) {
        final String key => key,
        final Enum key => switch (keyType) {
          final EnumType<Enum> enumType => '${enumType.toJsonValue(key)}',
          _ => switch (introspector.enumTypeFor(key.runtimeType)) {
            final enumType? => '${enumType.toJsonValue(key)}',
            null => key.name,
          },
        },
        final DateTime key => _writeDate(key),
        null => throw JsonMappingException(
          'null map keys cannot be written as JSON',
          path: '$path',
        ),
        final Object key => _jsonValueKey(key, path) ?? key.toString(),
      };

  // A key whose class has a `@JsonValue` is written as that value, like
  // Jackson's key serializer for such types.
  String? _jsonValueKey(Object key, _Path path) {
    final introspection = introspector.findIntrospection(key);
    if (introspection == null) {
      return null;
    }
    final info = _info(introspection);
    final Object? value;
    if (info.valueProperty case final property?) {
      value = property.getValue(key);
    } else if (info.valueMethod case final method?) {
      value = method.invoke(key, const []);
    } else {
      return null;
    }
    return _writeKey(value, path);
  }

  Duration? _formatOffset(JsonFormat? format) =>
      format == null || format.timezone.isEmpty
      ? null
      : parseTimeZone(format.timezone, 'JsonFormat.timezone');

  static DatePattern _pattern(String pattern) =>
      _patterns[pattern] ??= DatePattern(pattern);

  Object _writeDateTime(DateTime value, JsonFormat? format) {
    final shape = format?.shape ?? JsonFormatShape.any;
    final pattern = format?.pattern ?? '';
    if (shape == JsonFormatShape.number ||
        (shape == JsonFormatShape.any &&
            pattern.isEmpty &&
            writeDatesAsTimestamps)) {
      return _timestamp(value.microsecondsSinceEpoch);
    }
    final offset = _formatOffset(format);
    if (pattern.isNotEmpty) {
      return _pattern(pattern).format(
        value,
        offset ??
            _offset ??
            (value.isUtc ? Duration.zero : value.timeZoneOffset),
      );
    }
    return _writeDate(value, offset);
  }

  // Jackson 3: seconds with the fraction (`1767268800.5`), or epoch
  // milliseconds without WRITE_DATE_TIMESTAMPS_AS_NANOSECONDS.
  num _timestamp(int micros) => writeDateTimestampsAsNanoseconds
      ? micros / Duration.microsecondsPerSecond
      : (micros / Duration.microsecondsPerMillisecond).floor();

  Object _writeDuration(Duration value, JsonFormat? format) {
    final shape = format?.shape ?? JsonFormatShape.any;
    if (shape == JsonFormatShape.number ||
        (shape == JsonFormatShape.any && writeDurationsAsTimestamps)) {
      return writeDateTimestampsAsNanoseconds
          ? value.inMicroseconds / Duration.microsecondsPerSecond
          : value.inMilliseconds;
    }
    return _isoDuration(value);
  }

  // ISO-8601 with the offset, like Jackson's OffsetDateTime: in [override]
  // or [timeZone] when set, otherwise in the value's own zone (`Z` for UTC).
  String _writeDate(DateTime value, [Duration? override]) {
    final zone = override ?? _offset;
    final offset = zone ?? (value.isUtc ? null : value.timeZoneOffset);
    if (offset == null || (zone != null && offset == Duration.zero)) {
      return value.toUtc().toIso8601String();
    }
    final text = (zone == null ? value : value.toUtc().add(offset))
        .toIso8601String();
    final local = text.endsWith('Z')
        ? text.substring(0, text.length - 1)
        : text;
    final minutes = offset.inMinutes.abs();
    return '$local${offset.isNegative ? '-' : '+'}'
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
        '${(minutes % 60).toString().padLeft(2, '0')}';
  }

  // Java's Duration.toString: every part carries the sign
  // (`PT-1M-30S`), a fraction is a decimal of the seconds.
  static String _isoDuration(Duration duration) {
    const microsPerSecond = Duration.microsecondsPerSecond;
    final total = duration.inMicroseconds;
    if (total == 0) {
      return 'PT0S';
    }
    // Java's seconds (floored) and nanos (0 to 999999999).
    final micros = total % microsPerSecond;
    final seconds = (total - micros) ~/ microsPerSecond;
    final nanos = micros * 1000;
    final effective = seconds < 0 && nanos > 0 ? seconds + 1 : seconds;
    final hours = effective ~/ 3600;
    final minutes = effective.remainder(3600) ~/ 60;
    final secs = effective.remainder(60);
    final text = StringBuffer('PT');
    if (hours != 0) {
      text.write('${hours}H');
    }
    if (minutes != 0) {
      text.write('${minutes}M');
    }
    if (secs == 0 && nanos == 0 && text.length > 2) {
      return text.toString();
    }
    text.write(seconds < 0 && nanos > 0 && secs == 0 ? '-0' : '$secs');
    if (nanos > 0) {
      final fraction =
          '${seconds < 0 ? 2000000000 - nanos : nanos + 1000000000}'
              .substring(1)
              .replaceFirst(RegExp(r'0+$'), '');
      text.write('.$fraction');
    }
    text.write('S');
    return text.toString();
  }

  // -------------------------------------------------------------------
  // Implementation: reading
  // -------------------------------------------------------------------

  Object? _read(
    Object? json,
    TypeInfo<Object?> type,
    _Path path, [
    JsonFormat? format,
  ]) {
    if (json == null) {
      if (type.nullable) {
        return null;
      }
      if (_primitiveDefault(type) case final value?) {
        return value;
      }
      throw JsonMappingException(
        'null is not allowed here (expected $type)',
        path: '$path',
      );
    }
    return type.accept(_Reader(this, json, path, format));
  }

  // Without failOnNullForPrimitives: Java's default of a primitive for a
  // non-nullable int, double, num or bool (`0`, `0.0`, `false`).
  Object? _primitiveDefault(TypeInfo<Object?> type) {
    if (failOnNullForPrimitives || type.nullable || type is! ClassType) {
      return null;
    }
    // Compares the exact runtime Type, like the checks around it.
    // ignore: switch_on_type
    return switch (type.type) {
      const (int) || const (num) => 0,
      const (double) => 0.0,
      const (bool) => false,
      _ => null,
    };
  }

  // Jackson's coercion of "" for scalars (CoercionAction.AsNull): numbers,
  // booleans, dates and durations.
  static bool _emptyIsNull<T>() =>
      _is<T, int>() ||
      _is<T, double>() ||
      _is<T, num>() ||
      _is<T, bool>() ||
      _is<T, BigInt>() ||
      _is<T, DateTime>() ||
      _is<T, Duration>();

  Object _readClass<T>(
    Object json,
    _Path path, {
    JsonFormat? format,
    List<TypeInfo<Object?>>? arguments,
  }) {
    for (final deserializer in deserializers) {
      if (deserializer.handles<T>()) {
        try {
          return deserializer.deserialize(json, this);
        } on JsonMappingException {
          rethrow;
        } on Object catch (error) {
          throw JsonMappingException(
            'cannot read $T: $error',
            path: '$path',
            cause: error,
          );
        }
      }
    }
    if (_is<T, String>()) {
      return switch (json) {
        final String text => text,
        num() || bool() => json.toString(),
        _ => throw _expected('a string', json, path),
      };
    }
    if (_is<T, int>()) {
      return _readInt(json, path);
    }
    if (_is<T, double>()) {
      return switch (json) {
        final num value => value.toDouble(),
        final String text when double.tryParse(text) != null => double.parse(
          text,
        ),
        _ => throw _expected('a number', json, path),
      };
    }
    if (_is<T, num>()) {
      return switch (json) {
        final num value => value,
        final String text when num.tryParse(text) != null => num.parse(text),
        _ => throw _expected('a number', json, path),
      };
    }
    if (_is<T, bool>()) {
      return switch (json) {
        final bool value => value,
        'true' => true,
        'false' => false,
        _ => throw _expected('true or false', json, path),
      };
    }
    if (_is<T, DateTime>()) {
      return _readDateTime(json, path, format);
    }
    if (_is<T, Duration>()) {
      return _readDuration(json, path);
    }
    if (_is<T, Uri>()) {
      return switch (json) {
        final String text when Uri.tryParse(text) != null => Uri.parse(text),
        _ => throw _expected('a URI', json, path),
      };
    }
    if (_is<T, BigInt>()) {
      return switch (json) {
        final int value => BigInt.from(value),
        final double value
            when value.isFinite && value == value.truncateToDouble() =>
          BigInt.from(value),
        // Parsed once, and no longer than the read constraints' number
        // length (with a sign).
        final String text
            when text.length <= streamReadConstraints.maxNumberLength + 1 =>
          BigInt.tryParse(text) ?? (throw _expected('an integer', json, path)),
        _ => throw _expected('an integer', json, path),
      };
    }
    if (_isNodeType<T>()) {
      final node = JsonNode.from(json);
      return node is T ? node : throw _expected('a $T', json, path);
    }
    if (_is<T, Object>()) {
      return json;
    }
    if (arguments != null) {
      final generic = introspector.forGenericType<T>(arguments);
      if (generic != null) {
        _checkSchema(generic, json, path);
        return _info(generic).read(json, path);
      }
    }
    final introspection = introspector.forTypeArgument<T>();
    if (introspection != null) {
      _checkSchema(introspection, json, path);
      return _info(introspection).read(json, path);
    }
    // A type test on the type argument T, not a constant.
    // ignore: literal_only_boolean_expressions
    if (<T>[] is List<Enum?>) {
      // An enum without its EnumType at hand: the registered one.
      final enumType =
          introspector.enumTypeOf<T>() ??
          (throw JsonMappingException(
            'cannot read the enum $T: no @Introspected class uses it, so its '
            'values are not known; pass its type, e.g. readValue(json, '
            'EnumType<$T>($T.values)), or register it with '
            'introspector.registerEnum(EnumType<$T>($T.values))',
            path: '$path',
          ));
      return _read(json, enumType, path, format)!;
    }
    // A type test on the type argument T, not a constant.
    // ignore: literal_only_boolean_expressions
    if (<T>[] is List<Iterable<Object?>?> ||
        <T>[] is List<Map<Object?, Object?>?>) {
      // Map<String, dynamic>, List<dynamic> (Jackson's raw Map / List):
      // the decoded JSON as it is.
      if (json is T) {
        return json;
      }
      throw JsonMappingException(
        'cannot read $T without its element types: pass a type, e.g. '
        'readValue(json, const ListType<Book>(ClassType<Book>())), or use '
        'readList / readMap',
        path: '$path',
      );
    }
    // A generic class with bounded type parameters (`Page<T extends
    // Num>`) is introspected raw only: Dart cannot build `Page<X>` from a
    // type parameter X without that bound.
    final bounded = introspector.introspections
        .where(
          (i) =>
              !i.isGeneric &&
              i.isRawTypeOf<T>() &&
              !i.describes<T>() &&
              '${i.type}'.contains('<'),
        )
        .firstOrNull;
    if (bounded != null) {
      throw JsonMappingException(
        'cannot read $T: ${bounded.className} has bounded type parameters, '
        'so its introspection cannot be specialized with type arguments '
        '(only ${bounded.type} is described); register a '
        'JsonDeserializer for $T, or drop the bounds',
        path: '$path',
      );
    }
    if (introspector.introspections.any(
      (i) => i.isGeneric && i.isRawTypeOf<T>(),
    )) {
      throw JsonMappingException(
        'cannot read the generic $T without its type arguments: pass a '
        'GenericType, e.g. readValue(json, GenericType<Page<Book>>(const '
        '[ClassType<Book>()]))',
        path: '$path',
      );
    }
    throw JsonMappingException(
      'cannot read $T: mark it @Introspected() (and register its module) or '
      'register a JsonDeserializer',
      path: '$path',
    );
  }

  // `@JsonSchemaSource`: the decoded JSON of the value against its schema.
  void _checkSchema(
    Introspection<Object> introspection,
    Object json,
    _Path path,
  ) {
    final resolver = schemaResolver;
    if (resolver == null) {
      return;
    }
    final source = introspection.annotations
        .whereType<JsonSchemaSource>()
        .firstOrNull;
    if (source == null) {
      return;
    }
    final schema = _schemas.putIfAbsent(
      source.location,
      () => resolver(source.location),
    );
    if (schema == null) {
      return;
    }
    final result = schema.validate(json);
    if (!result.isValid) {
      throw JsonSchemaValidationException(
        result.violations,
        location: source.location,
        path: '$path',
      );
    }
  }

  // Jackson: a number with a fraction is truncated (ACCEPT_FLOAT_AS_INT),
  // one out of range fails (no saturation: `1e20` is not
  // 9223372036854775807).
  int _readInt(Object json, _Path path) {
    if (json is String) {
      return int.tryParse(json.trim()) ??
          (throw _expected('an integer', json, path));
    }
    if (json is! num || !json.isFinite) {
      throw _expected('an integer', json, path);
    }
    final isFloat = _web ? json != json.truncateToDouble() : json is double;
    if (isFloat && !acceptFloatAsInt) {
      throw JsonMappingException(
        'cannot coerce floating-point value ($json) to int '
        '(acceptFloatAsInt is off)',
        path: '$path',
      );
    }
    if (json is int && !_web) {
      return json;
    }
    if (json.abs() >= _intLimit) {
      throw JsonMappingException(
        'numeric value ($json) out of range of int',
        path: '$path',
      );
    }
    return json.truncate();
  }

  static final _numeric = RegExp(r'^-?\d+(\.\d+)?$');

  // A stringified enum index: digits without a leading zero (Jackson).
  static final _enumIndex = RegExp(r'^(0|[1-9]\d{0,8})$');

  // A timestamp: an integer is seconds (or milliseconds without
  // readDateTimestampsAsNanoseconds), a decimal is seconds with the
  // fraction; in microseconds.
  int _timestampMicros(Object number) {
    if (number is String) {
      final negative = number.startsWith('-');
      final [whole, ...fraction] = number.replaceFirst('-', '').split('.');
      if (fraction.isEmpty) {
        return _timestampMicros(int.parse(number));
      }
      final micros =
          int.parse(whole) * Duration.microsecondsPerSecond +
          int.parse(fraction.single.padRight(6, '0').substring(0, 6));
      return negative ? -micros : micros;
    }
    final value = number as num;
    final integral = _web ? value == value.truncateToDouble() : value is int;
    if (integral) {
      return readDateTimestampsAsNanoseconds
          ? value.toInt() * Duration.microsecondsPerSecond
          : value.toInt() * Duration.microsecondsPerMillisecond;
    }
    return (value * Duration.microsecondsPerSecond).round();
  }

  DateTime _readDateTime(Object json, _Path path, JsonFormat? format) {
    if (json is num && json.isFinite) {
      return DateTime.fromMicrosecondsSinceEpoch(
        _timestampMicros(json),
        isUtc: true,
      );
    }
    if (json is! String) {
      throw _expected('an ISO-8601 date-time', json, path);
    }
    final text = json.trim();
    final offset = _formatOffset(format) ?? _offset ?? Duration.zero;
    final pattern = format?.pattern ?? '';
    if (pattern.isNotEmpty) {
      try {
        return _pattern(pattern).parse(text, offset);
      } on FormatException {
        throw _expected('a date-time like "$pattern"', json, path);
      }
    }
    if (_numeric.hasMatch(text)) {
      return DateTime.fromMicrosecondsSinceEpoch(
        _timestampMicros(text),
        isUtc: true,
      );
    }
    return parseIsoDateTime(text, offset) ??
        (throw _expected('an ISO-8601 date-time', json, path));
  }

  Duration _readDuration(Object json, _Path path) {
    if (json is num && json.isFinite) {
      return Duration(microseconds: _timestampMicros(json));
    }
    if (json is String) {
      final text = json.trim();
      if (_numeric.hasMatch(text)) {
        return Duration(microseconds: _timestampMicros(text));
      }
      try {
        return _conversion.convert<Duration>(text);
      } on Object {
        // reported below
      }
    }
    throw _expected('a duration such as "PT1M30S"', json, path);
  }

  Object _readEnum<E extends Enum>(EnumType<E> type, Object json, _Path path) {
    // An int @JsonValue (Jackson's EnumResolver.isFromIntValue): numbers
    // and numeric strings are matched against the values only, never read
    // as an index.
    final fromIntValue =
        type.values.isNotEmpty &&
        type.values.every((value) => type.toJsonValue(value) is int);
    for (final value in type.values) {
      final jsonValue = type.toJsonValue(value);
      if (jsonValue == json ||
          (fromIntValue && json is String && '$jsonValue' == json.trim())) {
        return value;
      }
    }
    // The name is accepted too (also when @JsonValue gives another form),
    // and an index, also as a string (Jackson, unless
    // FAIL_ON_NUMBERS_FOR_ENUMS).
    for (final value in type.values) {
      if (value.name == json) {
        return value;
      }
    }
    if (!fromIntValue) {
      final index = switch (json) {
        final int index => index,
        final String text when _enumIndex.hasMatch(text.trim()) => int.parse(
          text.trim(),
        ),
        _ => null,
      };
      if (index != null && index >= 0 && index < type.values.length) {
        return type.values[index];
      }
    }
    final values = [
      for (final v in type.values) jsonEncode(type.toJsonValue(v)),
    ].join(', ');
    throw _expected('one of $values', json, path);
  }

  Object? _readKey(String key, TypeInfo<Object?> keyType, _Path path) {
    final type =
        switch (keyType) {
          ClassType() => keyType.capture(
            <K>() => <K>[] is List<Enum?> ? introspector.enumTypeOf<K>() : null,
          ),
          _ => null,
        } ??
        keyType;
    if (type case final EnumType<Enum> enumType) {
      for (final value in enumType.values) {
        if ('${enumType.toJsonValue(value)}' == key) {
          return value;
        }
      }
    }
    final json = switch (type) {
      ClassType<int>() || ClassType<int?>() => int.tryParse(key) ?? key,
      ClassType<double>() || ClassType<num>() => num.tryParse(key) ?? key,
      _ => key,
    };
    return _read(json, type, path);
  }

  JsonMappingException _expected(String what, Object? json, _Path path) =>
      JsonMappingException(
        'expected $what, got ${_describe(json)}',
        path: '$path',
      );

  static String _describe(Object? json) => switch (json) {
    null => 'null',
    final String text => jsonEncode(
      text.length > 40 ? '${text.substring(0, 40)}...' : text,
    ),
    List() => 'a list',
    Map() => 'an object',
    _ => '$json',
  };
}

/// A writer with its mapper's settings and, when it has them, a
/// `@JsonView` (only the properties of that view are written) or a root
/// name of its own ([withRootName]).
///
/// Get one from `ObjectMapper.writerWithView` or `ObjectMapper.writer` and
/// keep it when it is used often, such as the public form of a model in a
/// controller (Jackson's `ObjectWriter`).
///
/// ```dart
/// // Hide internal fields from public callers.
/// final public = mapper.writerWithView(Public);
/// final json = public.writeValueAsString(user);
/// ```
final class ObjectWriter {
  ObjectWriter._(this._mapper);

  final ObjectMapper _mapper;

  /// Returns a writer that wraps every root value in an object with the
  /// single property [name] (`{"data": ...}`), whatever its type and
  /// whether `SerializationFeature.wrapRootValue` is on (Jackson's
  /// `withRootName`). A `null` is written as it is.
  ///
  /// ```dart
  /// // {"data": [{"city": "Lyon", ...}]}
  /// final json = mapper
  ///     .writer()
  ///     .withRootName('data')
  ///     .writeValueAsString(forecasts);
  /// ```
  ObjectWriter withRootName(String name) => ObjectWriter._(
    ObjectMapper._derived(_mapper, rootName: _checkedRootName(name)),
  );

  /// Returns [value] as JSON text, with only the view's properties and
  /// the root wrapped as this writer wraps it; [type] is as in
  /// `ObjectMapper.writeValueAsString`.
  String writeValueAsString(Object? value, [TypeInfo<Object?>? type]) =>
      _mapper.writeValueAsString(value, type);

  /// Returns [value] as decoded JSON (maps, lists and scalars), with only
  /// the view's properties; the root is not wrapped.
  Object? valueToTree(Object? value, [TypeInfo<Object?>? type]) =>
      _mapper.valueToTree(value, type);
}

/// A reader with its mapper's settings and, when it has them, a
/// `@JsonView` (only the properties of that view are read, the others
/// skipped) or a root name of its own ([withRootName]).
///
/// Get one from `ObjectMapper.readerWithView` or `ObjectMapper.reader`.
/// Use a view to accept input in which a client may set only some
/// properties, such as a profile update that must not change the role
/// (Jackson's `ObjectReader`).
///
/// ```dart
/// // Properties outside the Editable view are ignored.
/// final user = mapper.readerWithView(Editable).readValue<User>(body);
/// ```
final class ObjectReader {
  ObjectReader._(this._mapper);

  final ObjectMapper _mapper;

  /// Returns a reader that takes every root value out of the object whose
  /// single property [name] wraps it (`{"data": ...}`), whatever its type
  /// and whether `DeserializationFeature.unwrapRootValue` is on (Jackson's
  /// `withRootName`); JSON of another shape is an error, a `null` reads as
  /// `null`.
  ///
  /// ```dart
  /// // {"data": [{"city": "Lyon", ...}]}
  /// final forecasts = mapper
  ///     .reader()
  ///     .withRootName('data')
  ///     .readList<Forecast>(body);
  /// ```
  ObjectReader withRootName(String name) => ObjectReader._(
    ObjectMapper._derived(_mapper, rootName: _checkedRootName(name)),
  );

  /// Returns a [T] read from the JSON text [json], with only the view's
  /// properties.
  T readValue<T>(String json, [TypeInfo<T>? type]) =>
      _mapper.readValue<T>(json, type);

  /// Returns a [T] read from decoded JSON or a [JsonNode], with only the
  /// view's properties.
  T treeToValue<T>(Object? tree, [TypeInfo<T>? type]) =>
      _mapper.treeToValue<T>(tree, type);

  /// Returns a `List<E>` read from the JSON array [json], with only the
  /// view's properties.
  List<E> readList<E>(String json, [TypeInfo<E>? element]) =>
      _mapper.readList<E>(json, element);
}

String _checkedRootName(String name) => name.isEmpty
    ? throw ArgumentError.value(
        name,
        'name',
        'is empty: name the property that wraps the root value',
      )
    : name;

/// Builds a value of the visited type from decoded [json].
final class _Reader implements TypeInfoVisitor<Object?> {
  _Reader(this.mapper, this.json, this.path, this.format);

  final ObjectMapper mapper;
  final Object json;
  final _Path path;
  final JsonFormat? format;

  @override
  Object? visitDynamic(DynamicType type) => json;

  @override
  Object? visitClass<T>(ClassType<T> type) {
    if (json == '' && type.nullable && ObjectMapper._emptyIsNull<T>()) {
      return null;
    }
    return mapper._readClass<T>(json, path, format: format);
  }

  @override
  Object? visitEnum<E extends Enum>(EnumType<E> type) =>
      mapper._readEnum<E>(type, json, path);

  // Generic classes: a JsonDeserializer, their own fromJson, or the generic
  // introspection specialized with the type arguments.
  @override
  Object? visitGeneric<T>(GenericType<T> type) => mapper._readClass<T>(
    json,
    path,
    format: format,
    arguments: type.arguments,
  );

  @override
  Object? visitList<E>(ListType<E> type) => type.create(_items(type.element));

  @override
  Object? visitSet<E>(SetType<E> type) => type.create(_items(type.element));

  List<Object?> _items(TypeInfo<Object?> element) {
    final list = json;
    if (list is! List<Object?>) {
      throw mapper._expected('a list', json, path);
    }
    return [
      for (var i = 0; i < list.length; i++)
        mapper._read(list[i], element, path.index(i), format),
    ];
  }

  @override
  Object? visitMap<K, V>(MapType<K, V> type) {
    final map = json;
    if (map is! Map<Object?, Object?>) {
      throw mapper._expected('an object', json, path);
    }
    return type.create([
      for (final MapEntry(:key, :value) in map.entries)
        MapEntry(
          mapper._readKey('$key', type.key, path.key('$key')),
          mapper._read(value, type.value, path.key('$key'), format),
        ),
    ]);
  }
}

/// The introspection of a class type (or generic type), if any.
final class _IntrospectionOf
    implements TypeInfoVisitor<Introspection<Object>?> {
  _IntrospectionOf(this.introspector);

  final Introspector introspector;

  @override
  Introspection<Object>? visitClass<T>(ClassType<T> type) =>
      introspector.forTypeArgument<T>();

  @override
  Introspection<Object>? visitGeneric<T>(GenericType<T> type) =>
      introspector.forGenericType<T>(type.arguments);

  @override
  Introspection<Object>? visitDynamic(DynamicType type) => null;

  @override
  Introspection<Object>? visitEnum<E extends Enum>(EnumType<E> type) => null;

  @override
  Introspection<Object>? visitList<E>(ListType<E> type) => null;

  @override
  Introspection<Object>? visitMap<K, V>(MapType<K, V> type) => null;

  @override
  Introspection<Object>? visitSet<E>(SetType<E> type) => null;
}

bool _deepEquals(Object? a, Object? b) {
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
  if (a is Set<Object?> && b is Set<Object?>) {
    return a.length == b.length && a.containsAll(b);
  }
  if (a is Map<Object?, Object?> && b is Map<Object?, Object?>) {
    return a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && _deepEquals(a[k], b[k]));
  }
  return a == b;
}

/// JSON names, ignored and included properties, formats, views, unwrapped
/// and "any" properties of one class (cached per mapper).
final class _ClassInfo {
  _ClassInfo(this.introspection, this.mapper) {
    final classAnnotations = introspection.annotations;
    final ignoreProperties = classAnnotations
        .whereType<JsonIgnoreProperties>()
        .firstOrNull;
    ignoreUnknown = ignoreProperties?.ignoreUnknown ?? false;
    ignoredNames.addAll(ignoreProperties?.value ?? const []);
    classInclusion = classAnnotations
        .whereType<JsonInclude>()
        .firstOrNull
        ?.value;
    classFormat = classAnnotations.whereType<JsonFormat>().firstOrNull;
    final classViews = classAnnotations.whereType<JsonView>().firstOrNull;
    final naming =
        classAnnotations.whereType<JsonNaming>().firstOrNull?.value ??
        mapper.namingStrategy;
    final parameters = {
      for (final parameter
          in introspection.constructor?.parameters ??
              const <IntrospectedParameter>[])
        parameter.name: parameter,
    };
    final names = {
      for (final property in introspection.properties) property.name,
      ...parameters.keys,
    };
    for (final name in names) {
      // A constructor parameter's annotations first (`@JsonProperty` on a
      // parameter wins), then those of the field it initializes.
      final annotations = [
        ...?parameters[name]?.annotations,
        ...?introspection.getProperty(name)?.annotations,
      ];
      A? find<A>() => annotations.whereType<A>().firstOrNull;
      final property = find<JsonProperty>();
      final jsonName = property != null && property.name.isNotEmpty
          ? property.name
          : naming.translate(name);
      jsonNames[name] = jsonName;
      switch (property?.access) {
        case JsonPropertyAccess.readOnly:
          readOnlyNames.add(name);
        case JsonPropertyAccess.writeOnly:
          writeOnlyNames.add(name);
        case JsonPropertyAccess.auto || JsonPropertyAccess.readWrite || null:
          break;
      }
      if (find<JsonValue>() != null) {
        valueProperty ??= introspection.getProperty(name);
      }
      if (find<JsonIgnore>() != null || ignoredNames.contains(jsonName)) {
        ignoredNames.add(jsonName);
      }
      aliases[name] = find<JsonAlias>()?.value ?? const [];
      if (find<JsonFormat>() case final format?) {
        formats[name] = format;
      }
      if (find<JsonView>() ?? classViews case final view?) {
        views[name] = view.value;
      }
      if (find<JsonInclude>() case final include?) {
        inclusions[name] = include.value;
      }
      if (find<JsonUnwrapped>() case final unwrap? when unwrap.enabled) {
        unwrapped[name] = unwrap;
      }
      if (find<JsonAnyGetter>() != null) {
        anyGetter ??= introspection.getProperty(name);
        anyNames.add(name);
      }
      if (find<JsonAnySetter>() != null) {
        anySetterName ??= name;
        anyNames.add(name);
      }
    }
    for (final method in introspection.methods) {
      if (method.annotations.whereType<JsonValue>().isNotEmpty &&
          method.parameterTypes.isEmpty) {
        valueMethod ??= method;
      }
      if (method.annotations.whereType<JsonAnyGetter>().isNotEmpty) {
        anyGetterMethod ??= method;
      }
      if (method.annotations.whereType<JsonAnySetter>().isNotEmpty) {
        anySetterMethod ??= method;
      }
    }
    writeOrder = _writeOrder(
      classAnnotations.whereType<JsonPropertyOrder>().firstOrNull,
    );
  }

  final Introspection<Object> introspection;
  final ObjectMapper mapper;
  late final bool ignoreUnknown;
  late final JsonInclusion? classInclusion;
  late final JsonFormat? classFormat;

  /// Dart property / constructor parameter name → JSON name.
  final jsonNames = <String, String>{};

  /// Dart name → `@JsonAlias` names.
  final aliases = <String, List<String>>{};

  /// Dart name → `@JsonFormat`.
  final formats = <String, JsonFormat>{};

  /// Dart name → `@JsonView` classes (its own or the class's).
  final views = <String, List<Type>>{};

  /// Dart name → `@JsonInclude` of the property.
  final inclusions = <String, JsonInclusion>{};

  /// Dart name → `@JsonUnwrapped`.
  final unwrapped = <String, JsonUnwrapped>{};

  /// JSON names left out in both directions.
  final ignoredNames = <String>{};

  /// Dart names of `@JsonProperty(access: readOnly)` properties: written,
  /// not read.
  final readOnlyNames = <String>{};

  /// Dart names of `@JsonProperty(access: writeOnly)` properties: read,
  /// not written.
  final writeOnlyNames = <String>{};

  /// The `@JsonValue` property or method: the class is written as its
  /// value.
  IntrospectedProperty<Object>? valueProperty;
  IntrospectedMethod<Object>? valueMethod;

  /// Dart names of `@JsonAnyGetter` / `@JsonAnySetter` properties.
  final anyNames = <String>{};
  IntrospectedProperty<Object>? anyGetter;
  IntrospectedMethod<Object>? anyGetterMethod;
  String? anySetterName;
  IntrospectedMethod<Object>? anySetterMethod;

  bool get hasAnySetter => anySetterName != null || anySetterMethod != null;

  /// The properties in the order they are written.
  late final List<IntrospectedProperty<Object>> writeOrder;

  /// The polymorphic base this class belongs to (`@JsonTypeInfo` on it or
  /// on an introspected supertype), if any.
  late final _Polymorphism? polymorphism = _findPolymorphism();

  _Polymorphism? _findPolymorphism() {
    bool hasTypeInfo(Introspection<Object> i) =>
        i.annotations.whereType<JsonTypeInfo>().isNotEmpty;
    if (hasTypeInfo(introspection)) {
      return mapper._polymorphism(introspection);
    }
    Introspection<Object>? best;
    for (final other in mapper.introspector.introspections) {
      if (other != introspection &&
          hasTypeInfo(other) &&
          introspection.isSubtypeOf(other) &&
          (best == null || other.isSubtypeOf(best))) {
        best = other;
      }
    }
    return best == null ? null : mapper._polymorphism(best);
  }

  /// Every JSON name the class reads (aliases and unwrapped names too).
  late final Set<String> known = _known();

  Set<String> _known() {
    final names = <String>{};
    for (final MapEntry(key: name, value: json) in jsonNames.entries) {
      if (anyNames.contains(name)) {
        continue;
      }
      if (unwrapped[name] case final unwrap?) {
        final child = _childInfo(name);
        if (child != null) {
          names.addAll([
            for (final n in child.known) '${unwrap.prefix}$n${unwrap.suffix}',
          ]);
          continue;
        }
      }
      names
        ..add(json)
        ..addAll(aliases[name]!);
    }
    if (polymorphism case final poly?) {
      names.add(poly.property);
    }
    return names;
  }

  /// The values a class-level `@JsonInclude(JsonInclusion.nonDefault)`
  /// compares with: those of an instance made by the no-argument
  /// constructor.
  late final Map<String, Object?>? defaults = _defaults();

  Map<String, Object?>? _defaults() {
    // The annotation asks for a new instance, so a description without the
    // constructor is an error; the mapper-wide setting falls back to the
    // defaults of the types.
    if (classInclusion == JsonInclusion.nonDefault) {
      introspection.requirePart(
        IntrospectionPart.write,
        'it is written with JsonInclusion.nonDefault, which compares each '
        'value with the one of a new instance',
      );
    }
    try {
      final constructor = introspection.constructor;
      final Object instance;
      if (introspection.isInstantiable) {
        instance = introspection.instantiate();
      } else if (constructor != null &&
          !constructor.parameters.any((p) => p.isRequired)) {
        instance = constructor.newInstance(const []);
      } else {
        return null;
      }
      return {
        for (final property in introspection.properties)
          property.name: property.getValue(instance),
      };
    } on Object {
      return null;
    }
  }

  TypeInfo<Object?> _typeOf(String name) =>
      introspection.constructor?.parameters
          .where((p) => p.name == name)
          .firstOrNull
          ?.type ??
      introspection.getProperty(name)?.typeInfo ??
      const DynamicType();

  _ClassInfo? _childInfo(String name) {
    final child = _typeOf(name).accept(_IntrospectionOf(mapper.introspector));
    return child == null ? null : mapper._info(child);
  }

  // Jackson's POJOPropertiesCollector._sortProperties: the names of
  // `@JsonPropertyOrder` first, then (when sorting) the constructor
  // parameters, then the rest; sorted by JSON name when [sorting], else in
  // declaration order.
  List<IntrospectedProperty<Object>> _writeOrder(JsonPropertyOrder? order) {
    final properties = introspection.properties.toList();
    final sorting =
        (order?.alphabetic ?? false) || mapper.sortPropertiesAlphabetically;
    if (!sorting && (order == null || order.value.isEmpty)) {
      return properties;
    }
    int byName(
      IntrospectedProperty<Object> a,
      IntrospectedProperty<Object> b,
    ) => jsonNames[a.name]!.compareTo(jsonNames[b.name]!);
    if (sorting) {
      properties.sort(byName);
    }
    final ordered = <IntrospectedProperty<Object>>[];
    for (final name in order?.value ?? const <String>[]) {
      // A JSON name, or the Dart name of a property.
      var index = properties.indexWhere((p) => jsonNames[p.name] == name);
      if (index < 0) {
        index = properties.indexWhere((p) => p.name == name);
      }
      if (index >= 0) {
        ordered.add(properties.removeAt(index));
      }
    }
    if (sorting) {
      final creator = {
        for (final parameter
            in introspection.constructor?.parameters ??
                const <IntrospectedParameter>[])
          parameter.name,
      };
      ordered.addAll(properties.where((p) => creator.contains(p.name)));
      properties.removeWhere((p) => creator.contains(p.name));
    }
    return ordered..addAll(properties);
  }

  bool _inView(String name) {
    final view = mapper._view;
    if (view == null) {
      return true;
    }
    final propertyViews = views[name];
    if (propertyViews == null) {
      return mapper.defaultViewInclusion;
    }
    return propertyViews.any((v) => v == view || mapper._extendsView(view, v));
  }

  // Whether property [name] takes part in reading and writing as a
  // regular property.
  bool _regular(String name) =>
      !ignoredNames.contains(jsonNames[name]) &&
      !anyNames.contains(name) &&
      _inView(name);

  // -------------------------------------------------------------------
  // Writing
  // -------------------------------------------------------------------

  Object? write(Object bean, _Path path, Set<Object> seen) {
    introspection.requirePart(
      IntrospectionPart.read,
      'it is written out as JSON',
    );
    // `@JsonValue`: the whole object is written as that value.
    if (valueProperty case final property?) {
      return mapper._write(
        property.getValue(bean),
        path,
        seen,
        property.typeInfo,
        formats[property.name],
      );
    }
    if (valueMethod case final method?) {
      return mapper._write(method.invoke(bean, const []), path, seen);
    }
    if (classFormat?.shape == JsonFormatShape.array) {
      return [
        for (final property in writeOrder)
          if (_regular(property.name) &&
              !writeOnlyNames.contains(property.name))
            mapper._write(
              property.getValue(bean),
              path.key(jsonNames[property.name]!),
              seen,
              property.typeInfo,
              formats[property.name],
            ),
      ];
    }
    final properties = writeProperties(bean, path, seen);
    final poly = polymorphism;
    if (poly == null || poly.info.use == JsonTypeId.deduction) {
      return properties;
    }
    final id = poly.idOf(introspection);
    return switch (poly.info.include) {
      // The type id first, like Jackson.
      JsonTypeInclusion.property => {poly.property: id, ...properties},
      JsonTypeInclusion.existingProperty => properties,
      JsonTypeInclusion.wrapperObject => {id: properties},
      JsonTypeInclusion.wrapperArray => [id, properties],
    };
  }

  Map<String, Object?> writeProperties(
    Object bean,
    _Path path,
    Set<Object> seen, {
    String prefix = '',
    String suffix = '',
  }) {
    introspection.requirePart(
      IntrospectionPart.read,
      'it is written out as JSON',
    );
    final result = <String, Object?>{};
    for (final property in writeOrder) {
      final name = property.name;
      if (!_regular(name) || writeOnlyNames.contains(name)) {
        continue;
      }
      final json = jsonNames[name]!;
      final value = property.getValue(bean);
      if (unwrapped[name] case final unwrap?) {
        final child = value == null
            ? null
            : mapper.introspector.findIntrospection(value);
        if (value == null) {
          continue;
        }
        if (child != null && !child.hasToJson) {
          if (!seen.add(value)) {
            throw JsonMappingException(
              'cycle: ${value.runtimeType} refers back to itself',
              path: '$path',
            );
          }
          try {
            result.addAll(
              mapper
                  ._info(child)
                  .writeProperties(
                    value,
                    path,
                    seen,
                    prefix: '$prefix${unwrap.prefix}',
                    suffix: '${unwrap.suffix}$suffix',
                  ),
            );
          } finally {
            seen.remove(value);
          }
          continue;
        }
      }
      final rule = inclusions[name] ?? classInclusion ?? mapper.inclusion;
      if (!_included(name, value, rule)) {
        continue;
      }
      result['$prefix$json$suffix'] = mapper._write(
        value,
        path.key(json),
        seen,
        property.typeInfo,
        formats[name],
      );
    }
    final any = anyGetter != null
        ? anyGetter!.getValue(bean)
        : anyGetterMethod?.invoke(bean, const []);
    if (any is Map<Object?, Object?>) {
      final valueType = switch (anyGetter?.typeInfo) {
        MapType(:final value) => value,
        _ => null,
      };
      for (final MapEntry(:key, :value) in any.entries) {
        result['$prefix$key$suffix'] = mapper._write(
          value,
          path.key('$key'),
          seen,
          valueType,
        );
      }
    }
    return result;
  }

  bool _included(String name, Object? value, JsonInclusion rule) =>
      switch (rule) {
        JsonInclusion.always => true,
        JsonInclusion.nonNull || JsonInclusion.nonAbsent => value != null,
        JsonInclusion.nonEmpty => !_isEmpty(value),
        JsonInclusion.nonDefault =>
          inclusions[name] == null && defaults != null
              // Class-level: the value of a default instance.
              ? !_deepEquals(value, defaults![name])
              // Otherwise the default of the type.
              : !_isEmpty(value) && value != 0 && value != false,
      };

  static bool _isEmpty(Object? value) =>
      value == null ||
      (value is String && value.isEmpty) ||
      (value is Iterable && value.isEmpty) ||
      (value is Map && value.isEmpty);

  // -------------------------------------------------------------------
  // Reading
  // -------------------------------------------------------------------

  Object read(Object json, _Path path) {
    if (polymorphism case final poly?) {
      return poly.read(this, json, path);
    }
    return readPlain(json, path);
  }

  // Without type ids: the class's own fromJson, or its properties.
  Object readPlain(Object json, _Path path, {bool nested = false}) {
    introspection.requirePart(
      IntrospectionPart.write,
      'it is read in from JSON',
    );
    if (introspection.hasFromJson) {
      try {
        return introspection.fromJson(json);
      } on JsonMappingException {
        rethrow;
      } on Object catch (error) {
        throw JsonMappingException(
          'fromJson of ${introspection.type} failed: $error',
          path: '$path',
          cause: error,
        );
      }
    }
    if (valueProperty != null || valueMethod != null) {
      return _readDelegating(json, path);
    }
    var object = json;
    if (classFormat?.shape == JsonFormatShape.array && object is List) {
      final order = [
        for (final property in writeOrder)
          if (_regular(property.name)) jsonNames[property.name]!,
      ];
      object = <String, Object?>{
        for (var i = 0; i < object.length && i < order.length; i++)
          order[i]: object[i],
      };
    }
    if (object is! Map<Object?, Object?>) {
      throw mapper._expected('an object', json, path);
    }
    return _readObject(object, path, nested: nested);
  }

  // A class written through its `@JsonValue` is read back through a
  // constructor with one parameter (Jackson's delegating creator), the
  // JSON read as that parameter's type.
  Object _readDelegating(Object json, _Path path) {
    final constructor = introspection.constructor;
    final parameters =
        constructor?.parameters ?? const <IntrospectedParameter>[];
    if (constructor == null ||
        parameters.isEmpty ||
        parameters.skip(1).any((p) => p.isRequired)) {
      throw JsonMappingException(
        'cannot read ${introspection.type}: it is written through its '
        '@JsonValue, so it is read through a constructor with one '
        'parameter (or a fromJson); it has none',
        path: '$path',
      );
    }
    final parameter = parameters.first;
    final value = mapper._read(json, parameter.type, path);
    return _construct(constructor, {parameter.name: value}, path);
  }

  String? _presentKey(String name, Map<Object?, Object?> json) {
    for (final key in [jsonNames[name]!, ...aliases[name]!]) {
      if (json.containsKey(key) && !ignoredNames.contains(key)) {
        return key;
      }
    }
    return null;
  }

  Object _readObject(
    Map<Object?, Object?> json,
    _Path path, {
    required bool nested,
  }) {
    final used = <String>{};
    final values = <String, Object?>{};
    final constructor = introspection.constructor;
    final parameterNames = {
      for (final parameter
          in constructor?.parameters ?? const <IntrospectedParameter>[])
        parameter.name,
    };
    // Every regular property and parameter that is present.
    for (final name in jsonNames.keys) {
      if (!_regular(name)) {
        continue;
      }
      final property = introspection.getProperty(name);
      final settable =
          parameterNames.contains(name) || (property?.isWritable ?? false);
      if (unwrapped[name] case final unwrap?) {
        final child = _childInfo(name);
        if (child != null) {
          final sub = <String, Object?>{};
          for (final MapEntry(:key, :value) in json.entries) {
            final text = '$key';
            if (text.length >= unwrap.prefix.length + unwrap.suffix.length &&
                text.startsWith(unwrap.prefix) &&
                text.endsWith(unwrap.suffix)) {
              final stripped = text.substring(
                unwrap.prefix.length,
                text.length - unwrap.suffix.length,
              );
              if (child.known.contains(stripped)) {
                sub[stripped] = value;
                used.add(text);
              }
            }
          }
          if (settable && (sub.isNotEmpty || !_typeOf(name).nullable)) {
            values[name] = child.readPlain(sub, path, nested: true);
          }
          continue;
        }
      }
      final key = _presentKey(name, json);
      if (key == null) {
        continue;
      }
      used.add(key);
      if (!settable || readOnlyNames.contains(name)) {
        // read-only (no setter, or `access: readOnly`), not a constructor
        // parameter
        continue;
      }
      values[name] = mapper._read(
        json[key],
        _typeOf(name),
        path.key(key),
        formats[name],
      );
    }
    // `@JsonAnySetter`: what no property takes.
    final any = <String, Object?>{};
    if (hasAnySetter) {
      final valueType = switch (anySetterName == null
          ? null
          : _typeOf(anySetterName!)) {
        MapType(:final value) => value,
        _ => const DynamicType(),
      };
      for (final MapEntry(:key, :value) in json.entries) {
        final text = '$key';
        if (!used.contains(text) &&
            !known.contains(text) &&
            !ignoredNames.contains(text)) {
          used.add(text);
          any[text] = mapper._read(value, valueType, path.key(text));
        }
      }
      if (anySetterName case final name? when parameterNames.contains(name)) {
        values[name] = _typeOf(name) is MapType
            ? (_typeOf(name) as MapType<Object?, Object?>).create(any.entries)
            : any;
      }
    }
    final Object bean;
    if (constructor != null) {
      bean = _construct(constructor, values, path);
    } else if (introspection.isInstantiable) {
      bean = introspection.instantiate();
    } else {
      throw JsonMappingException(
        '${introspection.type} has no public constructor to create it '
        'from JSON (add one, or mark one @JsonCreator())',
        path: '$path',
      );
    }
    for (final property in introspection.properties) {
      final name = property.name;
      if (parameterNames.contains(name) ||
          !values.containsKey(name) ||
          !property.isWritable) {
        continue;
      }
      final value = values[name];
      final key = jsonNames[name]!;
      if (value == null && !property.nullable) {
        throw JsonMappingException(
          'null is not allowed here',
          path: '${path.key(key)}',
        );
      }
      try {
        property.setValue(bean, value);
      } on Object catch (error) {
        throw JsonMappingException(
          'cannot set $name: $error',
          path: '${path.key(key)}',
          cause: error,
        );
      }
    }
    if (any.isNotEmpty) {
      _setAny(bean, any, parameterNames, path);
    }
    if (mapper.failOnUnknownProperties &&
        !ignoreUnknown &&
        !nested &&
        !hasAnySetter) {
      for (final key in json.keys) {
        if (!used.contains(key) &&
            !known.contains(key) &&
            !ignoredNames.contains(key)) {
          throw JsonMappingException(
            'unknown property "$key" of ${introspection.type} (known: '
            '${known.join(', ')})',
            path: '$path',
          );
        }
      }
    }
    return bean;
  }

  void _setAny(
    Object bean,
    Map<String, Object?> any,
    Set<String> parameterNames,
    _Path path,
  ) {
    try {
      if (anySetterMethod case final method?) {
        for (final MapEntry(:key, :value) in any.entries) {
          method.invoke(bean, [key, value]);
        }
        return;
      }
      final name = anySetterName!;
      if (parameterNames.contains(name)) {
        return; // passed to the constructor
      }
      final property = introspection.getProperty(name)!;
      var map = property.getValue(bean) as Map<Object?, Object?>?;
      if (map == null) {
        final type = _typeOf(name);
        map = type is MapType
            ? (type as MapType<Object?, Object?>).create(const [])
            : <String, Object?>{};
        property.setValue(bean, map);
      }
      map.addAll(any);
    } on JsonMappingException {
      rethrow;
    } on Object catch (error) {
      throw JsonMappingException(
        'the @JsonAnySetter of ${introspection.type} failed: $error',
        path: '$path',
        cause: error,
      );
    }
  }

  // A read-only property (`access: readOnly`) is never read, so a
  // constructor parameter that needs it cannot get a value: says so
  // instead of calling it missing.
  JsonMappingException? _readOnlyParameter(
    IntrospectedParameter parameter,
    _Path path,
  ) => readOnlyNames.contains(parameter.name)
      ? JsonMappingException(
          'property "${jsonNames[parameter.name]}" is read-only '
          '(JsonPropertyAccess.readOnly), so it is not read from JSON, but '
          'the constructor of ${introspection.type} requires it: make '
          'the parameter optional or nullable, or the property not read-only',
          path: '$path',
        )
      : null;

  Object _construct(
    IntrospectedConstructor<Object> constructor,
    Map<String, Object?> values,
    _Path path,
  ) {
    final positional = <(IntrospectedParameter, Object?, bool)>[];
    final named = <Symbol, Object?>{};
    for (final parameter in constructor.parameters) {
      final name = jsonNames[parameter.name]!;
      var present = values.containsKey(parameter.name);
      var value = values[parameter.name];
      if (!present && parameter.isRequired) {
        if (mapper._primitiveDefault(parameter.type) case final primitive?) {
          present = true;
          value = primitive;
        }
      }
      if (!present && parameter.isRequired && !parameter.type.nullable) {
        throw _readOnlyParameter(parameter, path) ??
            JsonMappingException(
              'missing property "$name" (required by '
              '${introspection.type})',
              path: '$path',
            );
      }
      if (parameter.isNamed) {
        if (present || parameter.isRequired) {
          named[parameter.symbol!] = value;
        }
      } else {
        positional.add((parameter, value, present || parameter.isRequired));
      }
    }
    // Trailing optional positional parameters that are absent keep their
    // defaults; an absent one before a present one can only be null.
    while (positional.isNotEmpty && !positional.last.$3) {
      positional.removeLast();
    }
    for (final (parameter, _, given) in positional) {
      if (!given && !parameter.type.nullable) {
        throw _readOnlyParameter(parameter, path) ??
            JsonMappingException(
              'missing property "${jsonNames[parameter.name]}": a later '
              'positional parameter is given, so this one cannot keep its '
              'default',
              path: '$path',
            );
      }
    }
    try {
      return constructor.newInstance([
        for (final (_, value, _) in positional) value,
      ], named);
    } on JsonMappingException {
      rethrow;
    } on Object catch (error) {
      throw JsonMappingException(
        'cannot create ${introspection.type}: $error',
        path: '$path',
        cause: error,
      );
    }
  }
}

/// The type ids of a `@JsonTypeInfo` class and its subtypes.
final class _Polymorphism {
  _Polymorphism(this.mapper, this.base)
    : info = base.annotations.whereType<JsonTypeInfo>().first;

  final ObjectMapper mapper;
  final Introspection<Object> base;
  final JsonTypeInfo info;

  /// The type id property (`@type` by default, like Jackson's `Id.NAME`).
  String get property => info.property.isEmpty ? '@type' : info.property;

  // Ids from `@JsonSubTypes` names.
  final _names = <Introspection<Object>, String>{};

  /// Type id → class: the base, the `@JsonSubTypes` of the base and,
  /// transitively, of the listed classes.
  late final Map<String, Introspection<Object>> byId = _collect();

  Map<String, Introspection<Object>> _collect() {
    final ids = <String, Introspection<Object>>{};
    final seen = <Introspection<Object>>[];
    final queue = [base];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (seen.contains(current)) {
        continue;
      }
      seen.add(current);
      for (final subTypes in current.annotations.whereType<JsonSubTypes>()) {
        for (final sub in subTypes.value) {
          final target =
              mapper.introspector.forType(sub.value) ??
              (throw JsonMappingException(
                'subtype ${sub.value} of ${base.type} is not '
                '@Introspected',
              ));
          if (sub.name.isNotEmpty) {
            _names[target] ??= sub.name;
            ids[sub.name] = target;
          }
          for (final name in sub.names) {
            ids[name] = target;
          }
          queue.add(target);
        }
      }
    }
    for (final introspection in seen) {
      ids.putIfAbsent(_idOf(introspection), () => introspection);
    }
    return ids;
  }

  String _idOf(Introspection<Object> introspection) =>
      _names[introspection] ??
      introspection.annotations.whereType<JsonTypeName>().firstOrNull?.value ??
      introspection.className;

  /// The type id written for [introspection].
  String idOf(Introspection<Object> introspection) {
    // Reading the getter collects the @JsonSubTypes names.
    // ignore: unnecessary_statements
    byId; // collects the @JsonSubTypes names
    return _idOf(introspection);
  }

  Object read(_ClassInfo requested, Object json, _Path path) {
    String? id;
    Object? body = json;
    Introspection<Object>? target;
    var valuePath = path;
    switch (info.include) {
      case _ when info.use == JsonTypeId.deduction:
        target = _deduce(json, path);
      case JsonTypeInclusion.property || JsonTypeInclusion.existingProperty:
        if (json is! Map<Object?, Object?>) {
          throw mapper._expected('an object', json, path);
        }
        final raw = json[property];
        if (raw != null && raw is! String) {
          throw JsonMappingException(
            'type id property "$property" must be a string, got '
            '${ObjectMapper._describe(raw)}',
            path: '$path',
          );
        }
        id = raw as String?;
        body = info.visible ? json : ({...json}..remove(property));
      case JsonTypeInclusion.wrapperObject:
        if (json is! Map<Object?, Object?> || json.length != 1) {
          throw mapper._expected(
            'an object wrapping the value of ${base.type} with its type '
            'id as the only property',
            json,
            path,
          );
        }
        id = '${json.keys.single}';
        body = json.values.single;
        valuePath = path.key(id);
      case JsonTypeInclusion.wrapperArray:
        if (json is! List<Object?> ||
            json.length != 2 ||
            json.first is! String) {
          throw mapper._expected(
            'an array [type id, value] for ${base.type}',
            json,
            path,
          );
        }
        id = json.first! as String;
        body = json[1];
        valuePath = path.index(1);
    }
    if (target == null && id == null) {
      target = _defaultImpl(
        info.include == JsonTypeInclusion.property ||
                info.include == JsonTypeInclusion.existingProperty
            ? 'missing type id property "$property" (for '
                  '${requested.introspection.type})'
            : 'missing type id (for ${requested.introspection.type})',
        valuePath,
      );
    }
    // An unknown id falls back to `defaultImpl` like Jackson; without
    // one it is an error.
    final unknown =
        'could not resolve type id "$id" as a subtype of '
        '${requested.introspection.type}: known type ids = '
        '[${(byId.keys.toList()..sort()).join(', ')}]';
    target ??= byId[id] ?? _defaultImpl(unknown, valuePath);
    if (target != requested.introspection &&
        !target.isSubtypeOf(requested.introspection)) {
      throw JsonMappingException(
        'type id "${id ?? _idOf(target)}" (${target.type}) is not a '
        'subtype of ${requested.introspection.type}',
        path: '$valuePath',
      );
    }
    if (body == null) {
      throw JsonMappingException(
        'null is not allowed here (expected ${target.type})',
        path: '$valuePath',
      );
    }
    return mapper._info(target).readPlain(body, valuePath);
  }

  Introspection<Object> _defaultImpl(String message, _Path path) {
    final type = info.defaultImpl;
    if (type == null) {
      throw JsonMappingException(message, path: '$path');
    }
    return mapper.introspector.forType(type) ??
        (throw JsonMappingException(
          'defaultImpl $type of ${base.type} is not @Introspected',
          path: '$path',
        ));
  }

  // Jackson's AsDeductionTypeDeserializer: every property known to some
  // candidate removes the candidates without it; one left wins.
  Introspection<Object> _deduce(Object json, _Path path) {
    if (json is! Map<Object?, Object?>) {
      throw mapper._expected('an object', json, path);
    }
    var candidates = {
      for (final introspection in byId.values)
        if (introspection.hasFromJson ||
            introspection.isInstantiable ||
            introspection.constructor != null)
          introspection,
    }.toList();
    final everyKnown = {
      for (final candidate in candidates) ...mapper._info(candidate).known,
    };
    for (final key in json.keys) {
      if (!everyKnown.contains(key)) {
        continue;
      }
      candidates = [
        for (final candidate in candidates)
          if (mapper._info(candidate).known.contains(key)) candidate,
      ];
      if (candidates.length == 1) {
        return candidates.single;
      }
    }
    return _defaultImpl(
      'cannot deduce unique subtype of ${base.type} '
      '(${candidates.length} candidates match)',
      path,
    );
  }
}

/// A position in a JSON document, such as `items[2].price`, for error
/// messages.
final class _Path {
  const _Path._(this._parent, this._segment, this.depth);

  static const root = _Path._(null, '', 0);
  static final _identifier = RegExp(r'^[A-Za-z_$][\w$-]*$');

  final _Path? _parent;
  final String _segment;

  // The number of keys and indexes from the root.
  final int depth;

  _Path key(String key) => _Path._(
    this,
    _identifier.hasMatch(key) ? '.$key' : '[${jsonEncode(key)}]',
    depth + 1,
  );

  _Path index(int index) => _Path._(this, '[$index]', depth + 1);

  @override
  String toString() {
    final segments = <String>[];
    for (_Path? path = this; path != null; path = path._parent) {
      segments.add(path._segment);
    }
    final text = segments.reversed.join();
    return text.startsWith('.') ? text.substring(1) : text;
  }
}
