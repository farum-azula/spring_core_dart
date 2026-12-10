import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's moderations (and every compatible server's), an HTTP service
/// client of the group `openai-moderation`: the generator writes its
/// calls. The path follows the base URL, which holds the version. The
/// starter's `OpenAiModerationModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('openAiModerationApi')`).
///
/// Spring AI (Java): the OpenAI SDK's `moderations().create`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OpenAiModerationApi {
  /// `POST /moderations`: the verdict on the text, with its status and
  /// headers.
  @PostExchange('/moderations')
  Future<ResponseEntity<OpenAiModerationResponse>> moderations(
    @RequestBody() OpenAiModerationRequest request,
  );
}
