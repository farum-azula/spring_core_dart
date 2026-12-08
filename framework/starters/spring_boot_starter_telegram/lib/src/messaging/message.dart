/// A message: its [payload] and its [headers], as a handler method
/// receives it.
///
/// Spring (Java): `org.springframework.messaging.Message` and its
/// implementation `GenericMessage` (here one class, named so that it does
/// not clash with Telegram's `Message`).
final class GenericMessage<T> {
  /// [payload] with [headers].
  GenericMessage(this.payload, [Map<String, Object?> headers = const {}])
    : headers = MessageHeaders(headers);

  GenericMessage._(this.payload, this.headers);

  /// What the message carries.
  final T payload;

  /// What is known about it: its destination, its source, ...
  final MessageHeaders headers;

  /// This message with [values] added to its headers.
  GenericMessage<T> withHeaders(Map<String, Object?> values) =>
      GenericMessage._(payload, headers._with(values));

  @override
  String toString() => 'GenericMessage($payload, $headers)';
}

/// The headers of a [GenericMessage]: a read-only map of names to values.
///
/// Spring (Java): `org.springframework.messaging.MessageHeaders`.
final class MessageHeaders {
  /// The headers [values].
  MessageHeaders(Map<String, Object?> values)
    : _values = Map.unmodifiable(values);

  /// The header of the destination a mapping matches (a `String`).
  static const String destination = 'destination';

  /// The header of the variables the matched destination pattern took
  /// (a `Map<String, String>`), read by `@DestinationVariable`.
  static const String destinationVariables = 'destinationVariables';

  final Map<String, Object?> _values;

  /// The header [name], or `null`.
  Object? operator [](String name) => _values[name];

  /// Whether there is a header [name].
  bool containsKey(String name) => _values.containsKey(name);

  /// Every header.
  Map<String, Object?> get asMap => _values;

  /// The [destination] header.
  String? get destinationValue => _values[destination] as String?;

  MessageHeaders _with(Map<String, Object?> values) =>
      MessageHeaders({..._values, ...values});

  @override
  String toString() => '$_values';
}
