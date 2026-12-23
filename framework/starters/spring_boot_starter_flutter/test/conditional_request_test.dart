// Asking again for a kept file: with the validators of the copy, and in a
// browser, where a host may refuse the preflight they need, once more
// without them. `flutter test --platform chrome` runs it in one.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/files/conditional_request.dart';

// Gives its file to any page, and refuses what needs a preflight.
final class _StaticHost implements UrlFetcher {
  String file = 'v1';
  final asked = <bool>[];

  @override
  Future<UrlAnswer> fetch(UrlRequest request) async {
    final validators = request.headers.containsKey('If-None-Match');
    asked.add(validators);
    if (validators) {
      throw Exception('Failed to fetch');
    }
    return UrlAnswer(
      status: 200,
      headers: {'ETag': '"$file"', 'Content-Type': 'text/plain'},
      bytes: utf8.encode(file),
    );
  }
}

void main() {
  const validators = {'If-None-Match': '"v1"'};

  test('a refused request is sent once more without the validators', () async {
    final sent = <Map<String, String>>[];
    final answer = await askWithValidators(validators, (headers) async {
      sent.add(headers);
      return headers.isEmpty ? 'the file' : throw Exception('refused');
    }, preflight: true);
    expect(answer, 'the file');
    expect(sent, [validators, isEmpty]);
  });

  test('an answer, an answer over the limit, no validators and no '
      'preflight: asked once', () async {
    var asked = 0;
    Future<String> fails(Map<String, String> _) async {
      asked++;
      throw Exception('no network');
    }

    await expectLater(
      askWithValidators(const {}, fails, preflight: true),
      throwsException,
    );
    await expectLater(
      askWithValidators(validators, fails, preflight: false),
      throwsException,
    );
    expect(asked, 2);
    await expectLater(
      askWithValidators<String>(validators, (_) async {
        asked++;
        throw const DataBufferLimitException('too large', limit: 1);
      }, preflight: true),
      throwsA(isA<DataBufferLimitException>()),
    );
    final answer = await askWithValidators(validators, (_) async {
      asked++;
      return '304';
    }, preflight: true);
    expect(answer, '304');
    expect(asked, 4);
  });

  test('a changed file of a host without preflights reaches a kept copy in a '
      'browser', () async {
    final host = _StaticHost();
    final cache = ResourceCache(store: InMemoryCacheStore(), fetcher: host);
    final resource = cache.resource(Uri.parse('https://cdn.test/note.txt'));
    expect(await resource.readAsString(), 'v1');
    host.file = 'v2';
    await resource.refresh();
    expect(await resource.readAsString(), 'v2');
    expect(host.asked, [false, true, false]);
  }, skip: !kIsWeb);
}
