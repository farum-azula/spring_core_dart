import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// A source of tools: the `@Tool` methods of a bean, the tools of an MCP
/// server, a set an application builds.
///
/// Spring AI (Java): `ToolCallbackProvider` (`getToolCallbacks()`).
abstract interface class ToolCallbackProvider {
  /// The tools, in order.
  List<ToolCallback> get toolCallbacks;
}

/// What turns an object given to `ChatClient.tools(...)` into tools: a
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
