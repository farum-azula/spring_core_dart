import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  final objectMapper = ObjectMapper();
  const contentTypeHeader = MessageHeaders.contentTypeHeader;

  group('JsonMessageConverter', () {
    final converter = JsonMessageConverter(objectMapper);

    test('writes a value as JSON text with its content type', () {
      final message = converter.toMessage(const {'text': 'milk'});
      expect(message?.payload, '{"text":"milk"}');
      expect(message?.headers.contentType, 'application/json');
    });

    test('reads text and bytes as the type asked for', () {
      const type = ListType(ClassType<int>());
      expect(converter.fromMessage(GenericMessage('[1,2]'), type), [1, 2]);
      expect(
        converter.fromMessage(GenericMessage(utf8.encode('[1,2]')), type),
        [1, 2],
      );
      expect(converter.fromMessage(GenericMessage(12), type), isNull);
    });

    test('takes its own content types, and a message without one', () {
      Object? read(String? contentType) => converter.fromMessage(
        GenericMessage('1', {contentTypeHeader: contentType}),
        const ClassType<int>(),
      );

      expect(read(null), 1);
      expect(read('application/json'), 1);
      expect(read('Application/JSON; charset=utf-8'), 1);
      expect(read('application/problem+json'), 1);
      expect(read('application/xml'), isNull);
      expect(read('text/plain'), isNull);
      expect(
        converter.toMessage(
          1,
          headers: const {contentTypeHeader: 'text/plain'},
        ),
        isNull,
      );
    });

    test('writes with the content type of the headers, when it is one of '
        'its own', () {
      final message = converter.toMessage(
        1,
        headers: const {contentTypeHeader: 'application/problem+json'},
      );
      expect(message?.headers.contentType, 'application/problem+json');
    });

    test('when strict, takes no message without a content type', () {
      final strict = JsonMessageConverter(
        objectMapper,
        strictContentTypeMatch: true,
      );
      expect(
        strict.fromMessage(GenericMessage('1'), const ClassType<int>()),
        isNull,
      );
      expect(strict.toMessage(1), isNull);
      expect(
        strict.toMessage(
          1,
          headers: const {contentTypeHeader: 'application/json'},
        ),
        isNotNull,
      );
    });

    test('writes bytes when asked to', () {
      final bytes = JsonMessageConverter(
        objectMapper,
        serializedPayloadType: SerializedPayloadType.bytes,
      );
      expect(bytes.toMessage(1)?.payload, Uint8List.fromList(utf8.encode('1')));
    });
  });

  test('StringMessageConverter takes text only, as text/plain', () {
    const converter = StringMessageConverter();
    const string = ClassType<String>();
    expect(converter.toMessage('milk')?.headers.contentType, 'text/plain');
    expect(converter.toMessage(1), isNull);
    expect(converter.fromMessage(GenericMessage('milk'), string), 'milk');
    expect(
      converter.fromMessage(GenericMessage(utf8.encode('milk')), string),
      'milk',
    );
    expect(
      converter.fromMessage(GenericMessage('1'), const ClassType<int>()),
      isNull,
    );
  });

  test(
    'ByteArrayMessageConverter takes bytes, as application/octet-stream',
    () {
      const converter = ByteArrayMessageConverter();
      const bytes = ClassType<Uint8List>();
      final message = converter.toMessage([1, 2]);
      expect(message?.payload, isA<Uint8List>());
      expect(message?.headers.contentType, 'application/octet-stream');
      expect(converter.toMessage('milk'), isNull);
      expect(
        converter.fromMessage(GenericMessage([1, 2]), bytes),
        Uint8List.fromList([1, 2]),
      );
      expect(converter.fromMessage(GenericMessage('milk'), bytes), isNull);
      expect(
        converter.fromMessage(
          GenericMessage([1, 2]),
          const ClassType<String>(),
        ),
        isNull,
      );
    },
  );

  test('numbers that are no bytes are left to the next converter', () {
    final converter = CompositeMessageConverter([
      const ByteArrayMessageConverter(),
      JsonMessageConverter(objectMapper),
    ]);
    final scores = converter.toMessage([1200, 980]);
    expect(scores?.payload, '[1200,980]');
    expect(scores?.headers.contentType, 'application/json');
    expect(
      const ByteArrayMessageConverter().fromMessage(
        GenericMessage([1200, -1]),
        const ListType(ClassType<int>()),
      ),
      isNull,
    );
  });

  test('SimpleMessageConverter leaves a payload as it is', () {
    const converter = SimpleMessageConverter();
    final message = converter.toMessage(1, headers: const {'author': 'Ann'});
    expect(message.payload, 1);
    expect(message.headers, {'author': 'Ann'});
    expect(converter.fromMessage(message, const ClassType<int>()), 1);
    expect(converter.fromMessage(message, const ClassType<String>()), isNull);
  });

  test('GenericMessageConverter converts what is of another type', () {
    final converter = GenericMessageConverter();
    expect(converter.toMessage('12').payload, '12');
    expect(
      converter.fromMessage(GenericMessage('12'), const ClassType<int>()),
      12,
    );
    expect(
      converter.fromMessage(GenericMessage(12), const ClassType<int>()),
      12,
    );
    expect(
      converter.fromMessage(GenericMessage(null), const ClassType<int>()),
      isNull,
    );
    expect(
      converter.fromMessage(
        GenericMessage(StateError('closed')),
        const ClassType<int>(),
      ),
      isNull,
    );
  });

  test('CompositeMessageConverter asks each converter in turn', () {
    final converter = CompositeMessageConverter([
      const StringMessageConverter(),
      JsonMessageConverter(objectMapper),
    ]);
    expect(converter.toMessage('milk')?.headers.contentType, 'text/plain');
    expect(converter.toMessage([1])?.headers.contentType, 'application/json');
    expect(
      converter.fromMessage(GenericMessage('[1]'), const ClassType<String>()),
      '[1]',
    );
    expect(
      converter.fromMessage(
        GenericMessage('[1]'),
        const ListType(ClassType<int>()),
      ),
      [1],
    );
    expect(
      CompositeMessageConverter(const []).toMessage('milk'),
      isNull,
    );
  });
}
