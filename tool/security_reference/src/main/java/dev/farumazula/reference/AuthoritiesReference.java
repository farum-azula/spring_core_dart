package dev.farumazula.reference;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

import javax.crypto.spec.SecretKeySpec;

import jakarta.annotation.security.DenyAll;
import jakarta.annotation.security.PermitAll;
import jakarta.annotation.security.RolesAllowed;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.security.access.annotation.Secured;
import org.springframework.security.access.hierarchicalroles.RoleHierarchy;
import org.springframework.security.access.hierarchicalroles.RoleHierarchyImpl;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.authority.AuthorityUtils;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.stereotype.Service;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * The Spring twin of framework/starters/security/spring_boot_starter_security/test/app/authorities_reference
 * for the authority comparison of differential_test.dart (profile
 * {@code authorities}): the role and authority rules of
 * {@code authorizeHttpRequests} and of method security ({@code @PreAuthorize},
 * {@code @Secured}, JSR-250) with a role hierarchy, for users of HTTP Basic
 * and for HS256 bearer tokens whose authorities follow the
 * {@code spring.security.oauth2.resourceserver.jwt.*} properties the test
 * passes.
 */
@Configuration
@Profile("authorities")
class AuthoritiesReference {

  /** The secret of the bearer tokens, the same as the Dart test's. */
  static final String SECRET = "a-shared-secret-of-32-characters";

  /** Users named after what they hold; every password is {@code pw}. */
  static final Map<String, List<String>> HELD = Map.ofEntries(
      Map.entry("admin", List.of("ROLE_ADMIN")),
      Map.entry("editor", List.of("ROLE_EDITOR")),
      Map.entry("reader", List.of("ROLE_READER")),
      Map.entry("writer", List.of("books:write")),
      Map.entry("auditor", List.of("ROLE_AUDITOR")),
      Map.entry("admin-auditor", List.of("ROLE_ADMIN", "ROLE_AUDITOR")),
      Map.entry("lower", List.of("role_admin")),
      Map.entry("factors", List.of("FACTOR_PASSWORD", "FACTOR_BEARER", "FACTOR_AUTHORIZATION_CODE")),
      Map.entry("bearer", List.of("FACTOR_BEARER")));

  @Bean
  SecurityFilterChain authoritiesFilterChain(HttpSecurity http) throws Exception {
    http.authorizeHttpRequests(auth -> auth
            .requestMatchers("/public/**").permitAll()
            .requestMatchers("/write").hasAuthority("books:write")
            .requestMatchers("/read").hasAuthority("books:read")
            .requestMatchers("/admin").hasRole("ADMIN")
            .requestMatchers("/any").hasAnyAuthority("books:audit", "books:write")
            .requestMatchers("/any-role").hasAnyRole("AUDITOR", "EDITOR")
            .requestMatchers("/all").hasAllAuthorities("books:read", "books:write")
            .requestMatchers("/all-roles").hasAllRoles("ADMIN", "AUDITOR")
            .requestMatchers("/factor").hasAuthority("FACTOR_PASSWORD")
            .requestMatchers("/anonymous-role").hasRole("ANONYMOUS")
            .anyRequest().authenticated())
        .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
        .csrf(csrf -> csrf.disable())
        .httpBasic(Customizer.withDefaults())
        .oauth2ResourceServer(server -> server.jwt(Customizer.withDefaults()));
    return http.build();
  }

  @Bean
  UserDetailsService authoritiesUsers() {
    return new InMemoryUserDetailsManager(HELD.entrySet().stream()
        .map(e -> (UserDetails) User.withUsername(e.getKey())
            .password("{noop}pw")
            .authorities(AuthorityUtils.createAuthorityList(e.getValue()))
            .build())
        .toList());
  }

  @Bean
  static RoleHierarchy roleHierarchy() {
    return RoleHierarchyImpl.fromHierarchy("""
        SCOPE_admin > ROLE_ADMIN
        ROLE_ADMIN > ROLE_EDITOR
        ROLE_EDITOR > ROLE_READER > books:read
        ROLE_ADMIN > books:write
        """);
  }

  @Bean
  JwtDecoder authoritiesJwtDecoder() {
    return NimbusJwtDecoder
        .withSecretKey(new SecretKeySpec(SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"))
        .build();
  }

  @RestController
  @Profile("authorities")
  static class AuthoritiesController {
    private final RefBooks books;
    private final RefDesk desk;
    private final RefVault vault;
    private final RefMixed mixed;

    AuthoritiesController(RefBooks books, RefDesk desk, RefVault vault, RefMixed mixed) {
      this.books = books;
      this.desk = desk;
      this.vault = vault;
      this.mixed = mixed;
    }

    @GetMapping({"/write", "/read", "/admin", "/any", "/any-role", "/all", "/all-roles", "/factor",
        "/anonymous-role"})
    String rule() { return "ok"; }

    @GetMapping("/m/books/{name}")
    String books(@PathVariable String name) {
      return switch (name) {
        case "write" -> books.write();
        case "secured-write" -> books.securedWrite();
        case "read" -> books.read();
        case "admin" -> books.admin();
        case "audit" -> books.audit();
        case "any-of" -> books.anyOf();
        case "all-of" -> books.allOf();
        case "all-roles" -> books.allRoles();
        case "prefixed" -> books.prefixed();
        case "factor" -> books.factor();
        case "scope" -> books.scope();
        case "empty-secured" -> books.emptySecured();
        case "null-result" -> books.nullResult();
        default -> "unknown";
      };
    }

    @GetMapping("/m/desk/{name}")
    String desk(@PathVariable String name) {
      return switch (name) {
        case "edit" -> desk.edit();
        case "purge" -> desk.purge();
        case "status" -> desk.status();
        case "burn" -> desk.burn();
        case "prefixed" -> desk.prefixed();
        case "nobody" -> desk.nobody();
        default -> "unknown";
      };
    }

    @GetMapping("/m/vault/{name}")
    String vault(@PathVariable String name) {
      return switch (name) {
        case "open" -> vault.open();
        case "peek" -> vault.peek();
        case "take" -> vault.take();
        default -> "unknown";
      };
    }

    @GetMapping("/m/mixed/{name}")
    String mixed(@PathVariable String name) {
      return switch (name) {
        case "audited" -> mixed.audited();
        case "open" -> mixed.open();
        case "plain" -> mixed.plain();
        default -> "unknown";
      };
    }
  }

  @Service
  @Profile("authorities")
  public static class RefBooks {
    @PreAuthorize("hasAuthority('books:write')")
    public String write() { return "write"; }

    @Secured("books:write")
    public String securedWrite() { return "securedWrite"; }

    @PreAuthorize("hasAuthority('books:read')")
    public String read() { return "read"; }

    @PreAuthorize("hasRole('ADMIN')")
    public String admin() { return "admin"; }

    @Secured({"ROLE_AUDITOR", "books:write"})
    public String audit() { return "audit"; }

    @PreAuthorize("hasAnyAuthority('books:audit', 'books:write')")
    public String anyOf() { return "anyOf"; }

    @PreAuthorize("hasAllAuthorities('books:read', 'books:write')")
    public String allOf() { return "allOf"; }

    @PreAuthorize("hasAllRoles('EDITOR', 'AUDITOR')")
    public String allRoles() { return "allRoles"; }

    @PreAuthorize("hasRole('ROLE_ADMIN')")
    public String prefixed() { return "prefixed"; }

    @PreAuthorize("hasAuthority('FACTOR_PASSWORD')")
    public String factor() { return "factor"; }

    @PreAuthorize("hasAuthority('SCOPE_read')")
    public String scope() { return "scope"; }

    @Secured({})
    public String emptySecured() { return "emptySecured"; }

    @PreAuthorize("null")
    public String nullResult() { return "nullResult"; }
  }

  @Service
  @Profile("authorities")
  @RolesAllowed("EDITOR")
  public static class RefDesk {
    public String edit() { return "edit"; }

    @RolesAllowed("ADMIN")
    public String purge() { return "purge"; }

    @PermitAll
    public String status() { return "status"; }

    @DenyAll
    public String burn() { return "burn"; }

    @RolesAllowed("ROLE_EDITOR")
    public String prefixed() { return "prefixed"; }

    @RolesAllowed({})
    public String nobody() { return "nobody"; }
  }

  @Service
  @Profile("authorities")
  @DenyAll
  public static class RefVault {
    public String open() { return "open"; }

    @PermitAll
    public String peek() { return "peek"; }

    @RolesAllowed("ADMIN")
    public String take() { return "take"; }
  }

  @Service
  @Profile("authorities")
  @PreAuthorize("hasRole('ADMIN')")
  public static class RefMixed {
    @Secured("ROLE_AUDITOR")
    public String audited() { return "audited"; }

    @PermitAll
    public String open() { return "open"; }

    public String plain() { return "plain"; }
  }
}
