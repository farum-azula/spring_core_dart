import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        BeanDefinitionRegistry,
        BeanFactory,
        BeanFactoryAware,
        IntrospectedMethod,
        SpringLog;
import 'package:spring_boot_starter_ai/src/mcp/annotation/mcp_annotations.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_client_spec.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// The `@McpSampling`, `@McpElicitation`, `@McpLogging`, `@McpProgress`,
/// `@McpToolListChanged`, `@McpResourceListChanged` and
/// `@McpPromptListChanged` methods of the singleton beans, by the
/// connections they name: found in the bean definitions when the registry
/// is made (before the clients, which declare the capabilities the
/// methods need), called on their beans when a server asks or tells.
///
/// Two `@McpSampling` (or two `@McpElicitation`) methods for one
/// connection are an [ArgumentError] at startup. A 2026-07-28 connection
/// gets no sampling or elicitation (the revision asks in multi round-trip
/// results, which the client does not answer), and a warning says so.
///
/// Spring AI (Java): `ClientMcpAsyncHandlersRegistry`
/// (`spring.ai.mcp.client.annotation-scanner.enabled`).
final class McpClientHandlerRegistry implements BeanFactoryAware {
  static const _log = SpringLog('spring.ai.mcp.client');

  BeanFactory? _beanFactory;
  final _handlers = <_Handler>[];

  /// Finds the annotated methods in [beanFactory]'s definitions.
  @override
  void setBeanFactory(BeanFactory beanFactory) {
    _beanFactory = beanFactory;
    _handlers.clear();
    if (beanFactory is! BeanDefinitionRegistry) {
      return;
    }
    final registry = beanFactory as BeanDefinitionRegistry;
    for (final name in registry.beanDefinitionNames) {
      final definition = registry.getBeanDefinition(name);
      if (!definition.isSingleton) {
        continue;
      }
      for (final method in definition.annotatedMethods) {
        for (final kind in _kinds) {
          if (kind.clients(method) case final clients?) {
            _handlers.add(_Handler(name, method, kind, clients));
          }
        }
      }
    }
    for (final kind in _kinds.where((kind) => kind.single)) {
      final byClient = <String, List<String>>{};
      for (final handler in _handlers.where((h) => h.kind == kind)) {
        for (final client in handler.clients) {
          (byClient[client] ??= []).add(handler.beanName);
        }
      }
      for (final MapEntry(key: client, value: beans) in byClient.entries) {
        if (beans.length > 1) {
          throw ArgumentError(
            'Found 2 ${kind.noun} handlers for client [$client], found in '
            'bean with names $beans. Only one @${kind.annotation} handler '
            'is allowed per client',
          );
        }
      }
    }
  }

  /// Whether a method annotated [annotation] (such as `McpSampling`)
  /// names the connection [client].
  bool hasHandlers(String client, Type annotation) =>
      _handlers.any((h) => h.kind.type == annotation && h.names(client));

  /// Sets on [spec] the methods that name its connection: its sampling
  /// and elicitation handlers, its consumers.
  void apply(McpClientSpec spec) {
    for (final handler in _handlers) {
      if (!handler.names(spec.name)) {
        continue;
      }
      if (spec.protocol == McpClientProtocol.modern && handler.kind.single) {
        _log.warning(
          'The @${handler.kind.annotation} methods for the MCP connection '
          "'${spec.name}' are not called: the connection uses the MODERN "
          'protocol, whose requests for input this client does not answer',
        );
        continue;
      }
      handler.kind.apply(spec, (value) => _call(handler, value));
    }
  }

  Future<Object?> _call(_Handler handler, Object? value) async {
    final factory =
        _beanFactory ??
        (throw StateError('The MCP client handlers have no bean factory'));
    final bean = factory.getBeanByName(handler.beanName);
    final result = handler.method.invoke(bean, [
      if (handler.method.parameters.isNotEmpty) value,
    ]);
    return result is Future<Object?> ? await result : result;
  }
}

final class _Handler {
  _Handler(this.beanName, this.method, this.kind, this.clients);

  final String beanName;
  final IntrospectedMethod<Object> method;
  final _Kind kind;
  final List<String> clients;

  bool names(String client) =>
      clients.contains(client) || (kind.emptyIsEvery && clients.isEmpty);
}

// One annotation: its connections, whether one method per connection,
// and what it sets on a client's spec, given the call of its method.
final class _Kind {
  const _Kind(
    this.type,
    this.annotation,
    this.noun,
    this.clients,
    this.apply, {
    this.single = false,
    this.emptyIsEvery = false,
  });

  final Type type;
  final String annotation;
  final String noun;
  final List<String>? Function(IntrospectedMethod<Object> method) clients;
  final void Function(
    McpClientSpec spec,
    Future<Object?> Function(Object? value) call,
  )
  apply;
  final bool single;
  final bool emptyIsEvery;
}

final _kinds = [
  _Kind(
    McpSampling,
    'McpSampling',
    'sampling',
    (method) => method.annotation<McpSampling>()?.clients,
    (spec, call) =>
        spec.sampling = (request) async =>
            (await call(request))! as McpCreateMessageResult,
    single: true,
  ),
  _Kind(
    McpElicitation,
    'McpElicitation',
    'elicitation',
    (method) => method.annotation<McpElicitation>()?.clients,
    (spec, call) =>
        spec.elicitation = (request) async =>
            (await call(request))! as McpElicitResult,
    single: true,
  ),
  _Kind(
    McpLogging,
    'McpLogging',
    'logging',
    (method) => method.annotation<McpLogging>()?.clients,
    (spec, call) =>
        spec.loggingConsumers.add((McpLoggingMessage message) => call(message)),
  ),
  _Kind(
    McpProgress,
    'McpProgress',
    'progress',
    (method) => method.annotation<McpProgress>()?.clients,
    (spec, call) => spec.progressConsumers.add(
      (McpProgressNotification progress) => call(progress),
    ),
  ),
  _Kind(
    McpToolListChanged,
    'McpToolListChanged',
    'tool list changed',
    (method) => method.annotation<McpToolListChanged>()?.clients,
    (spec, call) => spec.toolsChangeConsumers.add(
      (List<McpToolDefinition> tools) => call(tools),
    ),
    emptyIsEvery: true,
  ),
  _Kind(
    McpResourceListChanged,
    'McpResourceListChanged',
    'resource list changed',
    (method) => method.annotation<McpResourceListChanged>()?.clients,
    (spec, call) => spec.resourcesChangeConsumers.add(
      (List<McpResourceDefinition> resources) => call(resources),
    ),
    emptyIsEvery: true,
  ),
  _Kind(
    McpPromptListChanged,
    'McpPromptListChanged',
    'prompt list changed',
    (method) => method.annotation<McpPromptListChanged>()?.clients,
    (spec, call) => spec.promptsChangeConsumers.add(
      (List<McpPromptDefinition> prompts) => call(prompts),
    ),
    emptyIsEvery: true,
  ),
];
