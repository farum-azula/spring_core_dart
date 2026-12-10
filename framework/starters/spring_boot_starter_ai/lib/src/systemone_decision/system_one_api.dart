import 'package:spring_boot_starter_ai/src/systemone/system_one_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// A server of the System One protocol (TypeSafe, Laya, llmman, Ollama),
/// an HTTP service client of the group `systemone`: the generator writes
/// its calls. The answer comes with its headers: TypeSafe names the
/// request in `x-typesafe-request-id`. The starter's
/// `SystemOneDecisionModel` is built on it; an application may replace it
/// with a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('systemOneApi')`).
///
/// Spring AI (Java): `SystemOneApi` and `SystemOneClient`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class SystemOneApi {
  /// `POST /v1/systemone`: the answers to the questions about the state.
  @PostExchange('/v1/systemone')
  Future<ResponseEntity<SystemOneResponse>> systemOne(
    @RequestBody() SystemOneRequest request,
  );

  /// `GET /v1/models`: the server's models, with the answer's status and
  /// headers.
  @GetExchange('/v1/models')
  Future<ResponseEntity<SystemOneModelList>> listModels();
}
