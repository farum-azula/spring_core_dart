// The Dart twin of tool/security_reference's AuthoritiesReference (profile
// `authorities`) for differential_test.dart: the same rules, users, role
// hierarchy, HS256 bearer tokens and method security.
import 'dart:convert';

import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';

import '../../spring_gen/app/authorities_reference/authorities_reference.spring.dart';

@ComponentScan()
final BeanModule authoritiesReferenceBeans = $authoritiesReferenceBeans;

/// The secret of the bearer tokens, the same as the Spring twin's.
const referenceSecret = 'a-shared-secret-of-32-characters';

/// Users named after what they hold; every password is `pw`.
const referenceUsers = <String, List<String>>{
  'admin': ['ROLE_ADMIN'],
  'editor': ['ROLE_EDITOR'],
  'reader': ['ROLE_READER'],
  'writer': ['books:write'],
  'auditor': ['ROLE_AUDITOR'],
  'admin-auditor': ['ROLE_ADMIN', 'ROLE_AUDITOR'],
  'lower': ['role_admin'],
  'factors': ['FACTOR_PASSWORD', 'FACTOR_BEARER', 'FACTOR_AUTHORIZATION_CODE'],
  'bearer': ['FACTOR_BEARER'],
};

@Configuration()
class AuthoritiesReferenceConfig {
  @Bean()
  SecurityFilterChain authoritiesFilterChain(HttpSecurity http) => http
      .authorizeHttpRequests(
        (auth) => auth
            .requestMatchers('/public/**')
            .permitAll()
            .requestMatchers('/write')
            .hasAuthority('books:write')
            .requestMatchers('/read')
            .hasAuthority('books:read')
            .requestMatchers('/admin')
            .hasRole('ADMIN')
            .requestMatchers('/any')
            .hasAnyAuthority(['books:audit', 'books:write'])
            .requestMatchers('/any-role')
            .hasAnyRole(['AUDITOR', 'EDITOR'])
            .requestMatchers('/all')
            .hasAllAuthorities(['books:read', 'books:write'])
            .requestMatchers('/all-roles')
            .hasAllRoles(['ADMIN', 'AUDITOR'])
            .requestMatchers('/factor')
            .hasAuthority('FACTOR_PASSWORD')
            .requestMatchers('/anonymous-role')
            .hasRole('ANONYMOUS')
            .anyRequest()
            .authenticated(),
      )
      .sessionManagement(
        (session) =>
            session.sessionCreationPolicy(SessionCreationPolicy.stateless),
      )
      .csrf((csrf) => csrf.disable())
      .httpBasic()
      .oauth2ResourceServer((server) => server.jwt())
      .build();

  @Bean()
  UserDetailsService authoritiesUsers() => InMemoryUserDetailsManager([
    for (final MapEntry(key: name, value: authorities)
        in referenceUsers.entries)
      User.withUsername(name)
          .password('{noop}pw')
          .authorities(AuthorityUtils.createAuthorityList(authorities))
          .build(),
  ]);

  @Bean()
  RoleHierarchy roleHierarchy() => RoleHierarchyImpl.fromHierarchy('''
    SCOPE_admin > ROLE_ADMIN
    ROLE_ADMIN > ROLE_EDITOR
    ROLE_EDITOR > ROLE_READER > books:read
    ROLE_ADMIN > books:write
  ''');

  @Bean()
  JwtDecoder authoritiesJwtDecoder() =>
      NimbusJwtDecoder.withSecretKey(utf8.encode(referenceSecret));
}

@RestController()
class AuthoritiesController {
  AuthoritiesController(this.books, this.desk, this.vault, this.mixed);

  final RefBooks books;
  final RefDesk desk;
  final RefVault vault;
  final RefMixed mixed;

  @GetMapping('/write')
  String write() => 'ok';

  @GetMapping('/read')
  String read() => 'ok';

  @GetMapping('/admin')
  String admin() => 'ok';

  @GetMapping('/any')
  String any() => 'ok';

  @GetMapping('/any-role')
  String anyRole() => 'ok';

  @GetMapping('/all')
  String all() => 'ok';

  @GetMapping('/all-roles')
  String allRoles() => 'ok';

  @GetMapping('/factor')
  String factor() => 'ok';

  @GetMapping('/anonymous-role')
  String anonymousRole() => 'ok';

  @GetMapping('/m/books/{name}')
  String bookCall(@PathVariable() String name) => switch (name) {
    'write' => books.write(),
    'secured-write' => books.securedWrite(),
    'read' => books.read(),
    'admin' => books.admin(),
    'audit' => books.audit(),
    'any-of' => books.anyOf(),
    'all-of' => books.allOf(),
    'all-roles' => books.allRoles(),
    'prefixed' => books.prefixed(),
    'factor' => books.factor(),
    'scope' => books.scope(),
    'empty-secured' => books.emptySecured(),
    'null-result' => books.nullResult(),
    _ => 'unknown',
  };

  @GetMapping('/m/desk/{name}')
  String deskCall(@PathVariable() String name) => switch (name) {
    'edit' => desk.edit(),
    'purge' => desk.purge(),
    'status' => desk.status(),
    'burn' => desk.burn(),
    'prefixed' => desk.prefixed(),
    'nobody' => desk.nobody(),
    _ => 'unknown',
  };

  @GetMapping('/m/vault/{name}')
  String vaultCall(@PathVariable() String name) => switch (name) {
    'open' => vault.open(),
    'peek' => vault.peek(),
    'take' => vault.take(),
    _ => 'unknown',
  };

  @GetMapping('/m/mixed/{name}')
  String mixedCall(@PathVariable() String name) => switch (name) {
    'audited' => mixed.audited(),
    'open' => mixed.open(),
    'plain' => mixed.plain(),
    _ => 'unknown',
  };
}

@Service()
class RefBooks {
  @PreAuthorize("hasAuthority('books:write')")
  String write() => 'write';

  @Secured(['books:write'])
  String securedWrite() => 'securedWrite';

  @PreAuthorize("hasAuthority('books:read')")
  String read() => 'read';

  @PreAuthorize("hasRole('ADMIN')")
  String admin() => 'admin';

  @Secured(['ROLE_AUDITOR', 'books:write'])
  String audit() => 'audit';

  @PreAuthorize("hasAnyAuthority('books:audit', 'books:write')")
  String anyOf() => 'anyOf';

  @PreAuthorize("hasAllAuthorities('books:read', 'books:write')")
  String allOf() => 'allOf';

  @PreAuthorize("hasAllRoles('EDITOR', 'AUDITOR')")
  String allRoles() => 'allRoles';

  @PreAuthorize("hasRole('ROLE_ADMIN')")
  String prefixed() => 'prefixed';

  @PreAuthorize("hasAuthority('FACTOR_PASSWORD')")
  String factor() => 'factor';

  @PreAuthorize("hasAuthority('SCOPE_read')")
  String scope() => 'scope';

  @Secured([])
  String emptySecured() => 'emptySecured';

  @PreAuthorize('null')
  String nullResult() => 'nullResult';
}

@Service()
@RolesAllowed(['EDITOR'])
class RefDesk {
  String edit() => 'edit';

  @RolesAllowed(['ADMIN'])
  String purge() => 'purge';

  @PermitAll()
  String status() => 'status';

  @DenyAll()
  String burn() => 'burn';

  @RolesAllowed(['ROLE_EDITOR'])
  String prefixed() => 'prefixed';

  @RolesAllowed([])
  String nobody() => 'nobody';
}

@Service()
@DenyAll()
class RefVault {
  String open() => 'open';

  @PermitAll()
  String peek() => 'peek';

  @RolesAllowed(['ADMIN'])
  String take() => 'take';
}

@Service()
@PreAuthorize("hasRole('ADMIN')")
class RefMixed {
  @Secured(['ROLE_AUDITOR'])
  String audited() => 'audited';

  @PermitAll()
  String open() => 'open';

  String plain() => 'plain';
}
