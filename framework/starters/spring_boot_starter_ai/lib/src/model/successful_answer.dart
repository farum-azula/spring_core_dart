import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// A successful answer (2xx) of a model's HTTP API as its model reads it:
/// the body, and the exception of a body that does not hold what the call
/// returns.
///
/// The exception names the call, the status, the content type and the
/// size the server announced (`Content-Length`, left out when it announced
/// none), never the body: a page that answered in the server's place (a
/// proxy's, a captive portal's) or a body that repeats the prompt stays
/// out of messages and logs.
final class SuccessfulAnswer<T extends Object> {
  /// The answer of [entity] to [call].
  const SuccessfulAnswer(this.call, this.entity);

  /// What was called, as a message begins with it, such as `The OpenAI
  /// chat completion`.
  final String call;

  /// The answer.
  final ResponseEntity<T> entity;

  /// The body; a [NonTransientAiException] when there is none.
  T get body => entity.body ?? (throw lacking('a body'));

  /// The answer's media type without its parameters, in lower case (such
  /// as `application/json`); empty when it has none.
  String get mediaType =>
      (entity.headers.contentType ?? '').split(';').first.trim().toLowerCase();

  /// Whether the answer is JSON (`application/json` or a `+json` type).
  bool get isJson =>
      mediaType == 'application/json' || mediaType.endsWith('+json');

  /// Whether the answer is text (a `text/` type).
  bool get isText => mediaType.startsWith('text/');

  /// The [NonTransientAiException] of an answer without [what], such as
  /// `choices`.
  NonTransientAiException lacking(String what) {
    final length = entity.headers.contentLength;
    return NonTransientAiException(
      '$call answered ${entity.statusCode} without $what (content type '
      '[${entity.headers.contentType ?? 'none'}]'
      '${length < 0 ? '' : ', $length bytes'})',
    );
  }
}
