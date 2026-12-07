import 'dart:typed_data';

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The Bot API over HTTP, as an HTTP service interface of the group
/// `telegram`: the generator writes its client (RestClient calls). The
/// group's base URL is the bot's own, `<base>/bot<token>` (and `/test` in
/// Telegram's test environment), set from `spring.telegram.bot.*`.
///
/// One call for every method of the API: the typed method classes of the
/// model give the method's name and parameters, so the interface does not
/// repeat them. The answer is Telegram's whole JSON (`ok`, then `result`
/// or the refusal), read even for a 4xx: the group does not turn those
/// into exceptions.
@HttpExchange.of(accept: [MediaType.applicationJson])
abstract interface class TelegramApi {
  /// `POST <bot>/<method>` with the parameters as JSON.
  @PostExchange.of(url: '/{method}', contentType: MediaType.applicationJson)
  Future<Map<String, Object?>> call(
    @PathVariable() String method,
    @RequestBody() Map<String, Object?> parameters,
  );

  /// `POST <bot>/<method>` with the parameters as `multipart/form-data`,
  /// uploaded files among them.
  @PostExchange('/{method}')
  Future<Map<String, Object?>> upload(
    @PathVariable() String method,
    @RequestBody() MultipartBody parameters,
  );

  /// The bytes of a file: `GET <base>/file/bot<token>/<file_path>`, the
  /// whole [url] given (a file's path holds slashes).
  @GetExchange()
  Future<Uint8List> download(Uri url);
}
