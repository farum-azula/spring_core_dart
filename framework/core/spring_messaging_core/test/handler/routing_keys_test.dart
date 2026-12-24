import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a route of any routing key is asked with those of each key, in its '
      'place among them', () async {
    final taken = <String>[];
    MessageEndpointRegistration takes(_Texts mapping, String name) =>
        MessageEndpointRegistration(
          mapping,
          FunctionEndpoint(name, (message) => taken.add(name)),
        );
    final messageHandler = MethodMessageHandler(
      beanFactory: DefaultListableBeanFactory(),
      registrations: [
        takes(const _Texts({'urgent'}), 'urgent of any kind'),
        takes(const _Texts({'milk'}, kind: 'note'), 'a note of milk'),
        takes(const _Texts({'milk', 'bread'}), 'the rest'),
      ],
      routeCompilers: const [_TextsRouteCompiler()],
      routingKeyOf: (message) => message.headers['kind'],
    )..afterPropertiesSet();
    Future<bool> send(String kind, String text) =>
        messageHandler.handleMessage(GenericMessage(text, {'kind': kind}));

    await send('note', 'urgent');
    await send('note', 'milk');
    await send('note', 'bread');
    await send('photo', 'milk');
    expect(taken, [
      'urgent of any kind',
      'a note of milk',
      'the rest',
      'the rest',
    ]);
  });

  test('a plain mapping of a handler with a routing key of its own is '
      'asked about every message', () async {
    final messageHandler = MethodMessageHandler(
      beanFactory: DefaultListableBeanFactory(),
      registrations: [
        MessageEndpointRegistration(
          const MessageMapping('notes/all'),
          FunctionEndpoint('all notes', (message) => null),
        ),
      ],
      routingKeyOf: (message) => message.headers['kind'],
    )..afterPropertiesSet();
    final handled = await messageHandler.handleMessage(
      GenericMessage(null, const {
        'kind': 'note',
        MessageHeaders.destinationHeader: 'notes/all',
      }),
    );
    expect(handled, isTrue);
  });
}

// Takes the messages whose payload is one of [texts]: those of [kind],
// which is their routing key, or of any kind. The routes are asked in the
// order of their registrations.
final class const _Texts(final Set<String> texts, {final String? kind})
    extends MessageMapping;

final class const _TextsRouteCompiler() implements MessageRouteCompiler {
  @override
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) => mapping is _Texts ? _TextsRoute(mapping) : null;
}

final class const _TextsRoute(final _Texts _mapping) implements MessageRoute {
  @override
  int get order => 0;

  @override
  int get specificity => 0;

  @override
  Object get ambiguityKey => _mapping;

  @override
  String get description => 'the texts ${_mapping.texts}';

  @override
  Set<Object>? get routingKeys => switch (_mapping.kind) {
    final kind? => {kind},
    null => null,
  };

  @override
  Map<String, String>? match(GenericMessage<Object?> message) =>
      _mapping.texts.contains(message.payload) ? const {} : null;
}
