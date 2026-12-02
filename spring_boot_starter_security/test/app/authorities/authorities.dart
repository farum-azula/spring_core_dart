// A resource server whose JWT authorities meet a role hierarchy, in the
// URL rules and in method security (authority_rules_test.dart). The
// decoder comes from `secret-key`, the authorities from the properties of
// each test.
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';

import '../../spring_gen/app/authorities/authorities.spring.dart';

@ComponentScan()
final BeanModule authoritiesSecurityBeans = $authoritiesSecurityBeans;

@Configuration()
class AuthoritiesSecurityConfig {
  @Bean()
  SecurityFilterChain api(HttpSecurity http) => http
      .authorizeHttpRequests(
        (auth) => auth
            .requestMatchers('/books/write')
            .hasAuthority('books:write')
            .requestMatchers('/books/admin')
            .hasRole('ADMIN')
            .requestMatchers('/books/all')
            .hasAllAuthorities(['books:read', 'books:write'])
            .requestMatchers('/books/scopes')
            .hasAllAuthorities(['SCOPE_read', 'SCOPE_write'])
            .anyRequest()
            .authenticated(),
      )
      .sessionManagement(
        (session) =>
            session.sessionCreationPolicy(SessionCreationPolicy.stateless),
      )
      .csrf((csrf) => csrf.disable())
      .oauth2ResourceServer((server) => server.jwt())
      .build();

  @Bean()
  RoleHierarchy roleHierarchy() => RoleHierarchyImpl.fromHierarchy('''
    SCOPE_admin > ROLE_ADMIN
    ROLE_ADMIN > ROLE_EDITOR
    ROLE_ADMIN > books:write
    ROLE_EDITOR > books:read
  ''');
}

@RestController()
@RequestMapping('/books')
class BookController {
  BookController(this.desk);

  final BookDesk desk;

  @GetMapping('/write')
  String write() => 'write';

  @GetMapping('/admin')
  String admin() => 'admin';

  @GetMapping('/all')
  String all() => 'all';

  @GetMapping('/scopes')
  String scopes() => 'scopes';

  @GetMapping('/method/write')
  String methodWrite() => desk.write();

  @GetMapping('/method/secured')
  String methodSecured() => desk.secured();

  @GetMapping('/method/editor')
  String methodEditor() => desk.editor();

  @GetMapping('/method/all-roles')
  String methodAllRoles() => desk.allRoles();

  @GetMapping('/method/scope')
  String methodScope() => desk.scope();
}

/// The method security side of the same rules.
@Service()
class BookDesk {
  @PreAuthorize("hasAuthority('books:write')")
  String write() => 'write';

  @Secured(['books:write'])
  String secured() => 'secured';

  @RolesAllowed(['EDITOR'])
  String editor() => 'editor';

  @PreAuthorize("hasAllRoles('ADMIN', 'EDITOR')")
  String allRoles() => 'allRoles';

  @PreAuthorize("hasAuthority('SCOPE_read')")
  String scope() => 'scope';
}
