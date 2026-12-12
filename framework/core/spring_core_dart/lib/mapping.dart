/// Object mappers written by the build: `@Mapper()` on an abstract class
/// makes a bean whose methods copy one object into another, property by
/// property, as plain Dart code (no reflection, no property names read
/// while the application runs).
///
/// Import it for the annotations alone; it is also exported by
/// `package:spring_core_dart/spring_core_dart.dart`. Each method with one
/// source is also a `ValueConverter` of the context's `ConversionService`.
///
/// ```dart
/// @Mapper()
/// abstract class OrderMapper {
///   @PropertyMapping(target: 'total', source: 'amount')
///   OrderView toView(Order order);
/// }
/// ```
///
/// Spring (Java): MapStruct's `@Mapper(componentModel = "spring")`.
library;

export 'package:spring_core_dart/src/core/convert/value_converter.dart';
export 'package:spring_core_dart/src/mapping/annotations.dart';
export 'package:spring_core_dart/src/mapping/mapping_conversions.dart';
