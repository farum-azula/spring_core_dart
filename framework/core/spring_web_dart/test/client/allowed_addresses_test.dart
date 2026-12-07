import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:test/test.dart';

IpAddress _ip(String text) => IpAddress.parse(text);

Matcher _denied(String reason) => throwsA(
  isA<FilteredHostException>()
      .having((error) => error.reason, 'reason', contains(reason))
      .having((error) => error.isRetryable, 'isRetryable', isFalse),
);

void main() {
  group('IpAddress', () {
    test('reads IPv4 strictly and IPv6 in every form', () {
      expect(_ip('10.0.0.5').bytes, [10, 0, 0, 5]);
      expect(_ip('[::1]').toString(), '::1');
      expect(_ip('fe80::1%en0').toString(), 'fe80::1');
      expect(_ip('2001:DB8:0:0:0:0:0:7').toString(), '2001:db8::7');
      for (final notALiteral in [
        'api.neon.books',
        '0x7f.1',
        '0177.0.0.1',
        '127.1',
        '256.0.0.1',
        '',
      ]) {
        expect(IpAddress.tryParse(notALiteral), isNull, reason: notALiteral);
      }
    });

    test('an IPv6 address carrying an IPv4 one is that IPv4 address', () {
      expect(_ip('::ffff:127.0.0.1').embeddedIPv4, _ip('127.0.0.1'));
      expect(_ip('64:ff9b::a9fe:a9fe').embeddedIPv4, _ip('169.254.169.254'));
      expect(_ip('2002:0a00:0001::').embeddedIPv4, _ip('10.0.0.1'));
      expect(_ip('::1').embeddedIPv4, isNull);
      expect(_ip('2001:db8::1').embeddedIPv4, isNull);
    });

    test('CIDR blocks of IPv4 and IPv6', () {
      final private = IpAddressRange.parse('172.16.0.0/12');
      expect(private.contains(_ip('172.31.255.1')), isTrue);
      expect(private.contains(_ip('172.32.0.1')), isFalse);
      expect(private.contains(_ip('::ffff:172.20.0.1')), isTrue);
      final ula = IpAddressRange.parse('fd00::/8');
      expect(ula.contains(_ip('fd12::1')), isTrue);
      expect(ula.contains(_ip('fe80::1')), isFalse);
      expect(private.covers(IpAddressRange.parse('172.16.4.0/24')), isTrue);
      expect(private.covers(IpAddressRange.parse('0.0.0.0/0')), isFalse);
      expect(() => IpAddressRange.parse('10.0.0.0/33'), throwsFormatException);
    });
  });

  group('InetAddressFilter, as Spring Boot 4.1', () {
    test('factories and combinators', () {
      final filter = InetAddressFilter.of([
        '192.168.0.0/24',
      ]).andNot(InetAddressFilter.of(['192.168.0.1']));
      expect(filter.matches(_ip('192.168.0.7')), isTrue);
      expect(filter.matches(_ip('192.168.0.1')), isFalse);
      expect(
        InetAddressFilter.externalAddresses.matches(_ip('8.8.8.8')),
        isTrue,
      );
      expect(
        InetAddressFilter.externalAddresses.matches(_ip('10.0.0.1')),
        isFalse,
      );
      expect(InetAddressFilter.internalAddresses.matches(_ip('::1')), isTrue);
      expect(InetAddressFilter.multicast.matches(_ip('224.0.0.1')), isTrue);
      expect(InetAddressFilter.routable.matches(_ip('0.0.0.0')), isFalse);
      expect(InetAddressFilter.none.negate().matches(_ip('1.1.1.1')), isTrue);
      expect(
        InetAddressFilter.adapt((a) => a.isV4)
            .or(InetAddressFilter.none)
            .matches(_ip('::2')),
        isFalse,
      );
    });
  });

  group('AllowedAddresses: the host of the URL', () {
    final allowed = AllowedAddresses([
      'api.neon.books',
      '*.cdn.neon.books',
      'https://auth.neon.books/realms/shop',
      '203.0.113.7',
      '198.51.100.0/24',
    ]);

    test('host names on the list, in any case, a trailing dot ignored', () {
      allowed
        ..checkUrl(Uri.parse('https://API.neon.books./books'))
        ..checkUrl(Uri.parse('https://eu.cdn.neon.books/a.png'))
        ..checkUrl(Uri.parse('https://auth.neon.books/token'));
      expect(
        () => allowed.checkUrl(Uri.parse('https://cdn.neon.books/')),
        _denied('not on the allow list'),
      );
      expect(
        () => allowed.checkUrl(Uri.parse('https://evil.example/')),
        _denied('not on the allow list'),
      );
    });

    test('a relative URL (the page in a browser) passes', () {
      allowed.checkUrl(Uri.parse('/api/books'));
    });

    test('address literals by address and block', () {
      allowed
        ..checkUrl(Uri.parse('http://203.0.113.7/'))
        ..checkUrl(Uri.parse('http://198.51.100.20:8080/'));
      expect(
        () => allowed.checkUrl(Uri.parse('http://8.8.8.8/')),
        _denied('not on the allow list'),
      );
    });

    test('loopback and private literals are denied until listed', () {
      final none = AllowedAddresses(['*']);
      for (final url in [
        'http://127.0.0.1/',
        'http://[::1]/',
        'http://10.1.2.3/',
        'http://192.168.1.1/',
        'http://[fd00::1]/',
        'http://[::ffff:127.0.0.1]/',
        'http://0.0.0.0/',
      ]) {
        expect(
          () => none.checkUrl(Uri.parse(url)),
          _denied('which is denied unless'),
          reason: url,
        );
      }
      AllowedAddresses(['10.0.0.0/8', '::1', '127.0.0.1'])
        ..checkUrl(Uri.parse('http://10.1.2.3/'))
        ..checkUrl(Uri.parse('http://[::1]:8080/'))
        ..checkUrl(Uri.parse('http://[::ffff:127.0.0.1]/'));
    });

    test('a block wider than the restricted one opens nothing in it', () {
      final wide = AllowedAddresses(['0.0.0.0/0', '::/0'])
        ..checkUrl(Uri.parse('http://8.8.8.8/'));
      expect(
        () => wide.checkUrl(Uri.parse('http://10.0.0.1/')),
        _denied('private'),
      );
      expect(
        () => wide.checkUrl(Uri.parse('http://[fe80::1]/')),
        _denied('link-local'),
      );
    });

    test('cloud metadata is denied unless its own address is listed', () {
      for (final entries in [
        ['*'],
        ['169.254.0.0/16'],
        ['0.0.0.0/0'],
        ['fd00::/8'],
      ]) {
        final list = AllowedAddresses(entries);
        expect(
          () => list.checkUrl(Uri.parse('http://169.254.169.254/latest')),
          _denied('cloud metadata'),
          reason: '$entries',
        );
        expect(
          () => list.checkUrl(Uri.parse('http://[fd00:ec2::254]/')),
          _denied('cloud metadata'),
          reason: '$entries',
        );
      }
      AllowedAddresses([
        '169.254.169.254',
      ]).checkUrl(Uri.parse('http://169.254.169.254/latest'));
      // The link-local block opens the rest of it.
      AllowedAddresses([
        '169.254.0.0/16',
      ]).checkUrl(Uri.parse('http://169.254.1.1/'));
    });

    test('the message names the remedy', () {
      final list = AllowedAddresses.none(
        remedy: 'add it to spring.http.clients.allowed-addresses',
      );
      expect(
        () => list.checkUrl(Uri.parse('https://api.neon.books/')),
        throwsA(
          isA<FilteredHostException>().having(
            (error) => error.message,
            'message',
            'Outgoing call to "api.neon.books" denied: the host is not on '
                'the allow list; add it to '
                'spring.http.clients.allowed-addresses',
          ),
        ),
      );
    });

    test('entries that are no host, address or block are refused', () {
      for (final entry in [
        '',
        'a/b',
        'a*.b',
        '1.2.3.4/40',
        'api.neon.books:',
        'api.neon.books:0',
        'api.neon.books:65536',
        'api.neon.books:http',
        '*:443',
        '10.0.0.0/8:80',
        '[2001:db8::7',
        '[api.neon.books]:80',
        '[2001:db8::7]x',
        'https://api.neon.books:99999',
        'https://api.neon.books:65536/v1',
      ]) {
        expect(
          () => AllowedAddresses([entry]),
          throwsArgumentError,
          reason: entry,
        );
      }
    });
  });

  group('AllowedAddresses: ports', () {
    final allowed = AllowedAddresses([
      'localhost:11434',
      'api.neon.books',
      'books.test:8443',
      '*.cdn.neon.books:443',
      '203.0.113.7:8080',
      '[2001:db8::7]:9000',
      'http://catalog.test:8081/v1',
      'https://auth.neon.books/realms/shop',
    ]);

    test('an entry with a port opens that port, one without every port, '
        "a URL its own (the scheme's when it writes none)", () {
      allowed
        ..checkUrl(Uri.parse('http://localhost:11434/api/chat'))
        ..checkUrl(Uri.parse('https://api.neon.books:9443/books'))
        ..checkUrl(Uri.parse('https://books.test:8443/'))
        ..checkUrl(Uri.parse('https://eu.cdn.neon.books/a.png'))
        ..checkUrl(Uri.parse('http://203.0.113.7:8080/'))
        ..checkUrl(Uri.parse('http://[2001:db8::7]:9000/'))
        ..checkUrl(Uri.parse('http://catalog.test:8081/other'))
        ..checkUrl(Uri.parse('https://auth.neon.books/token'));
      for (final url in [
        'http://localhost:8080/admin',
        'https://books.test/',
        'https://eu.cdn.neon.books:8443/a.png',
        'http://203.0.113.7/',
        'http://[2001:db8::7]/',
        'http://catalog.test:8082/',
        'http://auth.neon.books/token',
      ]) {
        expect(
          () => allowed.checkUrl(Uri.parse(url)),
          throwsA(isA<FilteredHostException>()),
          reason: url,
        );
      }
      expect(
        () => allowed.checkUrl(Uri.parse('http://localhost:8080/')),
        _denied('the host is on the allow list, but not on port 8080'),
      );
      expect(allowed.allowsHostName('books.test', port: 8443), isTrue);
      expect(allowed.allowsHostName('books.test', port: 443), isFalse);
      expect(allowed.allowsHostName('api.neon.books', port: 1), isTrue);
      expect(allowed.allowsHostName('books.test'), isTrue);
      expect(allowed.allowsHostName('other.test'), isFalse);
      expect('$allowed', contains('localhost:11434'));
      expect('$allowed', contains('[2001:db8::7]:9000'));
    });

    test('ws and wss are on the ports of http and https: 80 and 443', () {
      final list =
          AllowedAddresses([
              'chat.neon.books:443',
              'feed.neon.books:80',
              'wss://live.neon.books/socket',
            ])
            ..checkUrl(Uri.parse('wss://chat.neon.books/socket'))
            ..checkUrl(Uri.parse('ws://feed.neon.books/socket'))
            ..checkUrl(Uri.parse('https://live.neon.books/'));
      expect(
        () => list.checkUrl(Uri.parse('ws://chat.neon.books/socket')),
        _denied('the host is on the allow list, but not on port 80'),
      );
      expect(
        () => list.checkUrl(Uri.parse('http://live.neon.books/')),
        _denied('not on port 80'),
      );
      expect('$list', contains('live.neon.books:443'));
    });

    test('a URL on port 0 allows nothing: a base URL that names the '
        "application's own server.port=0", () {
      final list = AllowedAddresses([
        'http://localhost:0/supplier',
        'https://api.neon.books:0',
      ]);
      for (final url in [
        'http://localhost/supplier',
        'http://localhost:8080/supplier',
        'https://api.neon.books/',
      ]) {
        expect(
          () => list.checkUrl(Uri.parse(url)),
          _denied('the host is not on the allow list'),
          reason: url,
        );
      }
      expect(list.allowsHostName('localhost'), isFalse);
    });

    test('the resolved addresses on a port: localhost:11434 is loopback on '
        'that port, a private address of its own on its port', () {
      final list = AllowedAddresses(['localhost:11434', '10.0.0.5:8080']);
      expect(
        list.allowedAddressesOf('localhost', [_ip('127.0.0.1')], port: 11434),
        [_ip('127.0.0.1')],
      );
      expect(
        () => list.allowedAddressesOf('localhost', [
          _ip('127.0.0.1'),
        ], port: 8080),
        _denied('loopback'),
      );
      list.checkUrl(Uri.parse('http://10.0.0.5:8080/'));
      expect(
        () => list.checkUrl(Uri.parse('http://10.0.0.5:9090/')),
        _denied('private'),
      );
      expect(
        list.allowedAddressesOf('inventory.test', [
          _ip('10.0.0.5'),
        ], port: 8080),
        [_ip('10.0.0.5')],
      );
      expect(
        () => list.allowedAddressesOf('inventory.test', [
          _ip('10.0.0.5'),
        ], port: 9090),
        _denied('private'),
      );
    });

    test('a loopback or private address listed on another port is refused '
        'as listed on another port, not as missing from the list', () {
      final list = AllowedAddresses(['10.0.0.5:8080', '127.0.0.1:11434']);
      Matcher onAnotherPort(String reason) => throwsA(
        isA<FilteredHostException>().having(
          (error) => error.reason,
          'reason',
          allOf(equals(reason), isNot(contains('denied unless'))),
        ),
      );
      expect(
        () => list.checkUrl(Uri.parse('http://10.0.0.5:9090/')),
        onAnotherPort(
          'the address 10.0.0.5 (private) is on the allow list, but not on '
          'port 9090',
        ),
      );
      expect(
        () => list.checkUrl(Uri.parse('http://127.0.0.1:8080/')),
        onAnotherPort(
          'the address 127.0.0.1 (loopback) is on the allow list, but not on '
          'port 8080',
        ),
      );
      expect(
        () => list.allowedAddressesOf('inventory.test', [
          _ip('10.0.0.5'),
        ], port: 9090),
        onAnotherPort(
          'it resolves to 10.0.0.5 (private), which is on the allow list, '
          'but not on port 9090',
        ),
      );
      expect(
        () => list.checkUrl(Uri.parse('http://10.0.0.6:8080/')),
        _denied(
          'the address 10.0.0.6 (private), which is denied unless the '
          'address or a block within 10.0.0.0/8 is on the allow list',
        ),
      );
    });
  });

  group('AllowedAddresses: resolved addresses (DNS rebinding)', () {
    test('a name on the list opens only public addresses', () {
      final list = AllowedAddresses(['api.neon.books']);
      expect(
        list.allowedAddressesOf('api.neon.books', [_ip('93.184.215.14')]),
        [
          _ip('93.184.215.14'),
        ],
      );
      expect(
        () => list.allowedAddressesOf('api.neon.books', [_ip('127.0.0.1')]),
        _denied('it resolves to 127.0.0.1 (loopback)'),
      );
      expect(
        () => list.allowedAddressesOf('api.neon.books', [
          _ip('169.254.169.254'),
        ]),
        _denied('cloud metadata'),
      );
    });

    test('the denied addresses of a mixed answer are dropped', () {
      final list = AllowedAddresses(['api.neon.books']);
      expect(
        list.allowedAddressesOf('api.neon.books', [
          _ip('10.0.0.7'),
          _ip('93.184.215.14'),
          _ip('::ffff:127.0.0.1'),
        ]),
        [_ip('93.184.215.14')],
      );
    });

    test('a private network is opened by its block', () {
      final list = AllowedAddresses(['inventory.internal', '10.20.0.0/16']);
      expect(
        list.allowedAddressesOf('inventory.internal', [_ip('10.20.1.2')]),
        [
          _ip('10.20.1.2'),
        ],
      );
      expect(
        () => list.allowedAddressesOf('inventory.internal', [_ip('10.21.0.1')]),
        _denied('private'),
      );
    });

    test('localhost may resolve to loopback, nothing else private', () {
      final list = AllowedAddresses(['localhost', '*.localhost']);
      expect(
        list.allowedAddressesOf('localhost', [_ip('127.0.0.1'), _ip('::1')]),
        [
          _ip('127.0.0.1'),
          _ip('::1'),
        ],
      );
      expect(list.allowedAddressesOf('app.localhost', [_ip('127.0.0.1')]), [
        _ip('127.0.0.1'),
      ]);
      expect(
        () => list.allowedAddressesOf('localhost', [_ip('10.0.0.1')]),
        _denied('private'),
      );
      // The literal is not the name.
      expect(
        () => list.checkUrl(Uri.parse('http://127.0.0.1/')),
        _denied('loopback'),
      );
    });

    test('the InetAddressFilter must match as well', () {
      final list = AllowedAddresses([
        'api.neon.books',
      ], filter: InetAddressFilter.of(['93.184.215.0/24']));
      expect(
        list.allowedAddressesOf('api.neon.books', [_ip('93.184.215.14')]),
        [
          _ip('93.184.215.14'),
        ],
      );
      expect(
        () => list.allowedAddressesOf('api.neon.books', [_ip('8.8.8.8')]),
        _denied('InetAddressFilter'),
      );
    });
  });

  group('AllowedAddresses.allowHostName: names learned at run time', () {
    test('a plain name joins the list, its public addresses only', () {
      final list = AllowedAddresses(['sso.neon.books']);
      expect(
        () => list.checkUrl(Uri.parse('https://token.neon.books/t')),
        _denied('not on the allow list'),
      );
      expect(list.allowHostName('Token.Neon.Books.'), isTrue);
      list.checkUrl(Uri.parse('https://token.neon.books/t'));
      expect(
        list.allowedAddressesOf('token.neon.books', [_ip('93.184.215.14')]),
        [_ip('93.184.215.14')],
      );
      expect(
        () => list.allowedAddressesOf('token.neon.books', [
          _ip('169.254.169.254'),
        ]),
        _denied('cloud metadata'),
      );
    });

    test('never a literal, a block, a wildcard or a localhost name', () {
      final list = AllowedAddresses.none();
      for (final refused in [
        '',
        ' ',
        '169.254.169.254',
        '10.0.0.5',
        '::1',
        '[::1]',
        '10.0.0.0/8',
        '*',
        '*.neon.books',
        'localhost',
        'app.localhost',
        'api.neon.books:8443',
        'user@api.neon.books',
      ]) {
        expect(list.allowHostName(refused), isFalse, reason: refused);
      }
      expect(list.toString(), 'AllowedAddresses()');
      expect(
        () => list.checkUrl(Uri.parse('http://169.254.169.254/')),
        _denied('cloud metadata'),
      );
    });

    test('with a port, only on that port', () {
      final list = AllowedAddresses(['sso.neon.books:8443']);
      expect(list.allowHostName('sso.neon.books', port: 9443), isTrue);
      list
        ..checkUrl(Uri.parse('https://sso.neon.books:8443/'))
        ..checkUrl(Uri.parse('https://sso.neon.books:9443/jwks'));
      expect(
        () => list.checkUrl(Uri.parse('https://sso.neon.books/')),
        _denied('not on port 443'),
      );
      expect(list.allowHostName('sso.neon.books', port: 0), isFalse);
      expect(list.allowHostName('sso.neon.books', port: 65536), isFalse);
    });
  });
}
