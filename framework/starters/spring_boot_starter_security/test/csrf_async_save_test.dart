// A token created while a request is handled is saved before the filter
// returns, also by a repository that saves asynchronously (a database): a
// function may stop its instance once the response is out, and a save that
// nobody waits for is lost.
import 'dart:async';

import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

import 'chain_support.dart';

final class SlowRepository implements CsrfTokenRepository {
  CsrfToken? stored;
  Exception? failWith;
  bool finished = false;

  @override
  CsrfToken generateToken(ServerHttpRequest request) =>
      const CsrfToken('X-CSRF-TOKEN', '_csrf', 'generated');

  @override
  Future<void> saveToken(
    CsrfToken? token,
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (failWith case final error?) {
      throw error;
    }
    stored = token;
    finished = true;
  }

  @override
  Future<CsrfToken?> loadToken(ServerHttpRequest request) async => stored;
}

final class ReadsToken implements WebFilterChain {
  ReadsToken({this.fail = false});

  final bool fail;
  String? shown;

  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    shown = csrfTokenOf(request)!.token;
    if (fail) {
      throw StateError('the page failed');
    }
    await response.close();
  }
}

void main() {
  Future<(MockServerHttpRequest, MockServerHttpResponse)> post() =>
      exchange(newSessions(), method: HttpMethod.post, path: '/pay');

  Future<(MockServerHttpRequest, MockServerHttpResponse)> get() =>
      exchange(newSessions(), path: '/form');

  test('the token a page reads is saved before the filter returns', () async {
    final repository = SlowRepository();
    final filter = CsrfFilter(repository);
    final (request, response) = await get();
    final page = ReadsToken();
    await filter.doFilter(request, response, page);
    expect(page.shown, isNotNull);
    expect(repository.finished, isTrue);
    expect(repository.stored?.token, 'generated');
  });

  test('the token made for a refused request is saved before the 403 is '
      'done', () async {
    final repository = SlowRepository();
    final filter = CsrfFilter(repository);
    final (request, response) = await post();
    await filter.doFilter(request, response, Application());
    expect(response.statusCode, 403);
    expect(repository.finished, isTrue);
  });

  test('a request that reads no token saves nothing', () async {
    final repository = SlowRepository();
    final filter = CsrfFilter(repository);
    final (request, response) = await get();
    final app = Application();
    await filter.doFilter(request, response, app);
    expect(app.reached, isTrue);
    expect(repository.finished, isFalse);
  });

  test('a failing save fails the filter, not a later unhandled '
      'error', () async {
    final repository = SlowRepository()..failWith = Exception('no database');
    final filter = CsrfFilter(repository);
    final (request, response) = await get();
    await expectLater(
      filter.doFilter(request, response, ReadsToken()),
      throwsA(isA<Exception>()),
    );
  });

  test('the failure of the request is not hidden by the save', () async {
    final repository = SlowRepository()..failWith = Exception('no database');
    final filter = CsrfFilter(repository);
    final (request, response) = await get();
    await expectLater(
      filter.doFilter(request, response, ReadsToken(fail: true)),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'the page failed',
        ),
      ),
    );
  });

  test('a failed request still waits for the save', () async {
    final repository = SlowRepository();
    final filter = CsrfFilter(repository);
    final (request, response) = await get();
    await expectLater(
      filter.doFilter(request, response, ReadsToken(fail: true)),
      throwsA(isA<StateError>()),
    );
    expect(repository.finished, isTrue);
  });
}
