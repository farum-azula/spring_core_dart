import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision_model.dart';

/// The `spring.ai.ollama.decision.*` properties: the decision model's
/// settings. Where Ollama is (`spring.ai.ollama.base-url`, `api-key`) and
/// what is pulled at startup (`spring.ai.ollama.init.*`, with
/// `init.decision.include` and `init.decision.additional-models`) are
/// shared with the chat model.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       decision: ollama
///     ollama:
///       decision:
///         model: nimble
/// ```
///
/// Spring AI (Java): `OllamaDecisionProperties`
/// (`spring.ai.ollama.decision.*`).
@ConfigurationProperties('spring.ai.ollama.decision')
class OllamaDecisionProperties {
  /// The model, one with the `decision` capability, such as `nimble`.
  /// Required: no default model (Spring AI's is `d1-omni:600m`).
  String? model;

  /// How long the model stays loaded after a request, such as `5m`.
  /// Default: none (Ollama's, `5m`).
  String? keepAlive;

  /// The decision model's default options of these properties.
  OllamaDecisionOptions toOptions() =>
      OllamaDecisionOptions(model: model, keepAlive: keepAlive);
}
