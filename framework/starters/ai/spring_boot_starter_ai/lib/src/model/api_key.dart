import 'dart:async';

import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show Environment, RestClientBuilder, StreamingClientHttpRequestInterceptor;

/// A provider's API key, asked for on each request, so it may change while
/// the application runs: a key the user entered (kept in the Keychain with
/// `SecretTemplate`), a token the application's server hands out and
/// refreshes.
///
/// A bean named after the provider replaces the key of its properties for
/// every model of that provider: `anthropicApiKey`, `openAiApiKey`,
/// `googleGenAiApiKey`, `ollamaApiKey`, `mistralAiApiKey`,
/// `deepSeekApiKey`, `systemOneApiKey`.
///
/// Declarative, a bean (here the key a user entered, kept by a service of
/// the application; with the Flutter security starter, a `SecretTemplate`
/// read does the same):
///
/// ```dart
/// @Service()
/// class UserKeys {
///   String? anthropicKey;
/// }
///
/// @Configuration()
/// class AiKeys {
///   @Bean()
///   ApiKey anthropicApiKey(UserKeys keys) =>
///       ApiKey.of(() => keys.anthropicKey);
/// }
/// ```
///
/// Programmatic, on a client builder:
///
/// ```dart
/// void sendToken(
///   RestClientBuilder builder,
///   Future<String?> Function() currentToken,
/// ) => ApiKeys.applyTo(builder, ApiKey.of(currentToken), null);
/// ```
///
/// Spring AI (Java): `ApiKey` (`getValue()`; here it may be a `Future`,
/// as a secret store reads asynchronously), `SimpleApiKey`, `NoopApiKey`.
abstract interface class ApiKey {
  /// The key [value] gives on each request (`null` or empty: none sent).
  const factory ApiKey.of(FutureOr<String?> Function() value) = _FunctionApiKey;

  /// The key now, or `null` for none.
  FutureOr<String?> value();
}

/// A key that does not change.
///
/// Spring AI (Java): `SimpleApiKey`.
final class SimpleApiKey implements ApiKey {
  /// The key [key].
  const SimpleApiKey(this.key);

  /// The key.
  final String key;

  @override
  String value() => key;
}

/// No key: a server that needs none (a local Ollama).
///
/// Spring AI (Java): `NoopApiKey`.
final class NoopApiKey implements ApiKey {
  /// No key.
  const NoopApiKey();

  @override
  String? value() => null;
}

final class _FunctionApiKey implements ApiKey {
  const _FunctionApiKey(this._value);

  final FutureOr<String?> Function() _value;

  @override
  FutureOr<String?> value() => _value();
}

/// How a provider's client sends its key.
abstract final class ApiKeys {
  /// Sends the key on [builder]'s requests in [header] (after [prefix],
  /// `Bearer ` by default): [bean]'s, asked for on each request, when the
  /// application has one; else [fromProperties], fixed, when it is set;
  /// else none.
  static void applyTo(
    RestClientBuilder builder,
    ApiKey? bean,
    String? fromProperties, {
    String header = 'authorization',
    String prefix = 'Bearer ',
  }) {
    if (bean != null) {
      builder.requestInterceptor(
        StreamingClientHttpRequestInterceptor.of((
          request,
          body,
          execution,
        ) async {
          final key = await bean.value();
          if (key != null && key.isNotEmpty) {
            request.headers.set(header, '$prefix$key');
          }
          return await execution.execute(request, body);
        }),
      );
      return;
    }
    if (fromProperties != null && fromProperties.isNotEmpty) {
      builder.defaultHeader(header, '$prefix$fromProperties');
    }
  }

  /// The key of the first of [variables] set in [environment] (such as
  /// `OPENAI_API_KEY`), only for a [baseUrl] on `https` whose host is one
  /// of the provider's own [hosts] (a host name, or `.domain` for its
  /// subdomains); `null` for any other base URL. A key meant for the
  /// provider never reaches another server (a proxy, a compatible server,
  /// a server of a test): the key of such a base URL is set by hand, in
  /// the provider's `api-key` property.
  ///
  /// Spring AI (Java): no counterpart; its providers send the key of the
  /// environment to any base URL.
  static String? fromEnvironment(
    Environment environment,
    List<String> variables, {
    required String baseUrl,
    required List<String> hosts,
  }) {
    final url = Uri.tryParse(baseUrl.trim());
    if (url == null || url.scheme != 'https') {
      return null;
    }
    final host = url.host.toLowerCase();
    final own = hosts.any(
      (name) => name.startsWith('.') ? host.endsWith(name) : host == name,
    );
    if (!own) {
      return null;
    }
    return variables
        .map(environment.getProperty)
        .where((key) => key != null && key.trim().isNotEmpty)
        .firstOrNull;
  }
}
