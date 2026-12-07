// The authorities of a JWT read with expressions over its claims
// (authorities-claim-expressions), each case as Spring Security 7.2's
// ExpressionJwtGrantedAuthoritiesConverter and
// DelegatingJwtGrantedAuthoritiesConverter decide it, and the properties
// as Spring Boot 4.2's JwtConverterConfiguration reads them.
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:test/test.dart';

import 'support.dart';

// The converter of [expression], parsed as Spring's takes an Expression.
ExpressionJwtGrantedAuthoritiesConverter _expression(
  String expression, {
  String authorityPrefix = 'SCOPE_',
}) => ExpressionJwtGrantedAuthoritiesConverter(
  SpelExpressionParser().parseExpression(expression),
  authorityPrefix: authorityPrefix,
);

Jwt _jwt(Map<String, Object?> claims) => Jwt(
  't',
  headers: const {'alg': 'HS256'},
  claims: {'sub': 'ada', ...claims},
);

List<String?> _names(JwtGrantedAuthoritiesSource converter, Jwt jwt) => [
  for (final authority in converter.convert(jwt)) authority.authority,
];

const _jwtProperties = 'spring.security.oauth2.resourceserver.jwt';
const _expressions = '$_jwtProperties.authorities-claim-expressions';

void main() {
  final nested = _jwt({
    'nested': {
      'roles': ['role1', 'role2'],
    },
  });

  group('ExpressionJwtGrantedAuthoritiesConverter', () {
    test('an expression over the claims gives SCOPE_ authorities', () {
      expect(
        _names(
          _expression('[nested][roles]'),
          nested,
        ),
        ['SCOPE_role1', 'SCOPE_role2'],
      );
    });

    test('with another prefix, or none', () {
      expect(
        _names(
          _expression(
            '[nested][roles]',
            authorityPrefix: 'CUSTOM_',
          ),
          nested,
        ),
        ['CUSTOM_role1', 'CUSTOM_role2'],
      );
      expect(
        _names(
          _expression(
            '[nested][roles]',
            authorityPrefix: '',
          ),
          nested,
        ),
        ['role1', 'role2'],
      );
    });

    test('null, a missing claim, or an error gives no authorities', () {
      final converter = _expression(
        '[nested][roles]',
      );
      expect(
        converter.convert(
          _jwt({
            'nested': {'roles': null},
          }),
        ),
        isEmpty,
      );
      expect(
        converter.convert(
          _jwt({
            'other': {
              'roles': ['role1'],
            },
          }),
        ),
        isEmpty,
      );
      expect(
        _expression('[missing]').convert(nested),
        isEmpty,
      );
    });

    test('map entries are no properties, as in Spring', () {
      for (final expression in ['nested.roles', "nested['roles']"]) {
        expect(
          _expression(expression).convert(nested),
          isEmpty,
          reason: expression,
        );
      }
    });

    test('a string gives its comma-separated parts; blank ones and values '
        'that are no strings give nothing', () {
      expect(
        _names(
          _expression('[roles]'),
          _jwt({'roles': ' a , b,,c '}),
        ),
        ['SCOPE_a', 'SCOPE_b', 'SCOPE_c'],
      );
      expect(
        _names(
          _expression('[scope]'),
          _jwt({'scope': 'read write'}),
        ),
        ['SCOPE_read write'],
      );
      expect(
        _names(
          _expression('[roles]'),
          _jwt({
            'roles': ['a', 1, null, ' ', true, 'b'],
          }),
        ),
        ['SCOPE_a', 'SCOPE_b'],
      );
      for (final value in [
        5,
        true,
        <String, Object?>{'a': 'b'},
      ]) {
        expect(
          _expression('[roles]').convert(_jwt({'roles': value})),
          isEmpty,
          reason: '$value',
        );
      }
    });

    test('names keep their case', () {
      expect(
        _names(
          _expression(
            '[roles]',
            authorityPrefix: 'ROLE_',
          ),
          _jwt({
            'roles': ['admin', 'ADMIN'],
          }),
        ),
        ['ROLE_admin', 'ROLE_ADMIN'],
      );
    });

    test('an expression that is no SpEL is refused at once', () {
      expect(
        () => _expression('[nested'),
        throwsA(isA<ExpressionException>()),
      );
    });
  });

  test('DelegatingJwtGrantedAuthoritiesConverter joins them, each once, in '
      'order', () {
    final converter = DelegatingJwtGrantedAuthoritiesConverter([
      const JwtGrantedAuthoritiesConverter(),
      _expression(
        '[realm_access][roles]',
        authorityPrefix: 'ROLE_',
      ),
      _expression('[scope]'),
    ]);
    expect(
      _names(
        converter,
        _jwt({
          'scope': 'read',
          'realm_access': {
            'roles': ['ADMIN'],
          },
        }),
      ),
      ['SCOPE_read', 'ROLE_ADMIN'],
    );
  });

  // Spring Boot: JwtConverterConfiguration.
  group('the authorities-claim-expressions property', () {
    Future<JwtAuthenticationConverter> converter(
      List<String> properties,
    ) async {
      JwtAuthenticationConverter? found;
      await securityRunner(null, properties).runAsync((started) async {
        expect(started.startupFailure, isNull);
        found = started.context.getBean<JwtAuthenticationConverter>();
      });
      return found!;
    }

    test('one expression, with the prefix', () async {
      final built = await converter([
        '$_jwtProperties.authorities-claim-expressions=[realm_access][roles]',
        '$_jwtProperties.authority-prefix=ROLE_',
      ]);
      expect(
        built.authoritiesConverter,
        isA<ExpressionJwtGrantedAuthoritiesConverter>(),
      );
      expect(
        _names(
          built.authoritiesConverter,
          _jwt({
            'realm_access': {
              'roles': ['ADMIN'],
            },
          }),
        ),
        ['ROLE_ADMIN'],
      );
    });

    test('several, joined', () async {
      final built = await converter([
        '$_expressions[0]=[realm_access][roles]',
        '$_expressions[1]=[groups]',
      ]);
      expect(
        built.authoritiesConverter,
        isA<DelegatingJwtGrantedAuthoritiesConverter>(),
      );
      expect(
        _names(
          built.authoritiesConverter,
          _jwt({
            'realm_access': {
              'roles': ['a'],
            },
            'groups': ['b'],
          }),
        ),
        ['SCOPE_a', 'SCOPE_b'],
      );
    });

    test(
      'not with authorities-claim-name or -delimiter: the start fails',
      () async {
        for (final other in [
          '$_jwtProperties.authorities-claim-name=roles',
          '$_jwtProperties.authorities-claim-delimiter=,',
        ]) {
          await securityRunner(null, [
            '$_jwtProperties.secret-key=a-shared-secret-of-32-characters',
            '$_jwtProperties.authorities-claim-expressions=[roles]',
            other,
          ]).runAsync((started) async {
            expect(
              '${started.startupFailure}',
              contains('are both set'),
              reason: other,
            );
          });
        }
      },
    );
  });
}
