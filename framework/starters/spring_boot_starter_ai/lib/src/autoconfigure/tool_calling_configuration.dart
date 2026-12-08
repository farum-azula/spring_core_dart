import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/tool_calling_properties.dart';
import 'package:spring_boot_starter_ai/src/mcp/client/mcp_tool_callbacks.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_observation.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_execution_exception.dart';

/// The tools' beans: the resolver of the tool beans, the processor of
/// failures and the `ToolCallingManager`, set from `spring.ai.tools.*`;
/// each replaced by an application's own. The manager's tool calls are
/// observed in the context's `ObservationRegistry`, their arguments and
/// results only with `spring.ai.tools.observations.include-content`.
///
/// Spring AI (Java): `ToolCallingAutoConfiguration`.
@Configuration()
class ToolCallingConfiguration {
  static const _log = SpringLog('spring.ai.tools');

  /// The tools of every `ToolCallback` and `ToolCallbackProvider` bean, by
  /// name (for `resolution.fallback`), but those of the MCP servers the
  /// application is a client of: a model would otherwise call any tool of
  /// any of them by its name.
  @Bean()
  @ConditionalOnMissingBean()
  ToolCallbackResolver toolCallbackResolver(
    List<ToolCallback>? tools,
    List<ToolCallbackProvider>? providers,
  ) => DelegatingToolCallbackResolver([
    StaticToolCallbackResolver([
      ...?tools,
      for (final provider in providers ?? const <ToolCallbackProvider>[])
        if (provider is! McpToolCallbackProvider &&
            provider is! McpModernToolCallbackProvider)
          ...provider.toolCallbacks,
    ]),
  ]);

  /// Failures told to the model, unless `throw-exception-on-error`.
  @Bean()
  @ConditionalOnMissingBean()
  ToolExecutionExceptionProcessor toolExecutionExceptionProcessor(
    ToolCallingProperties properties,
  ) => DefaultToolExecutionExceptionProcessor(
    alwaysThrow: properties.throwExceptionOnError,
  );

  /// The arguments and results of the tool calls in their observations
  /// (a warning says so).
  @Bean()
  @ConditionalOnMissingBean()
  @ConditionalOnProperty(
    'spring.ai.tools.observations.include-content',
    havingValue: 'true',
  )
  ToolCallingContentObservationFilter toolCallingContentObservationFilter() {
    _log.warning(
      'You have enabled the inclusion of the tool call arguments and result '
      'in the observations, with the risk of exposing sensitive or private '
      'information. Please, be careful!',
    );
    return const ToolCallingContentObservationFilter();
  }

  /// The manager of every client's tool loop.
  @Bean()
  @ConditionalOnMissingBean()
  ToolCallingManager toolCallingManager(
    ToolCallbackResolver resolver,
    ToolExecutionExceptionProcessor exceptionProcessor,
    ToolCallingProperties properties,
    List<ToolCallConfirmationPolicy>? policies,
    ObservationRegistry? observationRegistry,
    ToolCallingObservationConvention? observationConvention,
    ToolCallingContentObservationFilter? contentObservationFilter,
  ) {
    final limits = properties.limits;
    int? limit(int value) => value == -1 ? null : value;
    if (!properties.confirmation.enabled) {
      _log.warning(
        'Tool call confirmation is disabled '
        '(spring.ai.tools.confirmation.enabled=false): tools marked '
        'requiresConfirmation run as soon as the model calls them, without '
        "a person's confirmation.",
      );
    }
    return DefaultToolCallingManager(
      resolver: resolver,
      resolutionFallbackEnabled: properties.resolution.fallback.enabled,
      exceptionProcessor: exceptionProcessor,
      maxCallsPerToolDefault: limit(limits.maxCallsPerToolDefault),
      maxCallsPerTool: {
        for (final MapEntry(:key, :value) in limits.maxCallsPerTool.entries)
          if (value != -1) key: value,
      },
      excludedTools: {
        ...limits.excludedTools,
        for (final MapEntry(:key, :value) in limits.maxCallsPerTool.entries)
          if (value == -1) key,
      },
      maxTotalToolCalls: limit(limits.maxTotalToolCalls),
      onLimitExceeded: limits.onLimitExceeded,
      confirmationPolicy: confirmationPolicy(
        properties.confirmation,
        policies ?? const [],
      ),
      observationRegistry: observationRegistry ?? ObservationRegistry.noop,
      observationConvention:
          observationConvention ??
          const DefaultToolCallingObservationConvention(),
      observationFilter: contentObservationFilter,
    );
  }

  /// The flag (unless switched off), the tools named and every policy
  /// bean: a call waits when any of them says so. The chat loop's manager
  /// and the MCP server (which does not offer what it names) assemble the
  /// same.
  static ToolCallConfirmationPolicy confirmationPolicy(
    ToolConfirmationProperties confirmation,
    List<ToolCallConfirmationPolicy> beans,
  ) {
    var policy = confirmation.enabled
        ? ToolCallConfirmationPolicy.fromToolMetadata
        : ToolCallConfirmationPolicy.none;
    if (confirmation.tools.isNotEmpty) {
      policy = policy.or(
        ToolCallConfirmationPolicy.forTools(confirmation.tools),
      );
    }
    for (final bean in beans) {
      policy = policy.or(bean);
    }
    return policy;
  }
}
