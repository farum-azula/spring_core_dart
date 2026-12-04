// The registry of the MCP client's handler methods: a prototype bean's
// methods are not handlers (Spring AI scans the singletons only), two
// @McpSampling methods for one connection fail the startup, a connection
// of 2026-07-28 gets the handlers too, the bean is looked up when a server
// asks.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:test/test.dart';

final class _Sampler {
  final asked = <String>[];

  McpCreateMessageResult sample(McpCreateMessageRequest request) {
    asked.add('${request.maxTokens}');
    return McpCreateMessageResult.text('ok', model: 'm');
  }
}

BeanDefinition<_Sampler> _sampler(
  String name, {
  List<String> clients = const ['books'],
  String scope = ScopeType.singleton,
}) => BeanDefinition<_Sampler>(
  name: name,
  scope: scope,
  create: (r) => _Sampler(),
  annotatedMethods: [
    IntrospectedMethod<_Sampler>(
      'sample',
      parameters: const [
        IntrospectedParameter(
          'request',
          type: ClassType<McpCreateMessageRequest>(),
          isRequired: true,
        ),
      ],
      invoke: (bean, arguments) =>
          bean.sample(arguments.single! as McpCreateMessageRequest),
      annotations: [McpSampling(clients: clients)],
    ),
  ],
);

McpClientSpec _spec({
  McpClientProtocol protocol = McpClientProtocol.legacy,
}) => McpClientSpec(
  'books',
  McpStreamableHttpClientTransport(Uri.parse('http://books/mcp'), _NoHttp()),
  clientInfo: const McpImplementation(name: 'shop', version: '1'),
  protocol: protocol,
);

void main() {
  test("a singleton's method answers when the server asks; a prototype's "
      'is no handler', () async {
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(_sampler('sampler'))
      ..registerBeanDefinition(
        _sampler('perCall', clients: ['maps'], scope: ScopeType.prototype),
      );
    final registry = McpClientHandlerRegistry()..setBeanFactory(factory);
    expect(registry.hasHandlers('books', McpSampling), isTrue);
    expect(registry.hasHandlers('maps', McpSampling), isFalse);
    final spec = _spec();
    registry.apply(spec);
    final result = await spec.sampling!(
      const McpCreateMessageRequest([], maxTokens: 7),
    );
    expect(result.model, 'm');
    expect((factory.getBeanByName('sampler') as _Sampler).asked, ['7']);
  });

  test('two sampling methods for one connection fail', () {
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(_sampler('a'))
      ..registerBeanDefinition(_sampler('b'));
    expect(
      () => McpClientHandlerRegistry().setBeanFactory(factory),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '${e.message}',
          'message',
          contains('Found 2 sampling handlers for client [books]'),
        ),
      ),
    );
  });

  test('a 2026-07-28 connection gets the handlers too: it asks in multi '
      'round-trip results, which the client fulfils with them', () async {
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(_sampler('sampler'));
    final spec = _spec(protocol: McpClientProtocol.modern);
    McpClientHandlerRegistry()
      ..setBeanFactory(factory)
      ..apply(spec);
    final result = await spec.sampling!(
      const McpCreateMessageRequest([], maxTokens: 3),
    );
    expect(result.model, 'm');
  });
}

final class _NoHttp implements HttpTransport {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
