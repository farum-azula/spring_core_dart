import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/system_one_decision_model.dart';

/// The `spring.ai.systemone.*` properties: where the System One server is,
/// its key, its timeout and how a failed call is tried again.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       decision: systemone
///     systemone:
///       api-key: ${SYSTEMONE_API_KEY}
///       decision:
///         model: jev-latest
/// ```
///
/// Spring AI (Java): `SystemOneConnectionProperties`
/// (`spring.ai.systemone.*`).
@ConfigurationProperties('spring.ai.systemone')
class SystemOneConnectionProperties {
  /// The API key, sent as `Authorization: Bearer`. Default: none: on
  /// TypeSafe's server the application then fails at startup (`No System
  /// One API key configured. Set spring.ai.systemone.api-key.`), unless a
  /// `systemOneApiKey` bean gives the key; Laya and llmman may need none.
  String? apiKey;

  /// The API root: TypeSafe's, or that of Laya, llmman or another server
  /// of the protocol. Default: `https://api.typesafe.ai`.
  String baseUrl = SystemOneDecisionModel.defaultBaseUrl;

  /// The read timeout of each attempt. Default: none
  /// (`spring.http.clients.read-timeout`).
  Duration? timeout;

  /// How a failed call is tried again.
  SystemOneRetryProperties retry = SystemOneRetryProperties();
}

/// The `spring.ai.systemone.retry.*` properties: retries of connection
/// failures, timeouts, rate limits (429) and server errors. The
/// `spring.ai.retry.*` of the other models do not apply.
///
/// Spring AI (Java): `SystemOneConnectionProperties.Retry`.
class SystemOneRetryProperties {
  /// Retries after the first attempt; 0 for none. Default: 2.
  int maxRetries = 2;

  /// The first wait, doubled on each further retry. Default: 500 ms.
  Duration initialBackoff = const Duration(milliseconds: 500);

  /// The longest single wait. Default: 5 seconds.
  Duration maxBackoff = const Duration(seconds: 5);

  /// No attempt starts once this much time has passed since the first.
  /// Default: 30 seconds.
  Duration timeout = const Duration(seconds: 30);
}

/// The `spring.ai.systemone.decision.*` properties.
///
/// Spring AI (Java): `SystemOneDecisionProperties`.
@ConfigurationProperties('spring.ai.systemone.decision')
class SystemOneDecisionProperties {
  /// The model or alias, such as `jev-latest`. Required: no default model
  /// (Spring AI's client defaults to `jev-latest`).
  String? model;

  /// The provider's name in the observations, such as `laya` or
  /// `llmman`. Default: `systemone`.
  String provider = SystemOneDecisionModel.defaultProvider;

  /// The decision model's default options of these properties.
  SystemOneDecisionOptions toOptions() =>
      SystemOneDecisionOptions(model: model);
}
