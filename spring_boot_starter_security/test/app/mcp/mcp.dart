// An MCP server behind the security chain (mcp_security_test.dart): HTTP
// Basic users, the MCP endpoint for authenticated users only, and MCP
// methods under method security (@PreAuthorize, @Secured, JSR-250) whose
// rules meet the user of each request.
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';

import '../../spring_gen/app/mcp/mcp.spring.dart';

@ComponentScan()
final BeanModule mcpSecurityBeans = $mcpSecurityBeans;

/// Users named after their role; every password is `pw`.
const mcpUsers = <String, List<String>>{
  'admin': ['ROLE_ADMIN'],
  'editor': ['ROLE_EDITOR'],
  'reader': ['ROLE_READER'],
};

@Configuration()
class McpSecurityConfig {
  @Bean()
  SecurityFilterChain mcpFilterChain(HttpSecurity http) => http
      .authorizeHttpRequests((auth) => auth.anyRequest().authenticated())
      .sessionManagement(
        (session) =>
            session.sessionCreationPolicy(SessionCreationPolicy.stateless),
      )
      .csrf((csrf) => csrf.disable())
      .httpBasic()
      .build();

  @Bean()
  UserDetailsService mcpUserDetails() => InMemoryUserDetailsManager([
    for (final MapEntry(key: name, value: authorities) in mcpUsers.entries)
      User.withUsername(name)
          .password('{noop}pw')
          .authorities(AuthorityUtils.createAuthorityList(authorities))
          .build(),
  ]);
}

/// MCP methods, each under a different rule.
@Component()
class LibraryMcpMethods {
  @McpTool(name: 'who_am_i', description: 'The calling user')
  String whoAmI() =>
      SecurityContextHolder.getContext().authentication?.name ?? 'nobody';

  @McpTool(name: 'remove_book', description: 'Remove a book')
  @PreAuthorize("hasRole('ADMIN')")
  String removeBook(String isbn) => 'removed $isbn';

  @McpTool(name: 'edit_book', description: 'Edit a book')
  @Secured(['ROLE_EDITOR'])
  String editBook(String isbn) => 'edited $isbn';

  @McpTool(name: 'read_book', description: 'Read a book')
  @RolesAllowed(['READER', 'EDITOR'])
  String readBook(String isbn) => 'read $isbn';

  @McpTool(name: 'my_shelf', description: "A user's shelf")
  @PreAuthorize('#owner == authentication.name')
  String shelfOf(String owner) => 'shelf of $owner';

  @McpResource(uri: 'library://audit', description: 'The audit log')
  @PreAuthorize("hasRole('ADMIN')")
  String audit() => 'audit log';

  @McpPrompt(name: 'purge', description: 'Purge the catalog')
  @PreAuthorize("hasRole('ADMIN')")
  String purge() => 'Purge the catalog.';
}
