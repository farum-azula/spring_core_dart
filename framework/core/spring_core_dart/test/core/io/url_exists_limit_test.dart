// `UrlResource.existsAsync` with a size limit: a file over it is there.
import 'dart:typed_data';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

// Refuses HEAD, and reads a GET's body up to the request's limit.
final class _Server implements UrlFetcher {
  const _Server();

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    if (request.method == 'HEAD') {
      return UrlAnswer(status: 405);
    }
    final bytes = await request.readBody(Stream.value(Uint8List(5000)));
    return UrlAnswer(status: 200, bytes: bytes);
  }
}

void main() {
  test(
    'a file over the limit exists, though the server refuses HEAD',
    () async {
      final resource = UrlResource(
        Uri.parse('https://cdn.example.com/shop.glb'),
        fetcher: const _Server(),
        maxBytes: 1000,
      );
      final exists = await resource.existsAsync();
      expect(exists, isTrue);
    },
  );
}
