import 'package:spring_boot_starter_ai/src/ollama/ollama_models_api.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Ollama's decisions on the System One protocol, an HTTP service client
/// of the group `ollama-decision` (with the calls that manage the
/// models): the generator writes its calls. The answer comes with its
/// headers. The starter's `OllamaDecisionModel` is built on it; an
/// application may replace it with a `@Primary` bean of its own that
/// delegates to this one (`@Qualifier('ollamaDecisionApi')`).
///
/// Spring AI (Java): `SystemOneClient.systemOne` (pointed at Ollama, with
/// a placeholder key) and `OllamaApi` for the models.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OllamaDecisionApi implements OllamaModelsApi {
  /// `POST /v1/systemone`: the answers to the questions about the state.
  @PostExchange('/v1/systemone')
  Future<ResponseEntity<SystemOneResponse>> systemOne(
    @RequestBody() SystemOneRequest request,
  );
}
