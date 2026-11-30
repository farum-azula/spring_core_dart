import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';

/// The `spring.ai.chat.client.*` properties.
///
/// Spring AI (Java): `ChatClientBuilderProperties`.
@ConfigurationProperties('spring.ai.chat.client')
class ChatClientProperties {
  /// Whether the `ChatClientBuilder` bean is made. Default: `true`.
  bool enabled = true;

  /// What the clients' observations log.
  ChatClientObservationsProperties observations =
      ChatClientObservationsProperties();

  /// The tool loop of the clients.
  ChatClientToolCallingProperties toolCalling =
      ChatClientToolCallingProperties();
}

/// The `spring.ai.chat.client.observations.*` properties: each switch
/// puts its handler in the build (none is by default) and logs a warning
/// at the start.
///
/// Spring AI (Java): `ChatClientBuilderProperties.Observations`.
class ChatClientObservationsProperties {
  /// Whether the prompts of the calls are logged (they hold what users
  /// wrote). Default: `false`.
  bool logPrompt = false;

  /// Whether the answers of the calls are logged (they may be private).
  /// Default: `false`.
  bool logCompletion = false;
}

/// The `spring.ai.chat.client.tool-calling.*` properties.
class ChatClientToolCallingProperties {
  /// Whether a client runs tools itself (a `ToolCallingAdvisor` of its
  /// own when it has none). Default: `true`.
  bool enabled = true;

  /// The tool loop's place among the advisors. Default:
  /// `Ordered.highestPrecedence + 300`.
  int advisorOrder = ToolCallingAdvisor.defaultOrder;
}
