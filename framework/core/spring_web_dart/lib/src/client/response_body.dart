import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/src/client/http_request.dart';
import 'package:spring_web_dart/src/http_method.dart';

/// The body of a response read into memory, up to the request's
/// `maxResponseBytes`: the one rule of every transport and of
/// `StreamedHttpResponse.read`. Not exported.
///
/// A 2xx response over the limit fails with a [DataBufferLimitException].
/// The body of any other status is cut at the limit: it only explains the
/// status.
final class ResponseBody {
  /// The body of the answer with [status] to [_request].
  ResponseBody(this._request, int status)
    : _limit = _request?.maxResponseBytes,
      _isSuccess = status >= 200 && status < 300;

  final HttpRequest? _request;
  final int? _limit;
  final bool _isSuccess;
  final _bytes = BytesBuilder(copy: false);

  /// The failure of a body that declares [contentLength] bytes, before
  /// anything is read, or `null` when it may be read. [contentLength] is
  /// the `Content-Length` of a response that is not compressed, `null` when
  /// it is not known; the answer to a `HEAD` declares a body it has not.
  DataBufferLimitException? refusal(int? contentLength) {
    final limit = _limit;
    return limit != null &&
            contentLength != null &&
            contentLength > limit &&
            _isSuccess &&
            _request?.method != HttpMethod.head
        ? _tooLarge(limit)
        : null;
  }

  /// Keeps [chunk]; `false` when the body is cut here, so that nothing
  /// more of it is read.
  bool add(List<int> chunk) {
    final limit = _limit;
    if (limit == null || _bytes.length + chunk.length <= limit) {
      _bytes.add(chunk);
      return true;
    }
    if (_isSuccess) {
      throw _tooLarge(limit);
    }
    _bytes.add(chunk.sublist(0, limit - _bytes.length));
    return false;
  }

  /// The bytes kept.
  Uint8List takeBytes() => _bytes.takeBytes();

  DataBufferLimitException _tooLarge(int limit) => DataBufferLimitException(
    'the response to $_request has more than $limit bytes',
    limit: limit,
  );
}
