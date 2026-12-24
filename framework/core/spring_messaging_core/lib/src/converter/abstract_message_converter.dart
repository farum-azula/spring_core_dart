import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/converter/serialized_payload_type.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';

/// The base of the converters of a MIME type: a message is read when its
/// content type is one of [supportedMimeTypes] (or it has none, unless
/// [strictContentTypeMatch]); a value is written with the first of them
/// as its content type, unless the headers name another one it supports.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.AbstractMessageConverter`.
abstract base class const AbstractMessageConverter(
  /// The MIME types read and written (`type/subtype`, lower case;
  /// `application/*+json` takes every JSON suffix), the first the one
  /// written.
  final List<String> supportedMimeTypes, {

  /// Whether a message without a content type is refused.
  final bool strictContentTypeMatch = false,

  /// The form a written payload takes.
  final SerializedPayloadType serializedPayloadType =
      SerializedPayloadType.string,
}) implements MessageConverter {
  /// Whether payloads read as [type] are this converter's.
  bool supports(TypeInfo<Object?> type);

  /// The payload of [message] as [targetType]; [supports] and the content
  /// type were checked.
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  );

  /// [payload] written in the form of [serializedPayloadType], or `null`
  /// when it is not this converter's.
  Object? convertToInternal(Object? payload, Map<String, Object?> headers);

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => supports(targetType) && _supportsContentTypeOf(message.headers)
      ? convertFromInternal(message, targetType)
      : null;

  @override
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) {
    if (payload == null || !_supportsContentTypeOf(headers)) {
      return null;
    }
    final serializedPayload = convertToInternal(payload, headers);
    if (serializedPayload == null) {
      return null;
    }
    return GenericMessage(serializedPayload, {
      MessageHeaders.contentTypeHeader: supportedMimeTypes.first,
      ...headers,
    });
  }

  /// [text] in the form of [serializedPayloadType].
  Object serialize(String text) => switch (serializedPayloadType) {
    SerializedPayloadType.string => text,
    SerializedPayloadType.bytes => utf8.encode(text),
  };

  /// A payload read as text: a `String`, or the UTF-8 of bytes; `null`
  /// for anything else.
  static String? textOf(Object? payload) => switch (payload) {
    final String text => text,
    final List<int> bytes => utf8.decode(bytes),
    _ => null,
  };

  /// The `type/subtype` of a content type header's [value], lower case,
  /// without its parameters; `null` when there is none.
  static String? mimeTypeOf(Object? value) => switch (value) {
    final String text when text.trim().isNotEmpty =>
      text.split(';').first.trim().toLowerCase(),
    _ => null,
  };

  // A content type written by a converter is one of the supported ones as
  // it stands, so that is asked first, before the header is parsed.
  bool _supportsContentTypeOf(Map<String, Object?> headers) {
    final contentType = headers[MessageHeaders.contentTypeHeader];
    if (supportedMimeTypes.contains(contentType)) {
      return true;
    }
    final mimeType = mimeTypeOf(contentType);
    if (mimeType == null) {
      return !strictContentTypeMatch;
    }
    return supportedMimeTypes.any(
      (supported) => _matches(supported, mimeType),
    );
  }

  static bool _matches(String supported, String mimeType) {
    if (supported == mimeType) {
      return true;
    }
    final wildcardAt = supported.indexOf('*+');
    if (wildcardAt < 0) {
      return false;
    }
    return mimeType.startsWith(supported.substring(0, wildcardAt)) &&
        mimeType.endsWith(supported.substring(wildcardAt + 1));
  }
}
