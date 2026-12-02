import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/tool_calling_configuration.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/tool_calling_properties.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_tool_callbacks.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_http_server_transport.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_request_state.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_features.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_server_spec.dart';
import 'package:spring_boot_starter_ai/src/mcp/server/mcp_tool_utils.dart';
import 'package:spring_boot_starter_ai/src/mcp_server_autoconfigure/mcp_server_properties.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show AllowedOrigins;

/// The MCP server's beans: the `McpServer` of `spring.ai.mcp.server.*`
/// with the application's specification beans, its `ToolCallback` and
/// `ToolCallbackProvider` beans as tools (not its MCP clients' tools,
/// unless `expose-mcp-client-tools`, and not those the chat loop's
/// confirmation policy names, unless
/// `expose-tools-requiring-confirmation`), changed by its
/// `McpServerCustomizer` beans, and (unless `stdio`) the HTTP transport,
/// a `HandlerMapping` the web starter serves. The `@McpTool`,
/// `@McpResource`, `@McpPrompt` and `@McpComplete` methods join the
/// server as their beans are made (unless
/// `annotation-scanner.enabled: false`).
///
/// Spring AI (Java): `McpServerAutoConfiguration`,
/// `McpServerStatelessAutoConfiguration`, `McpServerModernAutoConfiguration`,
/// `ToolCallbackConverterAutoConfiguration` and the WebMVC transports'
/// auto-configurations.
@Configuration()
@ConditionalOnProperty('spring.ai.mcp.server.enabled', havingValue: 'true')
class McpServerConfiguration {
  /// The server; the application's own `McpServer` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  McpServer mcpServer(
    McpServerProperties properties,
    McpServerModernProperties modern,
    List<McpToolSpecification>? tools,
    List<McpResourceSpecification>? resources,
    List<McpResourceTemplateSpecification>? resourceTemplates,
    List<McpPromptSpecification>? prompts,
    List<McpCompletionSpecification>? completions,
    List<ToolCallback>? toolCallbacks,
    List<ToolCallbackProvider>? toolCallbackProviders,
    List<McpServerCustomizer>? customizers,
    ToolExecutionExceptionProcessor? toolExecutionExceptionProcessor,
    ToolCallingProperties? toolCalling,
    List<ToolCallConfirmationPolicy>? confirmationPolicies,
    McpRequestStateCodec? requestStateCodec,
    Environment environment,
  ) {
    final capabilities = properties.capabilities;
    final confirmation = ToolCallingConfiguration.confirmationPolicy(
      toolCalling?.confirmation ?? ToolConfirmationProperties(),
      confirmationPolicies ?? const [],
    );
    final expose = properties.exposeToolsRequiringConfirmation;
    final spec =
        McpServerSpec(
            McpImplementation(
              name: properties.name,
              version: properties.version,
            ),
          )
          ..instructions = properties.instructions
          ..tools.addAll([
            ...?tools,
            if (properties.toolCallbackConverter)
              for (final callback in _toolCallbacks(
                toolCallbacks,
                toolCallbackProviders,
                exposeMcpClientTools: properties.exposeMcpClientTools,
                exposeToolsRequiringConfirmation: expose,
                confirmation: confirmation,
              ))
                _specification(
                  callback,
                  properties.toolResponseMimeType[callback.definition.name],
                  confirmation,
                  exposeToolsRequiringConfirmation: expose,
                ),
          ])
          ..resources.addAll(resources ?? const [])
          ..resourceTemplates.addAll(resourceTemplates ?? const [])
          ..prompts.addAll(prompts ?? const [])
          ..completions.addAll(completions ?? const [])
          ..toolCapability = capabilities.tool
          ..resourceCapability = capabilities.resource
          ..promptCapability = capabilities.prompt
          ..completionCapability = capabilities.completion
          ..toolChangeNotification = properties.toolChangeNotification
          ..resourceChangeNotification = properties.resourceChangeNotification
          ..promptChangeNotification = properties.promptChangeNotification
          ..resourceSubscribe = capabilities.resourceSubscribe
          ..maxResourceSubscriptions = properties.maxResourceSubscriptions
          ..supportedVersions = modern.supportedVersions
          ..discoverTtl = modern.discoverTtl
          ..discoverCacheScope = modern.discoverCacheScope
          ..listTtl = modern.listTtl
          ..listCacheScope = modern.listCacheScope
          ..pageSize = properties.protocol == McpHttpProtocol.modern
              ? modern.pageSize
              : null
          ..requestTimeout = properties.requestTimeout
          ..toolExecutionExceptionProcessor =
              toolExecutionExceptionProcessor ??
              const DefaultToolExecutionExceptionProcessor()
          ..requestStateCodec =
              requestStateCodec ??
              _requestStateCodec(modern, properties, environment);
    for (final customizer in customizers ?? const <McpServerCustomizer>[]) {
      customizer.customize(spec);
    }
    return spec.build();
  }

  /// The HTTP transport of [server] (`streamable`, `stateless` or
  /// `modern`), unless the server is on stdio.
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnProperty(
    'spring.ai.mcp.server.stdio',
    havingValue: 'false',
    matchIfMissing: true,
  )
  McpHttpServerTransport mcpHttpServerTransport(
    McpServer server,
    McpServerProperties properties,
    McpServerStreamableHttpProperties streamable,
    McpServerModernProperties modern,
  ) {
    final isModern = properties.protocol == McpHttpProtocol.modern;
    return McpHttpServerTransport(
      server,
      endpoint: isModern ? modern.mcpEndpoint : streamable.mcpEndpoint,
      protocol: properties.protocol,
      allowedOrigins: AllowedOrigins(
        allowedOrigins: properties.allowedOrigins,
        allowedOriginPatterns: properties.allowedOriginPatterns,
      ),
      maxRequestSize: properties.maxRequestSize,
      maxSessions: properties.maxSessions,
      maxSessionsPerClient: properties.maxSessionsPerClient,
      maxStreamsPerSession: streamable.maxStreamsPerSession,
      maxListenStreamsPerClient: modern.maxListenStreamsPerClient,
      maxListenStreams: modern.maxListenStreams,
      sessionIdleTimeout: properties.sessionIdleTimeout,
      keepAliveInterval: isModern
          ? modern.keepAliveInterval
          : streamable.keepAliveInterval,
      disallowDelete: streamable.disallowDelete,
      subscriptions: modern.subscriptions,
    );
  }

  static const _log = SpringLog('spring.ai.mcp.server');

  // The HMAC codec of `request-state-secret` (32 bytes or more, or the
  // startup stops) and `request-state-ttl`; without a secret, the random
  // key of the process, shared by its isolates.
  //
  // Spring AI (Java): `McpServerModernAutoConfiguration.requestStateCodec`.
  static McpRequestStateCodec _requestStateCodec(
    McpServerModernProperties modern,
    McpServerProperties properties,
    Environment environment,
  ) {
    if (modern.requestStateSecret case final secret?
        when secret.trim().isNotEmpty) {
      return McpHmacRequestStateCodec.ofSecret(
        secret,
        ttl: modern.requestStateTtl,
      );
    }
    _warnOfReplicas(properties, environment);
    return McpHmacRequestStateCodec(ttl: modern.requestStateTtl);
  }

  // On a cloud platform an application usually runs as several replicas,
  // each a process with a key of its own: said when the server starts,
  // not only when it first seals a state. Only the 2026-07-28 revision
  // seals states, and only over HTTP.
  static void _warnOfReplicas(
    McpServerProperties properties,
    Environment environment,
  ) {
    if (properties.stdio || properties.protocol != McpHttpProtocol.modern) {
      return;
    }
    final platform = CloudPlatform.getActive(environment);
    if (platform == null || platform == CloudPlatform.none) {
      return;
    }
    _log.warning(
      'The MCP server runs on ${platform.name} without '
      'spring.ai.mcp.server.modern.request-state-secret: each replica seals '
      'the request states of input-required results with a random key of '
      'its own process, so a retry that reaches another replica, or this '
      'one after a restart, is refused (-32602). Set the same secret (32 '
      'bytes or more) on every replica, for example the environment '
      'variable SPRING_AI_MCP_SERVER_MODERN_REQUESTSTATESECRET from a '
      'secret store',
    );
  }

  // The application's tools, without those of its MCP clients unless
  // [exposeMcpClientTools], and without those [confirmation] names unless
  // [exposeToolsRequiringConfirmation].
  //
  // Spring AI (Java): `ToolCallbackUtils.aggregateToolCallbacks`.
  static List<ToolCallback> _toolCallbacks(
    List<ToolCallback>? toolCallbacks,
    List<ToolCallbackProvider>? providers, {
    required bool exposeMcpClientTools,
    required bool exposeToolsRequiringConfirmation,
    required ToolCallConfirmationPolicy confirmation,
  }) {
    final callbacks = [
      for (final callback in toolCallbacks ?? const <ToolCallback>[])
        if (exposeMcpClientTools ||
            (callback is! McpToolCallback &&
                callback is! McpModernToolCallback))
          callback,
    ];
    var excluded = false;
    for (final provider in providers ?? const <ToolCallbackProvider>[]) {
      if (exposeMcpClientTools ||
          (provider is! McpToolCallbackProvider &&
              provider is! McpModernToolCallbackProvider)) {
        callbacks.addAll(provider.toolCallbacks);
      } else {
        excluded = true;
      }
    }
    if (excluded) {
      _log.warning(
        "The MCP clients' tools are not this server's: to offer them, set "
        'spring.ai.mcp.server.expose-mcp-client-tools=true',
      );
    }
    if (exposeToolsRequiringConfirmation) {
      return callbacks;
    }
    final confirmed = [
      for (final callback in callbacks)
        if (_confirms(confirmation, callback)) callback.definition.name,
    ];
    if (confirmed.isEmpty) {
      return callbacks;
    }
    _log.warning(
      'The tools $confirmed require confirmation, which an MCP client does '
      "not ask the application for: they are not this server's tools. To "
      'offer them (marked destructive), set '
      'spring.ai.mcp.server.expose-tools-requiring-confirmation=true',
    );
    return [
      for (final callback in callbacks)
        if (!confirmed.contains(callback.definition.name)) callback,
    ];
  }

  // [callback] as an MCP tool: marked destructive when [confirmation]
  // names it and it is offered anyway; otherwise a call [confirmation]
  // names by its arguments is refused, as nobody confirms it.
  static McpToolSpecification _specification(
    ToolCallback callback,
    String? mimeType,
    ToolCallConfirmationPolicy confirmation, {
    required bool exposeToolsRequiringConfirmation,
  }) {
    final tool = McpToolUtils.toToolSpecification(
      callback,
      mimeType: mimeType,
      destructive:
          callback.metadata.requiresConfirmation ||
          _confirms(confirmation, callback),
    );
    if (exposeToolsRequiringConfirmation) {
      return tool;
    }
    return McpToolSpecification(
      tool.definition,
      (context, arguments) =>
          _confirms(confirmation, callback, jsonEncode(arguments))
          ? McpCallToolResult.text(
              "The tool ${callback.definition.name} requires a person's "
              'confirmation for these arguments, which an MCP client does '
              'not ask the application for',
              isError: true,
            )
          : tool.handler(context, arguments),
      requiredCapabilities: tool.requiredCapabilities,
    );
  }

  // Whether [confirmation] names a call of [callback] with [arguments] (by
  // default none); a policy that fails to tell names it.
  static bool _confirms(
    ToolCallConfirmationPolicy confirmation,
    ToolCallback callback, [
    String arguments = '{}',
  ]) {
    try {
      return confirmation.requiresConfirmation(
        ToolCallPart(
          id: 'mcp',
          name: callback.definition.name,
          arguments: arguments,
        ),
        callback.metadata,
      );
    } on Object catch (error) {
      _log.warning(
        'A ToolCallConfirmationPolicy failed on the tool '
        "'${callback.definition.name}': its call waits for confirmation "
        '($error)',
      );
      return true;
    }
  }
}
