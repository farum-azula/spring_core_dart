import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message.dart';

/// Turns a message's payload into the type a handler takes, and a value
/// into a message: what `@Payload()` parameters, `convertAndSend` and
/// `@SendTo` replies go through.
///
/// Spring (Java): `org.springframework.messaging.converter.MessageConverter`.
abstract interface class MessageConverter {
  /// The payload of [message] as [targetType]; `null` when this converter
  /// cannot make one (the next one is asked).
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  );

  /// A message of [payload] with [headers] (a content type added when the
  /// converter writes one); `null` when this converter cannot.
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  });
}

/// The payload as it is: read when it already is of the target type,
/// written unchanged.
///
/// Spring (Java): `SimpleMessageConverter`.
final class SimpleMessageConverter implements MessageConverter {
  /// The converter; it has no state.
  const SimpleMessageConverter();

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => targetType.isInstance(message.payload) ? message.payload : null;

  @override
  GenericMessage<Object?> toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) => GenericMessage(payload, headers);
}

/// The payload as it is, or converted to the target type by a
/// [ConversionService] (`'42'` to `42`).
///
/// Spring (Java): `GenericMessageConverter`.
final class GenericMessageConverter implements MessageConverter {
  /// The converter of [conversionService] (the shared default one when
  /// `null`).
  GenericMessageConverter([ConversionService? conversionService])
    : conversionService =
          conversionService ?? DefaultConversionService.sharedInstance;

  /// Converts what is not of the target type already.
  final ConversionService conversionService;

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    final payload = message.payload;
    if (targetType.isInstance(payload)) {
      return payload;
    }
    if (payload == null ||
        !conversionService.canConvert(payload, targetType.type)) {
      return null;
    }
    return conversionService.convertTo(payload, targetType.type);
  }

  @override
  GenericMessage<Object?> toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) => GenericMessage(payload, headers);
}

/// The form a converter writes a payload in.
enum SerializedPayload {
  /// A `String`.
  string,

  /// A `Uint8List` (the text's UTF-8).
  bytes,
}

/// The base of the converters of a media type: a message is read when its
/// `contentType` header is one of [supportedMimeTypes] (or it has none,
/// unless [strictContentTypeMatch]); a value is written with the first of
/// them as its content type, unless the headers name another one it
/// supports.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.AbstractMessageConverter`.
abstract base class AbstractMessageConverter implements MessageConverter {
  /// The converter of [supportedMimeTypes] (`type/subtype`, lower case;
  /// `application/*+json` takes every JSON suffix), writing in
  /// [serializedPayload].
  const AbstractMessageConverter(
    this.supportedMimeTypes, {
    this.strictContentTypeMatch = false,
    this.serializedPayload = SerializedPayload.string,
  });

  /// The media types read and written, the first the one written.
  final List<String> supportedMimeTypes;

  /// Whether a message without a `contentType` header is refused.
  final bool strictContentTypeMatch;

  /// The form a written payload takes.
  final SerializedPayload serializedPayload;

  /// Whether payloads read as [type] are this converter's.
  bool supports(TypeInfo<Object?> type);

  /// [message]'s payload as [targetType]; [supports] and the content type
  /// were checked.
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  );

  /// [payload] written in [serializedPayload]'s form, or `null` when it is
  /// not this converter's.
  Object? convertToInternal(Object? payload, Map<String, Object?> headers);

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => supports(targetType) && _supportsContentType(message.headers.asMap)
      ? convertFromInternal(message, targetType)
      : null;

  @override
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) {
    if (payload == null || !_supportsContentType(headers)) {
      return null;
    }
    final written = convertToInternal(payload, headers);
    if (written == null) {
      return null;
    }
    return GenericMessage(written, {
      MessageHeaders.contentType: supportedMimeTypes.first,
      ...headers,
    });
  }

  /// [text] in [serializedPayload]'s form.
  Object serialized(String text) => switch (serializedPayload) {
    SerializedPayload.string => text,
    SerializedPayload.bytes => Uint8List.fromList(utf8.encode(text)),
  };

  /// A payload read as text: a `String`, or the UTF-8 of bytes; `null`
  /// for anything else.
  static String? textOf(Object? payload) => switch (payload) {
    final String text => text,
    final List<int> bytes => utf8.decode(bytes),
    _ => null,
  };

  bool _supportsContentType(Map<String, Object?> headers) {
    final type = mimeTypeOf(headers[MessageHeaders.contentType]);
    if (type == null) {
      return !strictContentTypeMatch;
    }
    return supportedMimeTypes.any((supported) => _matches(supported, type));
  }

  static bool _matches(String supported, String type) {
    if (supported == type) {
      return true;
    }
    final suffix = supported.indexOf('*+');
    if (suffix < 0) {
      return false;
    }
    final prefix = supported.substring(0, suffix);
    return type.startsWith(prefix) &&
        type.endsWith(supported.substring(suffix + 1));
  }

  /// The `type/subtype` of a `contentType` header's [value], lower case,
  /// without its parameters; `null` when there is none.
  static String? mimeTypeOf(Object? value) => switch (value) {
    final String text when text.trim().isNotEmpty =>
      text.split(';').first.trim().toLowerCase(),
    _ => null,
  };
}

/// Text: a `String` payload, or bytes read as UTF-8 (`text/plain`).
///
/// Spring (Java): `StringMessageConverter`.
final class StringMessageConverter extends AbstractMessageConverter {
  /// The converter of `text/plain`, writing in [serializedPayload].
  const StringMessageConverter({
    super.strictContentTypeMatch,
    super.serializedPayload,
  }) : super(const ['text/plain']);

  @override
  bool supports(TypeInfo<Object?> type) => type.type == String;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => AbstractMessageConverter.textOf(message.payload);

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      payload is String ? serialized(payload) : null;
}

/// Bytes (`application/octet-stream`): a `Uint8List` payload, or a
/// `List<int>` copied into one.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.ByteArrayMessageConverter`.
final class ByteArrayMessageConverter extends AbstractMessageConverter {
  /// The converter of `application/octet-stream`.
  const ByteArrayMessageConverter({super.strictContentTypeMatch})
    : super(const ['application/octet-stream']);

  @override
  bool supports(TypeInfo<Object?> type) =>
      type.type == Uint8List || type.type == List<int>;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => switch (message.payload) {
    final Uint8List bytes => bytes,
    final List<int> bytes => Uint8List.fromList(bytes),
    _ => null,
  };

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      switch (payload) {
        final Uint8List bytes => bytes,
        final List<int> bytes => Uint8List.fromList(bytes),
        _ => null,
      };
}

/// JSON (`application/json`, `application/*+json`) through the
/// [objectMapper]: a payload (text, or its UTF-8 bytes) is read as the
/// target type, a value written as its JSON; a type the mapper does not
/// know (no `@Introspected()`) fails as a `MessageConversionException`
/// where the payload is read.
///
/// Spring (Java): `JacksonJsonMessageConverter`
/// (`MappingJackson2MessageConverter`).
final class JsonMessageConverter extends AbstractMessageConverter {
  /// The converter reading and writing with [objectMapper], writing in
  /// [serializedPayload].
  JsonMessageConverter(
    this.objectMapper, {
    super.strictContentTypeMatch,
    super.serializedPayload,
  }) : super(const ['application/json', 'application/*+json']);

  /// Reads and writes the JSON.
  final ObjectMapper objectMapper;

  @override
  bool supports(TypeInfo<Object?> type) => true;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    final text = AbstractMessageConverter.textOf(message.payload);
    if (text == null) {
      return null;
    }
    return objectMapper.readValue<Object?>(text, targetType);
  }

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      serialized(objectMapper.writeValueAsString(payload));
}

/// The first of [converters] that converts: a payload's reader, a value's
/// writer.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.CompositeMessageConverter`.
final class CompositeMessageConverter implements MessageConverter {
  /// The converter asking [converters] in order.
  CompositeMessageConverter(List<MessageConverter> converters)
    : converters = List.unmodifiable(converters);

  /// Asked in order.
  final List<MessageConverter> converters;

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    for (final converter in converters) {
      final value = converter.fromMessage(message, targetType);
      if (value != null) {
        return value;
      }
    }
    return null;
  }

  @override
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) {
    for (final converter in converters) {
      final message = converter.toMessage(payload, headers: headers);
      if (message != null) {
        return message;
      }
    }
    return null;
  }
}
