// server.request.header.forwarded.*: the headers of a trusted reverse proxy
// give the request its scheme, host, port and client address, in the one
// form the naming says; anyone else's, and the other form, are removed
// unread.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

import 'support.dart';

final class _Capture implements WebFilterChain {
  ServerHttpRequest? seen;

  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async => seen = request;
}

Future<ServerHttpRequest> _through(
  ForwardedHeaderFilter filter,
  Map<String, String> headers, {
  String from = '10.0.0.5',
  String target = 'http://app.internal:8080/api/books?q=dune',
}) async {
  final request = MockServerHttpRequest(HttpMethod.get, target)
    ..remoteAddress = from;
  headers.forEach(request.headers.add);
  final chain = _Capture();
  await filter.doFilter(request, MockServerHttpResponse(), chain);
  return chain.seen!;
}

void main() {
  final filter = ForwardedHeaderFilter(
    naming: ForwardedHeaderNaming.xForwarded,
  );
  final rfc7239 = ForwardedHeaderFilter(naming: ForwardedHeaderNaming.rfc7239);

  test(
    'debug lines: the resulting scheme and host, no header values',
    () async {
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      final before = SpringLog.level;
      SpringLog.level = SpringLogLevel.debug;
      addTearDown(() {
        stop();
        SpringLog.level = before;
      });
      await _through(filter, {
        'X-Forwarded-Proto': 'https',
        'X-Forwarded-Host': 'shop.example.com',
        'X-Forwarded-For': '203.0.113.7',
      });
      await _through(filter, {
        'X-Forwarded-For': '198.51.100.9',
      }, from: '8.8.8.8');
      final forwarded = records
          .where((r) => r.loggerName == 'spring.web.forwarded')
          .toList();
      expect(forwarded, hasLength(2));
      expect(
        forwarded.first.message,
        'Forwarded headers applied: https://shop.example.com',
      );
      expect(forwarded.last.message, contains('8.8.8.8'));
      final text = forwarded.map((r) => r.message).join('\n');
      expect(text, isNot(contains('203.0.113.7')));
      expect(text, isNot(contains('198.51.100.9')));
    },
  );

  test('X-Forwarded-*: https, the public host, the client', () async {
    final r = await _through(filter, {
      'X-Forwarded-Proto': 'https',
      'X-Forwarded-Host': 'shop.example.com',
      'X-Forwarded-For': '203.0.113.7',
    });
    expect(r.uri.toString(), 'https://shop.example.com/api/books?q=dune');
    expect(r.isSecure, isTrue);
    expect(r.remoteAddress, '203.0.113.7');
    expect(r.path, '/api/books');
    expect(r.headers['X-Forwarded-Proto'], isNull, reason: 'removed');
  });

  test('a new scheme without a port takes its own; a port is kept', () async {
    final noPort = await _through(filter, {'X-Forwarded-Proto': 'https'});
    expect(noPort.uri.port, 443);
    final port = await _through(filter, {
      'X-Forwarded-Proto': 'https',
      'X-Forwarded-Host': 'shop.example.com',
      'X-Forwarded-Port': '8443',
    });
    expect(
      port.uri.toString(),
      'https://shop.example.com:8443/api/books?q=dune',
    );
  });

  test('rfc-7239 naming reads Forwarded only', () async {
    final r = await _through(rfc7239, {
      'Forwarded': 'for="[2001:db8::7]:4711";proto=https;host=shop.example.com',
      'X-Forwarded-Proto': 'http',
      'X-Forwarded-For': '198.51.100.1',
    });
    expect(r.uri.scheme, 'https');
    expect(r.uri.host, 'shop.example.com');
    expect(r.remoteAddress, '2001:db8::7');
    expect(r.headers['X-Forwarded-For'], isNull, reason: 'removed');
    expect(r.headers['Forwarded'], isNull, reason: 'removed');
  });

  test(
    'one naming never reads the other form: a proxy that cleans only its '
    'own form leaves no way to claim through the other',
    () async {
      // The proxy writes X-Forwarded-*, a client added Forwarded.
      final spoofed = await _through(filter, {
        'Forwarded': 'for=6.6.6.6;proto=https;host=bank.example',
      });
      expect(
        spoofed.uri.toString(),
        'http://app.internal:8080/api/books?q=dune',
      );
      expect(spoofed.remoteAddress, '10.0.0.5');
      expect(spoofed.headers['Forwarded'], isNull, reason: 'removed');
      // The proxy writes Forwarded, a client added X-Forwarded-*.
      final other = await _through(rfc7239, {
        'X-Forwarded-Proto': 'https',
        'X-Forwarded-Host': 'bank.example',
        'X-Forwarded-For': '6.6.6.6',
        'X-Forwarded-Ssl': 'on',
        'X-Forwarded-Prefix': '/evil',
      });
      expect(other.uri.toString(), 'http://app.internal:8080/api/books?q=dune');
      expect(other.remoteAddress, '10.0.0.5');
      for (final name in [
        'X-Forwarded-Proto',
        'X-Forwarded-Host',
        'X-Forwarded-For',
        'X-Forwarded-Ssl',
        'X-Forwarded-Prefix',
      ]) {
        expect(other.headers[name], isNull, reason: name);
      }
    },
  );

  test(
    'X-Forwarded-Ssl: on is https when X-Forwarded-Proto is absent',
    () async {
      final ssl = await _through(filter, {'X-Forwarded-Ssl': 'on'});
      expect(ssl.uri.scheme, 'https');
      expect(ssl.isSecure, isTrue);
      final proto = await _through(filter, {
        'X-Forwarded-Ssl': 'on',
        'X-Forwarded-Proto': 'http',
      });
      expect(proto.uri.scheme, 'http');
    },
  );

  test('X-Forwarded-Prefix with use-prefix: the URI gets the prefix, the '
      'route does not', () async {
    final prefixed = ForwardedHeaderFilter(
      naming: ForwardedHeaderNaming.xForwarded,
      usePrefix: true,
    );
    final r = await _through(prefixed, {'X-Forwarded-Prefix': '/shop/'});
    expect(r.uri.toString(), 'http://app.internal:8080/shop/api/books?q=dune');
    expect(r.path, '/api/books');
    expect(r.headers['X-Forwarded-Prefix'], isNull, reason: 'removed');
    final joined = await _through(prefixed, {
      'X-Forwarded-Prefix': '/a/, /b',
    });
    expect(joined.uri.path, '/a/b/api/books');
    for (final bad in ['//evil.example', '/..', '/a b', 'shop', '/x?y']) {
      final ignored = await _through(prefixed, {'X-Forwarded-Prefix': bad});
      expect(ignored.uri.path, '/api/books', reason: bad);
    }
    // Without use-prefix the header is removed, unread.
    final unread = await _through(filter, {'X-Forwarded-Prefix': '/shop'});
    expect(unread.uri.path, '/api/books');
    expect(unread.headers['X-Forwarded-Prefix'], isNull);
    expect(
      () => ForwardedHeaderFilter(
        naming: ForwardedHeaderNaming.rfc7239,
        usePrefix: true,
      ),
      throwsArgumentError,
    );
  });

  test(
    'a client that reaches the server directly cannot claim anything',
    () async {
      final r = await _through(filter, {
        'X-Forwarded-Proto': 'https',
        'X-Forwarded-Host': 'bank.example',
        'X-Forwarded-For': '10.0.0.1',
      }, from: '203.0.113.99');
      expect(r.isSecure, isFalse);
      expect(r.uri.host, 'app.internal');
      expect(r.remoteAddress, '203.0.113.99');
      // Removed unread, as Spring's filter removes them.
      expect(r.headers['X-Forwarded-For'], isNull);
      expect(r.headers['X-Forwarded-Host'], isNull);
    },
  );

  test(
    'the client is the first address from the right that is not a '
    'trusted proxy: addresses the client wrote on the left are ignored',
    () async {
      final r = await _through(filter, {
        'X-Forwarded-For': '6.6.6.6, 198.51.100.4, 10.0.0.9',
      });
      expect(r.remoteAddress, '198.51.100.4');
    },
  );

  test(
    'values that are not a scheme, host, port or address are ignored',
    () async {
      final r = await _through(filter, {
        'X-Forwarded-Proto': 'javascript',
        'X-Forwarded-Host': 'evil.example/path',
        'X-Forwarded-Port': '99999',
        'X-Forwarded-For': 'unknown',
      });
      expect(r.uri.toString(), 'http://app.internal:8080/api/books?q=dune');
      expect(r.remoteAddress, '10.0.0.5');
      for (final host in ['a b', 'x\r\ny', '[::1', 'h:0', '']) {
        final bad = await _through(filter, {'X-Forwarded-Host': host});
        expect(bad.uri.host, 'app.internal', reason: host);
      }
    },
  );

  test('trusted proxies: ranges, single addresses, IPv6, IPv4 in IPv6', () {
    final custom = ForwardedHeaderFilter(
      naming: ForwardedHeaderNaming.xForwarded,
      trustedProxies: ['192.0.2.0/24', '2001:db8::1', '10.1.0.0/16'],
    );
    expect(custom.isTrusted('192.0.2.200'), isTrue);
    expect(custom.isTrusted('192.0.3.1'), isFalse);
    expect(custom.isTrusted('2001:db8::1'), isTrue);
    expect(custom.isTrusted('2001:db8::2'), isFalse);
    expect(custom.isTrusted('::ffff:10.1.2.3'), isTrue);
    expect(custom.isTrusted('10.2.0.1'), isFalse);
    expect(custom.isTrusted(null), isFalse);
    expect(custom.isTrusted('not an address'), isFalse);
    expect(filter.isTrusted('127.0.0.1'), isTrue);
    expect(filter.isTrusted('172.31.255.1'), isTrue);
    expect(filter.isTrusted('172.32.0.1'), isFalse);
    expect(filter.isTrusted('::1'), isTrue);
    expect(filter.isTrusted('fd12::1'), isTrue);
    expect(filter.isTrusted('8.8.8.8'), isFalse);
    for (final range in ['10.0.0.0/33', 'nope']) {
      expect(
        () => ForwardedHeaderFilter(
          naming: ForwardedHeaderNaming.xForwarded,
          trustedProxies: [range],
        ),
        throwsArgumentError,
      );
    }
  });

  test('without forwarded headers the request passes as it is', () async {
    final request = MockServerHttpRequest(HttpMethod.get, '/x');
    final chain = _Capture();
    await filter.doFilter(request, MockServerHttpResponse(), chain);
    expect(chain.seen, same(request));
  });

  group('over a real socket (the server guide behind a TLS proxy)', () {
    test('with the strategy, the session cookie is Secure behind a TLS '
        'proxy on loopback', () async {
      await webRunner([
        'server.request.header.forwarded.strategy=web-server',
      ]).runAsync((context) async {
        final client = await Client.of(context.context);
        final behindTls = await client.get(
          '/session/count',
          headers: {'X-Forwarded-Proto': 'https'},
        );
        final cookie = behindTls.headers['set-cookie']!.join();
        expect(cookie, contains('JSESSIONID='));
        expect(cookie.toLowerCase(), contains('secure'));
        final plain = await client.get('/session/count');
        expect(
          plain.headers['set-cookie']!.join().toLowerCase(),
          isNot(contains('secure')),
        );
        client.close();
      });
    });

    test('without the strategy the headers are ignored', () async {
      await webRunner().runAsync((context) async {
        expect(context.context.containsBean('forwardedHeaderFilter'), isFalse);
        final client = await Client.of(context.context);
        final r = await client.get(
          '/session/count',
          headers: {'X-Forwarded-Proto': 'https'},
        );
        expect(
          r.headers['set-cookie']!.join().toLowerCase(),
          isNot(contains('secure')),
        );
        client.close();
      });
    });

    test('a trusted list without loopback ignores a loopback peer', () async {
      await webRunner([
        'server.request.header.forwarded.strategy=framework',
        'server.request.header.forwarded.trusted-proxies=192.0.2.0/24',
      ]).runAsync((context) async {
        final client = await Client.of(context.context);
        final r = await client.get(
          '/session/count',
          headers: {'X-Forwarded-Proto': 'https'},
        );
        expect(
          r.headers['set-cookie']!.join().toLowerCase(),
          isNot(contains('secure')),
        );
        client.close();
      });
    });

    test(
      'rfc-7239 naming over a real socket: X-Forwarded-* is ignored',
      () async {
        await webRunner([
          'server.request.header.forwarded.strategy=framework',
          'server.request.header.forwarded.naming=rfc-7239',
        ]).runAsync((context) async {
          final filter = context.context.getBean<ForwardedHeaderFilter>();
          expect(filter.naming, ForwardedHeaderNaming.rfc7239);
          final client = await Client.of(context.context);
          final ignored = await client.get(
            '/session/count',
            headers: {'X-Forwarded-Proto': 'https'},
          );
          expect(
            ignored.headers['set-cookie']!.join().toLowerCase(),
            isNot(contains('secure')),
          );
          final read = await client.get(
            '/session/count',
            headers: {'Forwarded': 'proto=https'},
          );
          expect(
            read.headers['set-cookie']!.join().toLowerCase(),
            contains('secure'),
          );
          client.close();
        });
      },
    );

    test('an unknown strategy, naming or range, or use-prefix with rfc-7239, '
        'stops the start', () async {
      for (final property in [
        'server.request.header.forwarded.strategy=native',
        'server.request.header.forwarded.naming=both',
        'server.request.header.forwarded.trusted-proxies=10.0.0.0/99',
        'server.request.header.forwarded.use-prefix=true',
      ]) {
        final failure = await webRunner([
          'server.request.header.forwarded.strategy=web-server',
          'server.request.header.forwarded.naming=rfc-7239',
          property,
        ]).runAsync((context) async => context.startupFailure);
        expect(failure, isNotNull, reason: property);
      }
      // use-prefix with x-forwarded starts.
      final started = await webRunner([
        'server.request.header.forwarded.strategy=web-server',
        'server.request.header.forwarded.use-prefix=true',
      ]).runAsync((context) async => context.startupFailure);
      expect(started, isNull);
    });
  });
}
