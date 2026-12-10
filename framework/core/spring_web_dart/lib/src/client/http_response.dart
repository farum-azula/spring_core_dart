import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_web_dart/src/client/http_request.dart';
import 'package:spring_web_dart/src/client/response_status.dart';
import 'package:spring_web_dart/src/http_headers.dart';
import 'package:spring_web_dart/src/http_status.dart';
import 'package:spring_web_dart/src/media_type.dart';

/// A complete HTTP response received by a client: the status code, the
/// headers and the whole body in memory.
///
/// `HttpTransport.send` returns it. A transport only reports what the
/// server answered: a `404` or a `500` is an ordinary response here, not
/// an error. Deciding what a status means is left to the caller.
/// `RestClient`, for example, turns a 4xx or 5xx response into a
/// `RestClientResponseException` (its status handlers decide). Most
/// applications meet this type only in a `ClientHttpRequestInterceptor`
/// or a transport decorator.
///
/// ```dart
/// // `transport` is the application's `HttpTransport` bean.
/// final response = await transport.send(request);
/// if (response.isSuccess) {
///   // Data: bytes that are not valid UTF-8 throw, they are not replaced.
///   final text = HttpResponse.decodeBody(
///     response.bodyBytes,
///     response.headers.contentType,
///   );
///   final book = jsonDecode(text) as Map<String, Object?>;
/// } else if (response.statusCode == HttpStatus.notFound) {
///   // No such book: not an error for this caller.
/// }
/// ```
///
/// Spring (Java): `ClientHttpResponse`, whose body is a stream to read:
/// ```java
/// ClientHttpResponse response = request.execute();
/// response.getStatusCode(); response.getHeaders(); response.getBody();
/// ```
final class HttpResponse {
  /// A response with [statusCode], [headers] and [body] bytes, answering
  /// [request] when it is known. Transports and test doubles create it.
  ///
  /// Throws an [ArgumentError] unless [statusCode] has three digits
  /// (100–999), as Spring's `HttpStatusCode.valueOf` requires, or is 0:
  /// the opaque response a browser gives for a redirect it was told not
  /// to follow.
  HttpResponse(
    int statusCode, {
    HttpHeaders? headers,
    List<int> body = const [],
    this.request,
  }) : statusCode = clientResponseStatus(statusCode),
       headers = headers ?? HttpHeaders(),
       _body = body is Uint8List ? body : Uint8List.fromList(body);

  /// The status code. It is an `int`, so it compares with `200` or
  /// [HttpStatus.ok], and it adds checks such as `is2xxSuccessful` and
  /// `is4xxClientError`.
  final HttpStatusCode statusCode;

  /// The response headers, with every value the server sent.
  final HttpHeaders headers;

  /// The request this response answers, or `null` when the creator did
  /// not pass it. Error messages use it to name the call.
  final HttpRequest? request;

  final Uint8List _body;

  /// The body bytes as received; empty when the response has no body.
  Uint8List get bodyBytes => _body;

  /// The body as text for people (a log line, the message of an error),
  /// decoded again on every read.
  ///
  /// The encoding is the `charset` of the `Content-Type` header, quoted or
  /// not, when Dart knows it (UTF-8, ISO-8859-1, US-ASCII and their
  /// aliases). Without a charset, or with one Dart does not know, the body
  /// is read as UTF-8. Malformed bytes become replacement characters
  /// instead of throwing, so there is always a text to show. Data (JSON,
  /// text the application keeps) is read with [decodeBody], which refuses
  /// them, or with the converters of a `RestClient`.
  String get bodyText =>
      decodeBody(_body, headers.contentType, allowMalformed: true);

  /// Decodes [bytes] with the `charset` of [contentType], by the same
  /// rules as [bodyText], as data: bytes that are not valid in that
  /// charset (a body in ISO-8859-1 or Windows-1252 sent without a charset,
  /// a body cut in the middle of a character) throw a [FormatException]
  /// naming the charset, the size and the place, never the text. Replaced
  /// instead, `{"name":"café"}` written in ISO-8859-1 would read as
  /// `caf�` without a word. With [allowMalformed] they become replacement
  /// characters, as for [bodyText].
  ///
  /// For code that has the bytes and the header but no [HttpResponse],
  /// such as a converter or a decoder of streamed bodies. A `contentType`
  /// that cannot be parsed counts as no charset.
  static String decodeBody(
    List<int> bytes,
    String? contentType, {
    bool allowMalformed = false,
  }) {
    Encoding? encoding;
    if (contentType != null) {
      try {
        encoding = MediaType.parse(contentType).charset;
      } on ArgumentError {
        encoding = null;
      }
    }
    if (allowMalformed) {
      return switch (encoding) {
        AsciiCodec() => const AsciiDecoder(allowInvalid: true).convert(bytes),
        Latin1Codec() => const Latin1Decoder(allowInvalid: true).convert(
          bytes,
        ),
        final Encoding other when other is! Utf8Codec => other.decode(bytes),
        _ => utf8.decode(bytes, allowMalformed: true),
      };
    }
    // Dart's codecs refuse malformed bytes unless told otherwise.
    final codec = encoding ?? utf8;
    try {
      return codec.decode(bytes);
    } on FormatException catch (error) {
      throw FormatException(
        'The body is not valid ${codec.name.toUpperCase()} '
        '(${bytes.length} bytes${_readAs(contentType, encoding)}): '
        '${error.message}',
        null,
        error.offset,
      );
    }
  }

  // The charset of [contentType] that Dart does not know, read as UTF-8
  // in its place, for the message of a body that is not UTF-8 either.
  static String _readAs(String? contentType, Encoding? encoding) {
    if (contentType == null || encoding != null) {
      return '';
    }
    try {
      return switch (MediaType.parse(contentType).getParameter('charset')) {
        final charset? => '; its charset, $charset, is read as UTF-8',
        null => '',
      };
    } on ArgumentError {
      return '';
    }
  }

  /// Whether the status is 2xx. A redirect that was not followed (`3xx`,
  /// or 0 in a browser) is not a success.
  bool get isSuccess => statusCode.is2xxSuccessful;

  @override
  String toString() =>
      'HttpResponse($statusCode${_phrase(statusCode)}'
      '${request == null ? '' : ' for $request'})';

  static String _phrase(int code) => switch (HttpStatus.resolve(code)) {
    final status? => ' ${status.reasonPhrase}',
    null => '',
  };
}
