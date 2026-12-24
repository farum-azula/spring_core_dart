/// The form a converter writes a payload in.
///
/// Spring (Java): the `serializedPayloadClass` of an
/// `AbstractMessageConverter`, `String.class` or `byte[].class`.
enum SerializedPayloadType() {
  /// A `String`.
  string,

  /// A `Uint8List`: the UTF-8 of the text.
  bytes,
}
