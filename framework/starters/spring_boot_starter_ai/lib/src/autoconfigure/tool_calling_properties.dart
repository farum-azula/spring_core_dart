import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';

/// The `spring.ai.tools.*` properties: how the auto-configured
/// `ToolCallingManager` runs tools.
///
/// ```yaml
/// spring:
///   ai:
///     tools:
///       limits:
///         max-calls-per-tool-default: 10
///         max-calls-per-tool:
///           searchCatalog: 30
///       confirmation:
///         tools: [deleteFile]
/// ```
///
/// Spring AI (Java): `ToolCallingProperties`.
@ConfigurationProperties('spring.ai.tools')
class ToolCallingProperties {
  /// Whether a failing tool fails the call instead of telling the model.
  /// Default: `false`.
  bool throwExceptionOnError = false;

  /// What goes into the tools' observations.
  ToolObservationsProperties observations = ToolObservationsProperties();

  /// Where a tool the request does not list is looked for.
  ToolResolutionProperties resolution = ToolResolutionProperties();

  /// How often tools may be called in a turn.
  ToolLimitsProperties limits = ToolLimitsProperties();

  /// Which calls wait for a person's confirmation.
  ToolConfirmationProperties confirmation = ToolConfirmationProperties();
}

/// The `spring.ai.tools.observations.*` properties.
class ToolObservationsProperties {
  /// Whether a tool call's arguments and result are in its observation's
  /// high-cardinality keys (they may be private); a warning says so at the
  /// start. Default: `false`.
  bool includeContent = false;
}

/// The `spring.ai.tools.resolution.*` properties.
class ToolResolutionProperties {
  /// The fallback to the tool beans for a tool the request does not list.
  ToolResolutionFallbackProperties fallback =
      ToolResolutionFallbackProperties();
}

/// The `spring.ai.tools.resolution.fallback.*` properties.
class ToolResolutionFallbackProperties {
  /// Whether a model may call a tool bean the request does not list (it
  /// must not reach tools it was not given). Default: `false`.
  bool enabled = false;
}

/// The `spring.ai.tools.limits.*` properties; `-1` is unlimited.
class ToolLimitsProperties {
  /// Calls of one tool in a turn. Default: 40.
  int maxCallsPerToolDefault = DefaultToolCallingManager.defaultMaxCallsPerTool;

  /// Calls of the tools named in a turn (`-1`: no limit of its own).
  Map<String, int> maxCallsPerTool = {};

  /// Tools without a limit of their own (their calls still count in the
  /// total).
  List<String> excludedTools = [];

  /// Calls of all tools in a turn. Default: 150.
  int maxTotalToolCalls = DefaultToolCallingManager.defaultMaxTotalToolCalls;

  /// What happens at a limit: `throw` (the loop ends with an answer
  /// saying so) or `return-error-response` (the model is told; a model
  /// that calls a tool again over a limit it was told of ends the loop as
  /// with `throw`, where Spring AI's loop has no such ceiling). Default:
  /// `throw`.
  ToolCallLimitBehavior onLimitExceeded = ToolCallLimitBehavior.throw_;
}

/// The `spring.ai.tools.confirmation.*` properties.
class ToolConfirmationProperties {
  /// Whether calls of tools marked `requiresConfirmation` wait for a
  /// person's confirmation. Turn it off only where nobody can confirm
  /// (tests, batch jobs); a warning says so at the start. Default: `true`.
  bool enabled = true;

  /// Tools whose calls wait for confirmation whatever their metadata says
  /// (tools you do not own). Default: none.
  List<String> tools = [];
}
