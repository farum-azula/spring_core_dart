// The server's API versions: the parser, the resolvers, the strategy's
// checks and the deprecation headers, as Spring Framework 7.1's
// org.springframework.web.accept.
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

const _parser = SemanticApiVersionParser();

MockServerHttpRequest _get(String target, [Map<String, String>? headers]) =>
    MockServerHttpRequest(
      HttpMethod.get,
      target,
      headers: headers == null ? null : HttpHeaders(headers),
    );

void main() {
  group('SemanticApiVersionParser', () {
    test('major, minor and patch; missing numbers are 0', () {
      expect('${_parser.parseVersion('1')}', '1.0.0');
      expect('${_parser.parseVersion('1.2')}', '1.2.0');
      expect('${_parser.parseVersion('1.2.3')}', '1.2.3');
      expect(_parser.parseVersion('1.2'), _parser.parseVersion('1.2.0'));
    });

    test('text before the first digit is skipped', () {
      expect('${_parser.parseVersion('v1.2')}', '1.2.0');
      expect('${_parser.parseVersion('version-3')}', '3.0.0');
    });

    test('anything else is a FormatException', () {
      for (final text in ['', 'v', '1.2.3.4', '1.x', '1.2-beta', '1..2']) {
        expect(
          () => _parser.parseVersion(text),
          throwsFormatException,
          reason: text,
        );
      }
    });

    test('versions compare by major, minor, patch', () {
      final versions = [
        '1.10',
        '1.2',
        '2',
        '1.2.1',
        '0.9',
      ].map(_parser.parseVersion).toList()..sort();
      expect(versions.map((v) => '$v'), [
        '0.9.0',
        '1.2.0',
        '1.2.1',
        '1.10.0',
        '2.0.0',
      ]);
    });
  });

  group('resolvers', () {
    test('a header, its first value', () {
      const resolver = HeaderApiVersionResolver('API-Version');
      expect(resolver.resolveVersion(_get('/', {'api-version': '1.2'})), '1.2');
      expect(resolver.resolveVersion(_get('/')), isNull);
    });

    test('a query parameter, its first value', () {
      const resolver = QueryApiVersionResolver('version');
      expect(
        resolver.resolveVersion(_get('/books?version=2&version=3')),
        '2',
      );
      expect(resolver.resolveVersion(_get('/books?v=2')), isNull);
    });

    test('a path segment: every path is versioned unless a predicate says', () {
      final resolver = PathApiVersionResolver(1);
      expect(resolver.resolveVersion(_get('/api/1.2/books')), '1.2');
      expect(
        () => resolver.resolveVersion(_get('/api')),
        throwsA(
          isA<InvalidApiVersionException>().having(
            (e) => e.statusCode,
            'statusCode',
            400,
          ),
        ),
      );
      final some = PathApiVersionResolver(
        1,
        (path) => path.startsWith('/api/'),
      );
      expect(some.resolveVersion(_get('/health')), isNull);
      expect(some.resolveVersion(_get('/api/2/books')), '2');
      expect(() => PathApiVersionResolver(-1), throwsArgumentError);
    });

    test('a media type parameter: Accept first, then Content-Type', () {
      final resolver = MediaTypeParamApiVersionResolver(
        MediaType.parse('application/vnd.books+json'),
        'v',
      );
      expect(
        resolver.resolveVersion(
          _get('/', {'Accept': 'text/plain, application/vnd.books+json;v=1.2'}),
        ),
        '1.2',
      );
      expect(
        resolver.resolveVersion(
          _get('/', {'Content-Type': 'application/vnd.books+json;v=3'}),
        ),
        '3',
      );
      expect(
        resolver.resolveVersion(_get('/', {'Accept': 'application/json;v=1'})),
        isNull,
      );
      // An invalid header gives no version here.
      expect(
        resolver.resolveVersion(
          _get('/', {'Accept': 'application/vnd.books+json;v=1;v=2'}),
        ),
        isNull,
      );
    });

    test('a function', () {
      final resolver = ApiVersionResolver.of((r) => r.headers['X-V']);
      expect(resolver.resolveVersion(_get('/', {'X-V': '9'})), '9');
    });
  });

  group('DefaultApiVersionStrategy', () {
    DefaultApiVersionStrategy strategy({
      bool? required,
      String? defaultVersion,
      bool detect = true,
    }) => DefaultApiVersionStrategy(
      const [HeaderApiVersionResolver('API-Version')],
      _parser,
      versionRequired: required,
      defaultVersion: defaultVersion,
      detectSupportedVersions: detect,
    );

    test('a version is required unless there is a default', () {
      expect(strategy().versionRequired, isTrue);
      expect(strategy(defaultVersion: '1.0').versionRequired, isFalse);
      expect(
        () => strategy().resolveParseAndValidateVersion(_get('/')),
        throwsA(
          isA<MissingApiVersionException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.reason, 'reason', 'API version is required.'),
        ),
      );
      expect(
        strategy(required: false).resolveParseAndValidateVersion(_get('/')),
        isNull,
      );
      final withDefault = strategy(defaultVersion: '1.0');
      expect(
        '${withDefault.resolveParseAndValidateVersion(_get('/'))}',
        '1.0.0',
      );
      expect(
        () => strategy(required: true, defaultVersion: '1.0'),
        throwsArgumentError,
      );
    });

    test('a version must be supported, configured or mapped', () {
      final versions = strategy()
        ..addSupportedVersion('1.1')
        ..addMappedVersion('2.0');
      for (final ok in ['1.1', '1.1.0', '2', 'v2.0']) {
        expect(
          () => versions.resolveParseAndValidateVersion(
            _get('/', {'API-Version': ok}),
          ),
          returnsNormally,
          reason: ok,
        );
      }
      expect(
        () => versions.resolveParseAndValidateVersion(
          _get('/', {'API-Version': '1.7'}),
        ),
        throwsA(
          isA<InvalidApiVersionException>()
              .having((e) => e.version, 'version', '1.7.0')
              .having(
                (e) => e.reason,
                'reason',
                "Invalid API version: '1.7.0'.",
              ),
        ),
      );
      // Without detection only the configured versions count.
      final configured = strategy(detect: false)..addMappedVersion('2.0');
      expect(
        () => configured.resolveParseAndValidateVersion(
          _get('/', {'API-Version': '2.0'}),
        ),
        throwsA(isA<InvalidApiVersionException>()),
      );
    });

    test('a version that does not parse is invalid, with the parse error', () {
      expect(
        () => strategy().resolveParseAndValidateVersion(
          _get('/', {'API-Version': 'latest'}),
        ),
        throwsA(
          isA<InvalidApiVersionException>()
              .having((e) => e.version, 'version', 'latest')
              .having((e) => e.cause, 'cause', isA<FormatException>()),
        ),
      );
    });

    test('a predicate replaces the supported versions', () {
      final any = DefaultApiVersionStrategy(
        const [HeaderApiVersionResolver('API-Version')],
        _parser,
        supportedVersionPredicate: (version) =>
            (version as SemanticApiVersion).major < 3,
      );
      expect(
        () => any.resolveParseAndValidateVersion(
          _get('/', {'API-Version': '2.9'}),
        ),
        returnsNormally,
      );
      expect(
        () => any.resolveParseAndValidateVersion(
          _get('/', {'API-Version': '3'}),
        ),
        throwsA(isA<InvalidApiVersionException>()),
      );
    });

    test('the first resolver that finds a version wins', () {
      final both = DefaultApiVersionStrategy(
        const [
          HeaderApiVersionResolver('API-Version'),
          QueryApiVersionResolver('version'),
        ],
        _parser,
      );
      expect(
        both.resolveVersion(_get('/?version=2', {'API-Version': '1'})),
        '1',
      );
      expect(both.resolveVersion(_get('/?version=2')), '2');
      expect(
        () => DefaultApiVersionStrategy(const [], _parser),
        throwsArgumentError,
      );
    });
  });

  group('StandardApiVersionDeprecationHandler', () {
    test('Deprecation, Sunset and Link headers of RFC 9745 and 8594', () {
      final handler = StandardApiVersionDeprecationHandler();
      handler
          .configureVersion('1.0')
          .setDeprecationDate(DateTime.utc(2026))
          .setDeprecationLink(Uri.parse('https://api.example/deprecation'))
          .setSunsetDate(DateTime.utc(2027, 7))
          .setSunsetLink(
            Uri.parse('https://api.example/sunset'),
            MediaType.applicationJson,
          );
      final response = MockServerHttpResponse();
      handler.handleVersion(
        _parser.parseVersion('1'),
        Object(),
        _get('/'),
        response,
      );
      expect(response.headers['Deprecation'], '@1767225600');
      expect(response.headers['Sunset'], 'Thu, 01 Jul 2027 00:00:00 GMT');
      const deprecation =
          '<https://api.example/deprecation>; rel="deprecation"; '
          'type="text/html"';
      expect(response.headers.getAll('Link'), [
        deprecation,
        '<https://api.example/sunset>; rel="sunset"; type="application/json"',
      ]);
    });

    test('another version, or a request the predicate refuses: nothing', () {
      final handler = StandardApiVersionDeprecationHandler();
      handler
          .configureVersion('1.0')
          .setRequestPredicate((r) => r.path.startsWith('/api/'))
          .setDeprecationDate(DateTime.utc(2026));
      final other = MockServerHttpResponse();
      handler.handleVersion(
        _parser.parseVersion('2'),
        Object(),
        _get('/api/x'),
        other,
      );
      expect(other.headers['Deprecation'], isNull);
      final refused = MockServerHttpResponse();
      handler.handleVersion(
        _parser.parseVersion('1'),
        Object(),
        _get('/x'),
        refused,
      );
      expect(refused.headers['Deprecation'], isNull);
      final told = MockServerHttpResponse();
      handler.handleVersion(
        _parser.parseVersion('1'),
        Object(),
        _get('/api/x'),
        told,
      );
      expect(told.headers['Deprecation'], '@1767225600');
    });

    test('a link that would break the header is refused', () {
      final spec = StandardApiVersionDeprecationHandler().configureVersion('1');
      expect(
        () =>
            spec.setSunsetLink(Uri.parse('https://a.example/x'), 'text/html"'),
        throwsArgumentError,
      );
    });
  });
}
