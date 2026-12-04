import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// A source of tools: the `@Tool` methods of a bean, the tools of an MCP
/// server, a set an application builds.
///
/// Spring AI (Java): `ToolCallbackProvider` (`getToolCallbacks()`).
abstract interface class ToolCallbackProvider {
  /// The tools, in order.
  List<ToolCallback> get toolCallbacks;
}

/// A [ToolCallbackProvider] whose tools are resolved again for each
/// request, which may take a wait: those of a 2026-07-28 MCP connection,
/// listed (or found kept) through the client of the request.
/// A request's `ChatClientRequestSpec.tools` and a client's
/// `ChatClientBuilder.defaultTools` keep it and resolve it each time a
/// request runs; [toolCallbacks] are the tools known without waiting.
///
/// Spring AI (Java): `ToolCallbackProvider.getToolCallbacks()`, which a
/// `ChatClient` calls for each request and which blocks while it lists;
/// Dart waits on a `Future` instead.
abstract interface class AsyncToolCallbackProvider
    implements ToolCallbackProvider {
  /// The tools of a request, in order.
  Future<List<ToolCallback>> resolveToolCallbacks();
}

/// What turns an object given to a request's tools
/// (`ChatClientRequestSpec.tools`) into tools: a
/// [ToolCallback] is itself, a [ToolCallbackProvider] its tools, and a
/// bean with `@Tool` methods the callbacks the generator wrote for it
/// (registered with [registerBeanTools]).
///
/// Spring AI (Java): `ToolCallbacks.from(Object...)`.
abstract final class ToolCallbacks {
  static final _beanTools = Expando<List<ToolCallback>>('@Tool methods');

  /// The tools of [tools], in order.
  ///
  /// Throws an [ArgumentError] for an object that is none of the three.
  static List<ToolCallback> from(Iterable<Object> tools) => [
    for (final tool in tools) ..._of(tool),
  ];

  static List<ToolCallback> _of(Object tool) => switch (tool) {
    final ToolCallback callback => [callback],
    final ToolCallbackProvider provider => provider.toolCallbacks,
    _ =>
      _beanTools[tool] ??
          (throw ArgumentError.value(
            tool,
            'tools',
            'is no ToolCallback, ToolCallbackProvider or bean with @Tool '
                'methods',
          )),
  };

  /// The tools of the `@Tool` methods of [bean] (what the starter's
  /// post-processor registers for each such bean; applications do not).
  static void registerBeanTools(Object bean, List<ToolCallback> tools) =>
      _beanTools[bean] = List.unmodifiable(tools);

  /// The tools registered for [bean], or `null`.
  static List<ToolCallback>? beanTools(Object bean) => _beanTools[bean];
}
