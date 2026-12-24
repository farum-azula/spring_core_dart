import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/abstract_message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Bytes (`application/octet-stream`): a `Uint8List` payload, or a
/// `List<int>` of bytes copied into one. A list with a number that is no
/// byte (`[1200, 980]`) is numbers, not bytes: it is left to the next
/// converter, never cut to fit.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.ByteArrayMessageConverter`.
final class const ByteArrayMessageConverter({super.strictContentTypeMatch})
    extends AbstractMessageConverter {
  this : super(const ['application/octet-stream']);

  @override
  bool supports(TypeInfo<Object?> type) =>
      type.type == Uint8List || type.type == List<int>;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => _bytesOf(message.payload);

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      _bytesOf(payload);

  static Uint8List? _bytesOf(Object? payload) => switch (payload) {
    final Uint8List bytes => bytes,
    final List<int> bytes when bytes.every(_isByte) => Uint8List.fromList(
      bytes,
    ),
    _ => null,
  };

  static bool _isByte(int value) => value >= 0 && value <= 255;
}
