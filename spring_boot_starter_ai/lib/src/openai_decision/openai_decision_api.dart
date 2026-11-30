import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's Decisions API, an HTTP service client of the group
/// `openai-decision`: the generator writes its calls. The path follows
/// the base URL, which holds the version. The answer comes with its
/// headers: the decision has no id of its own, its request's
/// `x-request-id` is it. The starter's `OpenAiDecisionModel` is built on
/// it; an application may replace it with a `@Primary` bean of its own
/// that delegates to this one (`@Qualifier('openAiDecisionApi')`).
///
/// Spring AI (Java): the OpenAI SDK's
/// `decisions().withRawResponse().create(...)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OpenAiDecisionApi {
  /// `POST /decisions`: the answers to the questions about the input.
  @PostExchange('/decisions')
  Future<ResponseEntity<OpenAiDecision>> decisions(
    @RequestBody() OpenAiDecisionRequest request,
  );
}
