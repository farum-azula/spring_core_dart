import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's moderation of raw text, an HTTP service client of the
/// group `mistral-ai-moderation`: the generator writes its calls. The
/// starter's `MistralAiModerationModel` is built on it; an application
/// may replace it with a `@Primary` bean of its own that delegates to
/// this one (`@Qualifier('mistralAiModerationApi')`).
///
/// Spring AI (Java): `MistralAiModerationApi.moderate`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class MistralAiModerationApi {
  /// `POST /v1/moderations`: the verdict on the text, with its status
  /// and headers.
  @PostExchange('/v1/moderations')
  Future<ResponseEntity<MistralAiModerationResponse>> moderate(
    @RequestBody() MistralAiModerationRequest request,
  );
}
