import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.chat.observations.*` properties: what the chat models'
/// observations log besides being measured. Each switch puts its handler
/// in the build (none is by default); the two that log prompts and
/// answers also log a warning at the start.
///
/// Spring AI (Java): `ChatObservationProperties`.
@ConfigurationProperties('spring.ai.chat.observations')
class ChatObservationProperties {
  /// Whether the answers are logged (they may be private). Default:
  /// `false`.
  bool logCompletion = false;

  /// Whether the prompts are logged (they hold what users wrote).
  /// Default: `false`.
  bool logPrompt = false;

  /// Whether the failures of the AI observations are logged at the error
  /// level. Default: `false`.
  bool includeErrorLogging = false;
}

/// The `spring.ai.vectorstore.observations.*` properties.
///
/// Spring AI (Java): `VectorStoreObservationProperties`.
@ConfigurationProperties('spring.ai.vectorstore.observations')
class VectorStoreObservationProperties {
  /// Whether the documents a search found are logged (they may be
  /// private); the switch puts the handler in the build and logs a
  /// warning at the start. Default: `false`.
  bool logQueryResponse = false;
}
