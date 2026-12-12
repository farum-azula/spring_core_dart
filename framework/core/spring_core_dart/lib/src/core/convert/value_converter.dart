import 'package:spring_core_dart/src/core/convert/conversion_service.dart';

/// Converts a value of [S] into a [T]: one entry of a `ConversionService`.
///
/// A bean of this type is added to the context's conversion service when
/// the context starts (the `conversionService` bean when the application
/// has one, else a `DefaultConversionService` the context registers under
/// that name), so `conversionService.convert<T>(source)` calls it, and so
/// does the conversion of `@Value` arguments. Each method of a `@Mapper`
/// with one source and a result is such a bean, unless the mapper says
/// `converters: false`; a hand-written one is the same thing in code.
///
/// Extend it (it adds itself to a registry with its own [S] and [T]):
///
/// ```dart
/// @Component()
/// class MoneyConverter extends ValueConverter<String, Money> {
///   @override
///   Money convert(String source) => Money.parse(source);
/// }
///
/// // Anywhere:
/// final price = conversionService.convert<Money>('9.99 EUR');
/// ```
///
/// [ValueConverter.of] makes one of a function.
///
/// Spring (Java): `org.springframework.core.convert.converter.Converter`
/// beans, which Spring Boot adds to the application's conversion service
/// (`ApplicationConversionService.addBeans`). Not named `Converter`:
/// `dart:convert` declares one, and most applications import it.
abstract class ValueConverter<S, T> {
  /// A converter.
  const ValueConverter();

  /// A converter calling [convert].
  const factory ValueConverter.of(T Function(S source) convert) =
      _FunctionConverter<S, T>;

  /// [source] as a [T]. An error it throws reaches the caller of the
  /// conversion service wrapped in a `ConversionFailedException`.
  T convert(S source);

  /// Adds this converter to [registry], from [S] to [T].
  void addTo(ConverterRegistry registry) =>
      registry.addConverter<S, T>(convert);

  @override
  String toString() => 'ValueConverter<$S, $T>';
}

final class _FunctionConverter<S, T> extends ValueConverter<S, T> {
  const _FunctionConverter(this._convert);

  final T Function(S source) _convert;

  @override
  T convert(S source) => _convert(source);
}
