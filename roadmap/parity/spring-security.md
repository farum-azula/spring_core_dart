# Spring Security

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `spring-security-access` | out (differs), decided (docs/security-spring-comparison.md): The access API (AccessDecisionManager, voters, Run-As) Spring 7 moved out. |  |  |  |  |  |
| `spring-security-acl` | in | 0 / 47 | 47 | 0 | 0 / 0 | 0 / 0 |
| `spring-security-aspects` | out (generator), proposed: AspectJ weaving; the generator writes the proxies at build time. |  |  |  |  |  |
| `spring-security-cas` | out (differs), decided (docs/security-spring-comparison.md): CAS; OpenID Connect covers single sign-on. |  |  |  |  |  |
| `spring-security-config` | in | 28 / 66 | 38 | 0 | 102 / 203 | 0 / 0 |
| `spring-security-core` | in | 103 / 199 | 96 | 0 | 107 / 338 | 0 / 0 |
| `spring-security-crypto` | in | 7 / 28 | 21 | 0 | 14 / 24 | 0 / 0 |
| `spring-security-data` | in | 0 / 1 | 1 | 0 | 0 / 0 | 0 / 0 |
| `spring-security-kerberos-client` | out (jvm), decided (docs/security-spring-comparison.md): Kerberos and SPNEGO need GSS-API, a Java platform API. |  |  |  |  |  |
| `spring-security-kerberos-core` | out (jvm), decided (docs/security-spring-comparison.md): Kerberos and SPNEGO need GSS-API, a Java platform API. |  |  |  |  |  |
| `spring-security-kerberos-test` | out (jvm), decided (docs/security-spring-comparison.md): Kerberos and SPNEGO need GSS-API, a Java platform API. |  |  |  |  |  |
| `spring-security-kerberos-web` | out (jvm), decided (docs/security-spring-comparison.md): Kerberos and SPNEGO need GSS-API, a Java platform API. |  |  |  |  |  |
| `spring-security-ldap` | in | 0 / 45 | 45 | 0 | 0 / 0 | 0 / 0 |
| `spring-security-messaging` | in | 0 / 24 | 24 | 0 | 0 / 0 | 0 / 0 |
| `spring-security-oauth2-authorization-server` | out (differs), decided (docs/security-spring-comparison.md): An authorization server; use an identity provider (Keycloak, Auth0, ...). |  |  |  |  |  |
| `spring-security-oauth2-client` | in | 66 / 101 | 35 | 0 | 68 / 220 | 0 / 0 |
| `spring-security-oauth2-core` | in | 36 / 43 | 7 | 0 | 37 / 219 | 0 / 0 |
| `spring-security-oauth2-jose` | in | 22 / 38 | 16 | 0 | 33 / 76 | 0 / 0 |
| `spring-security-oauth2-resource-server` | in | 17 / 37 | 20 | 0 | 9 / 50 | 0 / 0 |
| `spring-security-rsocket` | out (integration), proposed: RSocket, a protocol the port has no client or server for. |  |  |  |  |  |
| `spring-security-saml2-service-provider` | out (differs), decided (docs/security-spring-comparison.md): SAML 2.0. |  |  |  |  |  |
| `spring-security-taglibs` | out (jvm), decided (docs/security-spring-comparison.md): JSP tag libraries. |  |  |  |  |  |
| `spring-security-test` | in | 3 / 14 | 11 | 0 | 2 / 10 | 0 / 0 |
| `spring-security-web` | in | 94 / 198 | 104 | 0 | 185 / 370 | 0 / 0 |
| `spring-security-webauthn` | in | 0 / 78 | 78 | 0 | 0 / 0 | 0 / 0 |

## spring-security-acl

### Gap `org.springframework.security.acls`, planned in roadmap/spring_security_core.md: Domain object ACLs (AclService, ACL tables, AclPermissionEvaluator); hasPermission with an own PermissionEvaluator works today. (47)

- `org.springframework.security.acls`: `AclPermissionCacheOptimizer`, `AclPermissionEvaluator`
- `org.springframework.security.acls.domain`: `AbstractPermission`, `AccessControlEntryImpl`, `AclAuthorizationStrategy`, `AclAuthorizationStrategyImpl`, `AclFormattingUtils`, `AclImpl`, `AuditLogger`, `BasePermission`, `ConsoleAuditLogger`, `CumulativePermission`, `DefaultPermissionFactory`, `DefaultPermissionGrantingStrategy`, `GrantedAuthoritySid`, `IdentityUnavailableException`, `ObjectIdentityImpl`, `ObjectIdentityRetrievalStrategyImpl`, `PermissionFactory`, `PrincipalSid`, `SidRetrievalStrategyImpl`, `SpringCacheBasedAclCache`
- `org.springframework.security.acls.jdbc`: `BasicLookupStrategy`, `JdbcAclService`, `JdbcMutableAclService`, `LookupStrategy`
- `org.springframework.security.acls.model`: `AccessControlEntry`, `Acl`, `AclCache`, `AclDataAccessException`, `AclService`, `AlreadyExistsException`, `AuditableAccessControlEntry`, `AuditableAcl`, `ChildrenExistException`, `MutableAcl`, `MutableAclService`, `NotFoundException`, `ObjectIdentity`, `ObjectIdentityGenerator`, `ObjectIdentityRetrievalStrategy`, `OwnershipAcl`, `Permission`, `PermissionGrantingStrategy`, `Sid`, `SidRetrievalStrategy`, `UnloadedSidException`

## spring-security-config

### Gap `org.springframework.security.config.annotation.authentication.configurers.ldap`, planned in roadmap/spring_security_core.md: LDAP (bind, password compare, Active Directory), once a Dart team LDAP client exists; a custom AuthenticationProvider today. (3)

- `org.springframework.security.config.annotation.authentication.configurers.ldap`: `LdapAuthenticationProviderConfigurer`, `LdapAuthenticationProviderConfigurer.ContextSourceBuilder`, `LdapAuthenticationProviderConfigurer.PasswordCompareConfigurer`

### Gap `org.springframework.security.config.annotation.authentication.configurers.provisioning.JdbcUserDetailsManagerConfigurer`, planned in roadmap/spring_security_core.md: Users in a database (JdbcUserDetailsManager, JdbcDaoImpl, groups). (1)

- `org.springframework.security.config.annotation.authentication.configurers.provisioning`: `JdbcUserDetailsManagerConfigurer`

### Gap `org.springframework.security.config.annotation.authorization.*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (@EnableMultiFactorAuthentication, AuthorizationManagerFactory, required factors). (2)

- `org.springframework.security.config.annotation.authorization`: `EnableMultiFactorAuthentication`, `MultiFactorCondition`

### Gap `org.springframework.security.config.annotation.web.builders.WebSecurity*`, planned in roadmap/spring_boot_starter_security.md: WebSecurityCustomizer (web.ignoring()); a chain with permitAll() and its own securityMatcher today. (2)

- `org.springframework.security.config.annotation.web.builders`: `WebSecurity`, `WebSecurity.IgnoredRequestConfigurer`

### Gap `org.springframework.security.config.annotation.web.configuration.WebSecurityCustomizer`, planned in roadmap/spring_boot_starter_security.md: WebSecurityCustomizer (web.ignoring()); a chain with permitAll() and its own securityMatcher today. (1)

- `org.springframework.security.config.annotation.web.configuration`: `WebSecurityCustomizer`

### Gap `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$CrossOrigin*`, planned in roadmap/spring_boot_starter_security.md: DSL methods and writers for Cross-Origin-Opener/Embedder/Resource-Policy; addHeaderWriter with a StaticHeadersWriter today. (3)

- `org.springframework.security.config.annotation.web.configurers`: `HeadersConfigurer.CrossOriginEmbedderPolicyConfig`, `HeadersConfigurer.CrossOriginOpenerPolicyConfig`, `HeadersConfigurer.CrossOriginResourcePolicyConfig`

### Gap `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$FeaturePolicyConfig`, planned in roadmap/spring_boot_starter_security.md: Feature-Policy, the older name of Permissions-Policy (planned as DSL methods). (1)

- `org.springframework.security.config.annotation.web.configurers`: `HeadersConfigurer.FeaturePolicyConfig`

### Gap `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$PermissionsPolicyConfig`, planned in roadmap/spring_boot_starter_security.md: DSL methods and writers for Permissions-Policy; addHeaderWriter with a StaticHeadersWriter today. (1)

- `org.springframework.security.config.annotation.web.configurers`: `HeadersConfigurer.PermissionsPolicyConfig`

### Gap `org.springframework.security.config.annotation.web.configurers.HttpsRedirectConfigurer`, planned in roadmap/spring_boot_starter_security.md: Redirect to HTTPS (redirectToHttps(), port mapping). (1)

- `org.springframework.security.config.annotation.web.configurers`: `HttpsRedirectConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.PasswordManagementConfigurer`, planned in roadmap/spring_boot_starter_security.md: The password change endpoint (passwordManagement(), /.well-known/change-password). (1)

- `org.springframework.security.config.annotation.web.configurers`: `PasswordManagementConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.PortMapperConfigurer*`, planned in roadmap/spring_boot_starter_security.md: Redirect to HTTPS (redirectToHttps(), port mapping). (2)

- `org.springframework.security.config.annotation.web.configurers`: `PortMapperConfigurer`, `PortMapperConfigurer.HttpPortMapping`

### Gap `org.springframework.security.*RememberMe*`, planned in roadmap/spring_boot_starter_security.md: Remember-me (rememberMe(), token-based and persistent). (1)

- `org.springframework.security.config.annotation.web.configurers`: `RememberMeConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.WebAuthnConfigurer`, planned in roadmap/spring_boot_starter_security.md: Passkeys (webAuthn()); needs COSE keys and CBOR attestation parsing. (1)

- `org.springframework.security.config.annotation.web.configurers`: `WebAuthnConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.X509Configurer`, planned in roadmap/spring_boot_starter_security.md: X.509 client certificates (x509()); the web starter asks for them, no filter turns them into a user. (1)

- `org.springframework.security.config.annotation.web.configurers`: `X509Configurer`

### Gap `org.springframework.security.config.annotation.web.configurers.oauth2.client.OAuth2ClientConfigurer*`, planned in roadmap/spring_boot_starter_security.md: oauth2Client(), the authorization code grant without a login. (2)

- `org.springframework.security.config.annotation.web.configurers.oauth2.client`: `OAuth2ClientConfigurer`, `OAuth2ClientConfigurer.AuthorizationCodeGrantConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.oauth2.client.OidcBackChannelLogoutHandler`, planned in roadmap/spring_boot_starter_security.md: OIDC back-channel logout (oidcLogout()). (1)

- `org.springframework.security.config.annotation.web.configurers.oauth2.client`: `OidcBackChannelLogoutHandler`

### Gap `org.springframework.security.config.annotation.web.configurers.oauth2.client.OidcLogoutConfigurer*`, planned in roadmap/spring_boot_starter_security.md: OIDC back-channel logout (oidcLogout()). (2)

- `org.springframework.security.config.annotation.web.configurers.oauth2.client`: `OidcLogoutConfigurer`, `OidcLogoutConfigurer.BackChannelLogoutConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource.OAuth2ResourceServerConfigurer$OpaqueTokenConfigurer`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (opaqueToken(), RFC 7662 introspection). (1)

- `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource`: `OAuth2ResourceServerConfigurer.OpaqueTokenConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource.OAuth2ResourceServerConfigurer$ProtectedResourceMetadataConfigurer`, planned in roadmap/spring_boot_starter_security.md: Protected resource metadata (RFC 9728), served by Spring 7's oauth2ResourceServer by default. (1)

- `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource`: `OAuth2ResourceServerConfigurer.ProtectedResourceMetadataConfigurer`

### Gap `org.springframework.security.config.annotation.web.configurers.ott.*`, planned in roadmap/spring_boot_starter_security.md: One-time token login (oneTimeTokenLogin(), magic links). (1)

- `org.springframework.security.config.annotation.web.configurers.ott`: `OneTimeTokenLoginConfigurer`

### Gap `org.springframework.security.config.annotation.web.socket.EnableWebSocketSecurity`, planned in roadmap/spring_boot_starter_security.md: Rules per WebSocket message (AuthorizationManager<Message<?>>); the handshake passes the chain today. (1)

- `org.springframework.security.config.annotation.web.socket`: `EnableWebSocketSecurity`

### Gap `org.springframework.security.config.crypto.RsaKeyConversionServicePostProcessor`, planned in roadmap/spring_boot_starter_security.md: RSA keys from PEM files (spring.security.oauth2.resourceserver.jwt.public-key-location). (1)

- `org.springframework.security.config.crypto`: `RsaKeyConversionServicePostProcessor`

### Gap `org.springframework.security.config.ldap`, planned in roadmap/spring_security_core.md: LDAP (bind, password compare, Active Directory), once a Dart team LDAP client exists; a custom AuthenticationProvider today. (4)

- `org.springframework.security.config.ldap`: `AbstractLdapAuthenticationManagerFactory`, `ContextSourceSettingPostProcessor`, `LdapBindAuthenticationManagerFactory`, `LdapPasswordComparisonAuthenticationManagerFactory`

### Gap `org.springframework.security.config.ldap.EmbeddedLdapServerContextSourceFactoryBean`, planned in roadmap/spring_security_core.md: LDAP (bind, password compare, Active Directory), once a Dart team LDAP client exists; a custom AuthenticationProvider today. (1)

- `org.springframework.security.config.ldap`: `EmbeddedLdapServerContextSourceFactoryBean`

### Gap `org.springframework.security.*Observation*`, planned in roadmap/spring_boot_starter_security.md: Observability of the filters and of authorization (Micrometer observations); the family's observation API is not used by security yet. (2)

- `org.springframework.security.config.observation`: `SecurityObservationSettings`, `SecurityObservationSettings.Builder`

### Found types with members missing (24)

- `org.springframework.security.config.Customizer`, 2 of 2: `customize`, `withDefaults`
- `org.springframework.security.config.annotation.web.builders.HttpSecurity`, 19 of 39: `addFilter`, `authenticationProvider`, `jee`, `oauth2AuthorizationServer`, `oauth2Client`, `oidcLogout`, `oneTimeTokenLogin`, `passwordManagement`, `portMapper`, `redirectToHttps`, `rememberMe`, `saml2Login`, `saml2Logout`, `saml2Metadata`, `securityMatchers`, `servletApi`, `setSharedObject`, `webAuthn`, `x509`
- `org.springframework.security.config.annotation.web.configurers.AnonymousConfigurer`, 7 of 7: `authenticationFilter`, `authenticationProvider`, `authorities`, `configure`, `init`, `key`, `principal`
- `org.springframework.security.config.annotation.web.configurers.AuthorizeHttpRequestsConfigurer`, 2 of 2: `configure`, `getRegistry`
- `org.springframework.security.config.annotation.web.configurers.AuthorizeHttpRequestsConfigurer$AuthorizationManagerRequestMatcherRegistry` (Dart `AuthorizeHttpRequestsConfigurer`), 1 of 1: `withObjectPostProcessor`
- `org.springframework.security.config.annotation.web.configurers.AuthorizeHttpRequestsConfigurer$AuthorizedUrl` (Dart `AuthorizedUrl`), 4 of 16: `getMatchers`, `hasVariable`, `not`, `rememberMe`
- `org.springframework.security.config.annotation.web.configurers.CorsConfigurer`, 2 of 3: `configure`, `preFlightRequestHandler`
- `org.springframework.security.config.annotation.web.configurers.CsrfConfigurer`, 4 of 7: `configure`, `requireCsrfProtectionMatcher`, `sessionAuthenticationStrategy`, `spa`
- `org.springframework.security.config.annotation.web.configurers.ExceptionHandlingConfigurer`, 5 of 7: `accessDeniedPage`, `configure`, `defaultAccessDeniedHandlerFor`, `defaultAuthenticationEntryPointFor`, `defaultDeniedHandlerForMissingAuthority`
- `org.springframework.security.config.annotation.web.configurers.FormLoginConfigurer`, 3 of 6: `failureForwardUrl`, `init`, `successForwardUrl`
- `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer`, 5 of 14: `configure`, `crossOriginEmbedderPolicy`, `crossOriginOpenerPolicy`, `crossOriginResourcePolicy`, `permissionsPolicyHeader`
- `org.springframework.security.config.annotation.web.configurers.HttpBasicConfigurer`, 4 of 6: `authenticationDetailsSource`, `configure`, `init`, `securityContextRepository`
- `org.springframework.security.config.annotation.web.configurers.LogoutConfigurer`, 7 of 14: `clearAuthentication`, `configure`, `defaultLogoutSuccessHandlerFor`, `getLogoutHandlers`, `init`, `logoutRequestMatcher`, `permitAll`
- `org.springframework.security.config.annotation.web.configurers.RequestCacheConfigurer`, 3 of 4: `configure`, `disable`, `init`
- `org.springframework.security.config.annotation.web.configurers.SecurityContextConfigurer`, 2 of 3: `configure`, `requireExplicitSave`
- `org.springframework.security.config.annotation.web.configurers.SessionManagementConfigurer`, 11 of 14: `addSessionAuthenticationStrategy`, `configure`, `enableSessionUrlRewriting`, `init`, `invalidSessionStrategy`, `invalidSessionUrl`, `requireExplicitAuthenticationStrategy`, `sessionAuthenticationErrorUrl`, `sessionAuthenticationFailureHandler`, `sessionAuthenticationStrategy`, `sessionConcurrency`
- `org.springframework.security.config.annotation.web.configurers.SessionManagementConfigurer$ConcurrencyControlConfigurer` (Dart `SessionManagementConfigurer`), 2 of 5: `expiredSessionStrategy`, `expiredUrl`
- `org.springframework.security.config.annotation.web.configurers.oauth2.client.OAuth2LoginConfigurer`, 4 of 13: `configure`, `init`, `oidcSessionRegistry`, `securityContextRepository`
- `org.springframework.security.config.annotation.web.configurers.oauth2.client.OAuth2LoginConfigurer$AuthorizationEndpointConfig` (Dart `AuthorizationEndpointConfig`), 1 of 4: `authorizationRedirectStrategy`
- `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource.OAuth2ResourceServerConfigurer`, 6 of 11: `authenticationConverter`, `authenticationManagerResolver`, `configure`, `init`, `opaqueToken`, `protectedResourceMetadata`
- `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource.OAuth2ResourceServerConfigurer$DPoPConfigurer` (Dart `DPoPConfigurer`), 4 of 5: `authenticationConverter`, `authenticationFailureHandler`, `authenticationSuccessHandler`, `requestMatcher`
- `org.springframework.security.config.annotation.web.configurers.oauth2.server.resource.OAuth2ResourceServerConfigurer$JwtConfigurer` (Dart `JwtConfigurer`), 1 of 4: `jwkSetUri`
- `org.springframework.security.config.http.SessionCreationPolicy`, 2 of 4: `ALWAYS`, `NEVER`
- `org.springframework.security.config.oauth2.client.CommonOAuth2Provider`, 1 of 6: `X`

### Left out

- **differs** (256)
  - `org.springframework.security.config.BeanIds` (1, decided (docs/security-spring-comparison.md)): The XML namespace's bean names; the port is configured in Dart code and properties.
  - `org.springframework.security.config.*BeanDefinitionParser*` (34, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.Elements` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.ObjectPostProcessor` (1, proposed): Post-processes the filters the configurers build; the port's configurers take the objects themselves (handlers, repositories, managers).
  - `org.springframework.security.config.SecurityNamespaceHandler` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.annotation.AlreadyBuiltException` (1, proposed): Building HttpSecurity twice throws a StateError.
  - `org.springframework.security.config.annotation.SecurityBuilder` (1, proposed): HttpSecurity is a concrete builder whose methods take Customizer closures; reusable configuration is a Dart function over HttpSecurity (no configurer SPI, apply or with).
  - `org.springframework.security.config.annotation.SecurityConfigurer` (1, proposed): HttpSecurity is a concrete builder whose methods take Customizer closures; reusable configuration is a Dart function over HttpSecurity (no configurer SPI, apply or with).
  - `org.springframework.security.config.annotation.SecurityConfigurerAdapter` (1, proposed): HttpSecurity is a concrete builder whose methods take Customizer closures; reusable configuration is a Dart function over HttpSecurity (no configurer SPI, apply or with).
  - `org.springframework.security.config.annotation.authentication.ProviderManagerBuilder` (1, proposed): The AuthenticationManager comes from beans (a UserDetailsService and PasswordEncoder give a DaoAuthenticationProvider; AuthenticationProvider beans) or HttpSecurity.authenticationManager / userDetailsService; no builder.
  - `org.springframework.security.config.annotation.authentication.builders.*` (1, proposed): The AuthenticationManager comes from beans (a UserDetailsService and PasswordEncoder give a DaoAuthenticationProvider; AuthenticationProvider beans) or HttpSecurity.authenticationManager / userDetailsService; no builder.
  - `org.springframework.security.config.annotation.authentication.configuration.*` (3, proposed): The AuthenticationManager comes from beans (a UserDetailsService and PasswordEncoder give a DaoAuthenticationProvider; AuthenticationProvider beans) or HttpSecurity.authenticationManager / userDetailsService; the core auto-configuration does what AuthenticationConfiguration does.
  - `org.springframework.security.config.annotation.authentication.configurers.provisioning.*` (3, proposed): The AuthenticationManager comes from beans (an InMemoryUserDetailsManager or another UserDetailsService); no builder.
  - `org.springframework.security.config.annotation.authentication.configurers.userdetails.*` (4, proposed): The AuthenticationManager comes from beans (a UserDetailsService and PasswordEncoder give a DaoAuthenticationProvider); no builder.
  - `org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity` (1, proposed): Method security is always on with the core; no annotation turns it on.
  - `org.springframework.security.*Reactive*` (2, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.config.annotation.web.*Dsl` (54, decided (docs/security-spring-comparison.md)): The Kotlin DSL; in Dart HttpSecurity's own methods take closures (Customizer), the same shape.
  - `org.springframework.security.config.annotation.web.*Dsl$*` (7, decided (docs/security-spring-comparison.md)): The Kotlin DSL; in Dart HttpSecurity's own methods take closures (Customizer), the same shape.
  - `org.springframework.security.config.annotation.web.HttpSecurityBuilder` (1, proposed): HttpSecurity is a concrete builder whose methods take Customizer closures; reusable configuration is a Dart function over HttpSecurity (no configurer SPI, apply or with).
  - `org.springframework.security.config.annotation.web.*DslKt` (1, decided (docs/security-spring-comparison.md)): The Kotlin DSL; in Dart HttpSecurity's own methods take closures (Customizer), the same shape.
  - `org.springframework.security.config.annotation.web.*SecurityMarker` (7, decided (docs/security-spring-comparison.md)): The Kotlin DSL; in Dart HttpSecurity's own methods take closures (Customizer), the same shape.
  - `org.springframework.security.config.annotation.web.builders.HttpSecurity$RequestMatcherConfigurer` (1, proposed): HttpSecurity.securityMatcher(patterns) and securityMatcherOf(matcher) choose the requests of a chain.
  - `org.springframework.security.config.annotation.web.configuration.EnableWebSecurity` (1, proposed): The starter's auto-configuration builds the filter chain from the SecurityFilterChain beans; no annotation turns it on.
  - `org.springframework.security.config.annotation.web.configuration.OAuth2AuthorizationServerConfiguration` (1, decided (docs/security-spring-comparison.md)): An authorization server; use an identity provider (Keycloak, Auth0, ...).
  - `org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer` (1, proposed): HttpSecurity is a concrete builder whose methods take Customizer closures; a custom DSL is a Dart function over HttpSecurity (no http.with(configurer)).
  - `org.springframework.security.config.annotation.web.configurers.AuthorizeHttpRequestsConfigurer$AuthorizedUrl$AuthorizedUrlVariable` (1, proposed): AuthorizedUrl.access(manager) gets the rule's path variables (context.variables) to compare with the user.
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$CacheControlConfig` (1, proposed): HeadersConfigurer's methods take the value directly (cacheControl(enabled:)).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$ContentSecurityPolicyConfig` (1, proposed): HeadersConfigurer's methods take the value directly (contentSecurityPolicy(policy)); the report-only form is a gap (ContentSecurityPolicyHeaderWriter).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$ContentTypeOptionsConfig` (1, proposed): HeadersConfigurer's methods take the value directly (contentTypeOptions(enabled:)).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$FrameOptionsConfig` (1, proposed): HeadersConfigurer's methods take the value directly (frameOptions(XFrameOptionsMode)).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$HstsConfig` (1, proposed): HeadersConfigurer's methods take the value directly (httpStrictTransportSecurity(HstsHeaderWriter)).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$ReferrerPolicyConfig` (1, proposed): HeadersConfigurer's methods take the value directly (referrerPolicy(policy)).
  - `org.springframework.security.config.annotation.web.configurers.HeadersConfigurer$XXssConfig` (1, proposed): HeadersConfigurer's methods take the value directly (xssProtection(enabled:)).
  - `org.springframework.security.config.annotation.web.configurers.SessionManagementConfigurer$SessionFixationConfigurer` (1, proposed): sessionFixation(changeSessionId:) gives a new session id at login or none; migrateSession and newSession are not offered.
  - `org.springframework.security.config.annotation.web.configurers.oauth2.server.authorization` (16, decided (docs/security-spring-comparison.md)): An authorization server; use an identity provider (Keycloak, Auth0, ...).
  - `org.springframework.security.config.annotation.web.configurers.saml2` (5, decided (docs/security-spring-comparison.md)): SAML 2.0.
  - `org.springframework.security.config.annotation.web.reactive.*` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.config.*FactoryBean` (7, decided (docs/security-spring-comparison.md)): FactoryBeans of the XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.authentication` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.core.userdetails.*` (2, proposed): Users read from a properties resource; the port's users come from spring.security.user.*, an InMemoryUserDetailsManager or a UserDetailsService bean.
  - `org.springframework.security.config.debug.*` (1, proposed): The security filters log what they do at the debug level; no debug filter.
  - `org.springframework.security.config.http.AuthorizationFilterParser$*` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.http.DefaultFilterChainValidator` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.*BeanDefinitionDecorator*` (2, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.http.MatcherType` (1, decided (docs/security-spring-comparison.md)): The XML namespace; the port is configured in Dart code and properties.
  - `org.springframework.security.config.provisioning.*` (1, proposed): Users read from a properties resource; the port's users come from spring.security.user.*, an InMemoryUserDetailsManager or a UserDetailsService bean.
  - `org.springframework.security.config.web.server.*` (77, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
- **jvm** (3)
  - `org.springframework.security.config.ThrowingCustomizer` (1, proposed): A Customizer that throws checked exceptions; Dart has no checked exceptions (Customizer serves).
  - `org.springframework.security.config.annotation.web.configurers.JeeConfigurer` (1, proposed): Java EE container authentication (the servlet container's roles).
  - `org.springframework.security.config.annotation.web.configurers.ServletApiConfigurer` (1, proposed): The servlet API's request wrapper (isUserInRole, login, logout); the port's SecurityContextHolderAwareRequestFilter is always on (request.principal).
- **internal** (9)
  - `org.springframework.security.config.annotation.AbstractConfiguredSecurityBuilder` (1, proposed): The base of Spring's builders; HttpSecurity is one concrete class.
  - `org.springframework.security.config.annotation.AbstractSecurityBuilder` (1, proposed): The base of Spring's builders; HttpSecurity is one concrete class.
  - `org.springframework.security.config.annotation.configuration.ObjectPostProcessorConfiguration` (1, proposed): The bean of ObjectPostProcessor; Spring's configuration plumbing.
  - `org.springframework.security.config.annotation.web.AbstractRequestMatcherRegistry` (1, proposed): The base of the request-matcher registries; AuthorizeHttpRequestsConfigurer has the requestMatchers methods itself.
  - `org.springframework.security.config.annotation.web.WebSecurityConfigurer` (1, proposed): The SPI of WebSecurity's configurers, Spring's configuration plumbing.
  - `org.springframework.security.config.annotation.web.configuration.AutowiredWebSecurityConfigurersIgnoreParents` (1, proposed): Spring's configuration plumbing behind @EnableWebSecurity.
  - `org.springframework.security.config.annotation.web.configuration.WebSecurityConfiguration` (1, proposed): Spring's configuration class behind @EnableWebSecurity; the starter's auto-configuration does it.
  - `org.springframework.security.config.annotation.web.configurers.AbstractAuthenticationFilterConfigurer` (1, proposed): The base of the login configurers; FormLoginConfigurer and OAuth2LoginConfigurer have their methods themselves.
  - `org.springframework.security.config.annotation.web.configurers.DefaultLoginPageConfigurer` (1, proposed): Adds the generated login page; HttpSecurity adds DefaultLoginPageGeneratingFilter itself.
- **generator** (1)
  - `org.springframework.security.config.annotation.method.configuration.MethodSecurityAdvisorRegistrar$*` (1, proposed): Registers the method interceptors as advisors; the generator writes the proxies at build time.
- **integration** (9)
  - `org.springframework.security.config.annotation.rsocket` (9, proposed): RSocket, a protocol the port has no client or server for.

## spring-security-core

### Gap `org.springframework.security.access.AuthorizationServiceException`, planned in unplanned: The exception of an authorization that could not be decided because of an error. (1)

- `org.springframework.security.access`: `AuthorizationServiceException`

### Gap `org.springframework.security.access.PermissionCacheOptimizer`, planned in roadmap/spring_security_core.md: Domain object ACLs (loads the ACLs of a filtered collection at once). (1)

- `org.springframework.security.access`: `PermissionCacheOptimizer`

### Gap `org.springframework.security.access.hierarchicalroles.RoleHierarchyAuthoritiesMapper`, planned in unplanned: A GrantedAuthoritiesMapper that expands the role hierarchy. (1)

- `org.springframework.security.access.hierarchicalroles`: `RoleHierarchyAuthoritiesMapper`

### Gap `org.springframework.security.authentication.AuthenticationDetailsSource`, planned in unplanned: A pluggable source of the authentication details; the login filters make WebAuthenticationDetails themselves. (1)

- `org.springframework.security.authentication`: `AuthenticationDetailsSource`

### Gap `org.springframework.security.authentication.AuthenticationManagerResolver`, planned in roadmap/spring_boot_starter_security.md: An AuthenticationManager chosen per request, the base of multi-tenancy (several issuers). (1)

- `org.springframework.security.authentication`: `AuthenticationManagerResolver`

### Gap `org.springframework.security.*Observation*`, planned in roadmap/spring_boot_starter_security.md: Observability of the filters and of authorization (Micrometer observations); the family's observation API is not used by security yet. (7)

- `org.springframework.security.authentication`: `AuthenticationObservationContext`, `AuthenticationObservationConvention`, `ObservationAuthenticationManager`
- `org.springframework.security.authorization`: `AuthorizationObservationContext`, `AuthorizationObservationConvention`, `ObservationAuthorizationManager`
- `org.springframework.security.core.context`: `ObservationSecurityContextChangedListener`

### Gap `org.springframework.security.authentication.CachingUserDetailsService`, planned in unplanned: A cache of loaded users (UserCache); not in the comparison doc. (1)

- `org.springframework.security.authentication`: `CachingUserDetailsService`

### Gap `org.springframework.security.*RememberMe*`, planned in roadmap/spring_boot_starter_security.md: Remember-me (rememberMe(), token-based and persistent). (3)

- `org.springframework.security.authentication`: `RememberMeAuthenticationProvider`, `RememberMeAuthenticationToken`, `RememberMeAuthenticationToken.Builder`

### Gap `org.springframework.security.authentication.TestingAuthenticationProvider`, planned in unplanned: The provider that accepts TestingAuthenticationToken; the token exists. (1)

- `org.springframework.security.authentication`: `TestingAuthenticationProvider`

### Gap `org.springframework.security.authentication.event.LoggerListener`, planned in unplanned: Logs every authentication event. (1)

- `org.springframework.security.authentication.event`: `LoggerListener`

### Gap `org.springframework.security.authentication.ott`, planned in roadmap/spring_boot_starter_security.md: One-time token login (oneTimeTokenLogin(), magic links). (11)

- `org.springframework.security.authentication.ott`: `DefaultOneTimeToken`, `GenerateOneTimeTokenRequest`, `InMemoryOneTimeTokenService`, `InvalidOneTimeTokenException`, `JdbcOneTimeTokenService`, `OneTimeToken`, `OneTimeTokenAuthentication`, `OneTimeTokenAuthentication.Builder`, `OneTimeTokenAuthenticationProvider`, `OneTimeTokenAuthenticationToken`, `OneTimeTokenService`

### Gap `org.springframework.security.authentication.password`, planned in roadmap/spring_security_core.md: Compromised password checking (CompromisedPasswordChecker, Have I Been Pwned). (3)

- `org.springframework.security.authentication.password`: `CompromisedPasswordChecker`, `CompromisedPasswordDecision`, `CompromisedPasswordException`

### Gap `org.springframework.security.authorization.AllRequiredFactorsAuthorizationManager*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (required factors). (2)

- `org.springframework.security.authorization`: `AllRequiredFactorsAuthorizationManager`, `AllRequiredFactorsAuthorizationManager.Builder`

### Gap `org.springframework.security.authorization.AuthorizationEventPublisher`, planned in roadmap/spring_security_core.md: Authorization events (AuthorizationDeniedEvent), for audit logs. (1)

- `org.springframework.security.authorization`: `AuthorizationEventPublisher`

### Gap `org.springframework.security.authorization.AuthorizationManagerFactor*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (AuthorizationManagerFactory, AuthorizationManagerFactories.multiFactor()). (3)

- `org.springframework.security.authorization`: `AuthorizationManagerFactories`, `AuthorizationManagerFactories.AdditionalRequiredFactorsBuilder`, `AuthorizationManagerFactory`

### Gap `org.springframework.security.authorization.AuthorizationProxyFactory`, planned in roadmap/spring_security_core.md: @AuthorizeReturnObject (secured proxies of returned objects). (1)

- `org.springframework.security.authorization`: `AuthorizationProxyFactory`

### Gap `org.springframework.security.authorization.ConditionalAuthorizationManager*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (a factor required only when a condition holds). (2)

- `org.springframework.security.authorization`: `ConditionalAuthorizationManager`, `ConditionalAuthorizationManager.Builder`

### Gap `org.springframework.security.authorization.DefaultAuthorizationManagerFactory`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (AuthorizationManagerFactory). (1)

- `org.springframework.security.authorization`: `DefaultAuthorizationManagerFactory`

### Gap `org.springframework.security.authorization.FactorAuthorizationDecision`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (the decision naming the missing factors). (1)

- `org.springframework.security.authorization`: `FactorAuthorizationDecision`

### Gap `org.springframework.security.authorization.*RequiredAuthorities*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (authorities required per user). (3)

- `org.springframework.security.authorization`: `MapRequiredAuthoritiesRepository`, `RequiredAuthoritiesAuthorizationManager`, `RequiredAuthoritiesRepository`

### Gap `org.springframework.security.authorization.RequiredFactor*`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (required factors). (3)

- `org.springframework.security.authorization`: `RequiredFactor`, `RequiredFactor.Builder`, `RequiredFactorError`

### Gap `org.springframework.security.authorization.SpringAuthorizationEventPublisher`, planned in roadmap/spring_security_core.md: Authorization events (AuthorizationDeniedEvent), for audit logs. (1)

- `org.springframework.security.authorization`: `SpringAuthorizationEventPublisher`

### Gap `org.springframework.security.authorization.event.*`, planned in roadmap/spring_security_core.md: Authorization events (AuthorizationDeniedEvent), for audit logs. (3)

- `org.springframework.security.authorization.event`: `AuthorizationDeniedEvent`, `AuthorizationEvent`, `AuthorizationGrantedEvent`

### Gap `org.springframework.security.authorization.method.AuthorizationAdvisorProxyFactory*`, planned in roadmap/spring_security_core.md: @AuthorizeReturnObject (secured proxies of returned objects). (2)

- `org.springframework.security.authorization.method`: `AuthorizationAdvisorProxyFactory`, `AuthorizationAdvisorProxyFactory.TargetVisitor`

### Gap `org.springframework.security.authorization.method.AuthorizationProxy`, planned in roadmap/spring_security_core.md: @AuthorizeReturnObject (secured proxies of returned objects). (1)

- `org.springframework.security.authorization.method`: `AuthorizationProxy`

### Gap `org.springframework.security.authorization.method.AuthorizeReturnObject*`, planned in roadmap/spring_security_core.md: @AuthorizeReturnObject (secured proxies of returned objects). (2)

- `org.springframework.security.authorization.method`: `AuthorizeReturnObject`, `AuthorizeReturnObjectMethodInterceptor`

### Gap `org.springframework.security.authorization.method.HandleAuthorizationDenied`, planned in roadmap/spring_security_core.md: @HandleAuthorizationDenied (a fallback value instead of a 403). (1)

- `org.springframework.security.authorization.method`: `HandleAuthorizationDenied`

### Gap `org.springframework.security.authorization.method.*MethodAuthorizationDeniedHandler`, planned in roadmap/spring_security_core.md: @HandleAuthorizationDenied (a fallback value instead of a 403). (3)

- `org.springframework.security.authorization.method`: `MethodAuthorizationDeniedHandler`, `NullReturningMethodAuthorizationDeniedHandler`, `ThrowingMethodAuthorizationDeniedHandler`

### Gap `org.springframework.security.authorization.method.MethodInvocationResult`, planned in roadmap/spring_security_core.md: @HandleAuthorizationDenied (the denied call and its result). (1)

- `org.springframework.security.authorization.method`: `MethodInvocationResult`

### Gap `org.springframework.security.converter.RsaKeyConverters`, planned in roadmap/spring_boot_starter_security.md: RSA keys from PEM files (spring.security.oauth2.resourceserver.jwt.public-key-location); the port's keys are built from their numbers or a JWK Set. (1)

- `org.springframework.security.converter`: `RsaKeyConverters`

### Gap `org.springframework.security.core.SpringSecurityMessageSource`, planned in roadmap/spring_security_core.md: Localized messages; English only today. (1)

- `org.springframework.security.core`: `SpringSecurityMessageSource`

### Gap `org.springframework.security.core.Transient`, planned in unplanned: @Transient: an authentication that is never kept in the session (TransientSecurityContext). (1)

- `org.springframework.security.core`: `Transient`

### Gap `org.springframework.security.core.annotation.AnnotationTemplateExpressionDefaults`, planned in roadmap/spring_security_core.md: Annotation templates with parameters ({value}); a const class that extends PreAuthorize works as a fixed composed annotation. (1)

- `org.springframework.security.core.annotation`: `AnnotationTemplateExpressionDefaults`

### Gap `org.springframework.security.core.annotation.ExpressionTemplateValueProvider`, planned in roadmap/spring_security_core.md: Annotation templates with parameters ({value}). (1)

- `org.springframework.security.core.annotation`: `ExpressionTemplateValueProvider`

### Gap `org.springframework.security.core.authority.GrantedAuthoritiesContainer`, planned in roadmap/spring_boot_starter_security.md: Pre-authentication (the authorities a pre-authenticating container or proxy hands over). (1)

- `org.springframework.security.core.authority`: `GrantedAuthoritiesContainer`

### Gap `org.springframework.security.core.authority.mapping.SimpleAuthorityMapper`, planned in unplanned: A GrantedAuthoritiesMapper that adds the ROLE_ prefix and changes case. (1)

- `org.springframework.security.core.authority.mapping`: `SimpleAuthorityMapper`

### Gap `org.springframework.security.core.context.TransientSecurityContext`, planned in unplanned: A security context for one request, never saved in the session. (1)

- `org.springframework.security.core.context`: `TransientSecurityContext`

### Gap `org.springframework.security.core.session.*`, planned in unplanned: Session lifecycle events (created, destroyed, id changed); the web starter publishes none. (4)

- `org.springframework.security.core.session`: `AbstractSessionEvent`, `SessionCreationEvent`, `SessionDestroyedEvent`, `SessionIdChangedEvent`

### Gap `org.springframework.security.core.token`, planned in unplanned: Signed random tokens (TokenService, KeyBasedPersistenceTokenService); not in the comparison doc. (6)

- `org.springframework.security.core.token`: `DefaultToken`, `KeyBasedPersistenceTokenService`, `SecureRandomFactoryBean`, `Sha512DigestUtils`, `Token`, `TokenService`

### Gap `org.springframework.security.core.userdetails.AuthenticationUserDetailsService`, planned in roadmap/spring_boot_starter_security.md: Pre-authentication (loads the user of a pre-authenticated token). (1)

- `org.springframework.security.core.userdetails`: `AuthenticationUserDetailsService`

### Gap `org.springframework.security.core.userdetails.UserCache`, planned in unplanned: A cache of loaded users (UserCache); not in the comparison doc. (1)

- `org.springframework.security.core.userdetails`: `UserCache`

### Gap `org.springframework.security.core.userdetails.UserDetailsByNameServiceWrapper`, planned in roadmap/spring_boot_starter_security.md: Pre-authentication (a UserDetailsService as an AuthenticationUserDetailsService). (1)

- `org.springframework.security.core.userdetails`: `UserDetailsByNameServiceWrapper`

### Gap `org.springframework.security.core.userdetails.cache`, planned in unplanned: A cache of loaded users (UserCache); not in the comparison doc. (2)

- `org.springframework.security.core.userdetails.cache`: `NullUserCache`, `SpringCacheBasedUserCache`

### Gap `org.springframework.security.core.userdetails.jdbc`, planned in roadmap/spring_security_core.md: Users in a database (JdbcDaoImpl). (1)

- `org.springframework.security.core.userdetails.jdbc`: `JdbcDaoImpl`

### Gap `org.springframework.security.jackson.*`, planned in roadmap/spring_boot_starter_security.md: JSON forms of the security types, which a shared session store needs (planned with it); the port's sessions live in memory. (4)

- `org.springframework.security.jackson`: `CoreJacksonModule`, `SecurityJacksonModule`, `SecurityJacksonModules`, `SimpleGrantedAuthorityMixin`

### Gap `org.springframework.security.provisioning.GroupManager`, planned in roadmap/spring_security_core.md: Users in a database (the groups of JdbcUserDetailsManager). (1)

- `org.springframework.security.provisioning`: `GroupManager`

### Gap `org.springframework.security.provisioning.JdbcUserDetailsManager`, planned in roadmap/spring_security_core.md: Users in a database (JdbcUserDetailsManager); a UserDetailsService over a repository of the data starter works today. (1)

- `org.springframework.security.provisioning`: `JdbcUserDetailsManager`

### Gap `org.springframework.security.util.matcher.*`, planned in roadmap/spring_boot_starter_security.md: An IP address matcher (hasIpAddress, InetAddressMatcher); a custom RequestMatcher today. (3)

- `org.springframework.security.util.matcher`: `InetAddressMatcher`, `InetAddressMatchers`, `InetAddressMatchers.Builder`

### Found types with members missing (33)

- `org.springframework.security.access.expression.SecurityExpressionHandler` (Dart `MethodSecurityExpressionHandler`), 1 of 2: `getExpressionParser`
- `org.springframework.security.access.expression.SecurityExpressionOperations` (Dart `MethodSecurityExpressionRoot`), 2 of 12: `denyAll`, `permitAll`
- `org.springframework.security.access.expression.SecurityExpressionRoot` (Dart `MethodSecurityExpressionRoot`), 8 of 22: `admin`, `create`, `delete`, `denyAll`, `permitAll`, `read`, `setAuthorizationManagerFactory`, `write`
- `org.springframework.security.access.expression.method.DefaultMethodSecurityExpressionHandler` (Dart `MethodSecurityExpressionHandler`), 8 of 9: `createEvaluationContextInternal`, `createSecurityExpressionRoot`, `filter`, `getParameterNameDiscoverer`, `logger`, `setParameterNameDiscoverer`, `setPermissionCacheOptimizer`, `setReturnObject`
- `org.springframework.security.access.expression.method.MethodSecurityExpressionHandler`, 2 of 2: `filter`, `setReturnObject`
- `org.springframework.security.access.expression.method.MethodSecurityExpressionOperations` (Dart `MethodSecurityExpressionRoot`), 1 of 5: `getThis`
- `org.springframework.security.authentication.AccountStatusUserDetailsChecker`, 2 of 3: `messages`, `setMessageSource`
- `org.springframework.security.authentication.AuthenticationTrustResolverImpl`, 2 of 4: `setAnonymousClass`, `setRememberMeClass`
- `org.springframework.security.authentication.DefaultAuthenticationEventPublisher`, 3 of 5: `setAdditionalExceptionMappings`, `setApplicationEventPublisher`, `setDefaultAuthenticationFailureEvent`
- `org.springframework.security.authentication.ProviderManager`, 4 of 8: `afterPropertiesSet`, `messages`, `setAuthenticationEventPublisher`, `setMessageSource`
- `org.springframework.security.authentication.dao.DaoAuthenticationProvider`, 5 of 9: `additionalAuthenticationChecks`, `createSuccessAuthentication`, `doAfterPropertiesSet`, `retrieveUser`, `setCompromisedPasswordChecker`
- `org.springframework.security.authentication.event.InteractiveAuthenticationSuccessEvent`, 1 of 1: `getGeneratedBy`
- `org.springframework.security.authorization.AllAuthoritiesAuthorizationManager`, 1 of 5: `hasAllPrefixedAuthorities`
- `org.springframework.security.authorization.AuthenticatedAuthorizationManager`, 2 of 6: `rememberMe`, `setTrustResolver`
- `org.springframework.security.authorization.AuthorizationDeniedException`, 2 of 2: `getAuthorizationResult`, `isGranted`
- `org.springframework.security.authorization.AuthorizationManager`, 1 of 2: `verify`
- `org.springframework.security.authorization.method.AuthorizationManagerAfterMethodInterceptor` (Dart `MethodSecurityInterceptor`), 8 of 9: `getAdvice`, `getOrder`, `getPointcut`, `isPerInstance`, `postAuthorize`, `setAuthorizationEventPublisher`, `setOrder`, `setSecurityContextHolderStrategy`
- `org.springframework.security.authorization.method.AuthorizationManagerBeforeMethodInterceptor` (Dart `MethodSecurityInterceptor`), 10 of 11: `getAdvice`, `getOrder`, `getPointcut`, `isPerInstance`, `jsr250`, `preAuthorize`, `secured`, `setAuthorizationEventPublisher`, `setOrder`, `setSecurityContextHolderStrategy`
- `org.springframework.security.core.Authentication` (Dart `AuthorityAuthorizationManager`), 6 of 7: `getCredentials`, `getDetails`, `getPrincipal`, `isAuthenticated`, `setAuthenticated`, `toBuilder`
- `org.springframework.security.core.annotation.AuthenticationPrincipal`, 1 of 2: `expression`
- `org.springframework.security.core.annotation.CurrentSecurityContext`, 2 of 2: `errorOnInvalidType`, `expression`
- `org.springframework.security.core.context.ListeningSecurityContextHolderStrategy`, 2 of 6: `getDeferredContext`, `setDeferredContext`
- `org.springframework.security.core.context.SecurityContextChangedEvent`, 1 of 4: `NO_CONTEXT`
- `org.springframework.security.core.context.SecurityContextHolder`, 8 of 14: `MODE_GLOBAL`, `MODE_INHERITABLETHREADLOCAL`, `MODE_THREADLOCAL`, `SYSTEM_PROPERTY`, `getDeferredContext`, `getInitializeCount`, `setDeferredContext`, `setStrategyName`
- `org.springframework.security.core.context.SecurityContextHolderStrategy`, 2 of 6: `getDeferredContext`, `setDeferredContext`
- `org.springframework.security.core.session.SessionInformation`, 3 of 6: `expireNow`, `isExpired`, `refreshLastRequest`
- `org.springframework.security.core.session.SessionRegistry`, 4 of 6: `getAllPrincipals`, `getSessionInformation`, `refreshLastRequest`, `removeSessionInformation`
- `org.springframework.security.core.session.SessionRegistryImpl`, 6 of 8: `getAllPrincipals`, `getSessionInformation`, `logger`, `onApplicationEvent`, `refreshLastRequest`, `removeSessionInformation`
- `org.springframework.security.core.userdetails.User`, 1 of 11: `builder`
- `org.springframework.security.core.userdetails.UserDetailsPasswordService`, 1 of 2: `NOOP`
- `org.springframework.security.core.userdetails.UsernameNotFoundException`, 2 of 2: `fromUsername`, `getName`
- `org.springframework.security.provisioning.InMemoryUserDetailsManager`, 4 of 10: `changePassword`, `logger`, `setAuthenticationManager`, `setSecurityContextHolderStrategy`
- `org.springframework.security.provisioning.UserDetailsManager`, 1 of 5: `changePassword`

### Left out

- **internal** (8)
  - `org.springframework.security.access.expression.AbstractSecurityExpressionHandler` (1, proposed): The base of the expression handlers; MethodSecurityExpressionHandler has its settings itself.
  - `org.springframework.security.access.expression.ExpressionUtils` (1, proposed): Evaluates a boolean expression; MethodSecurityExpressionHandler does it.
  - `org.springframework.security.authentication.AnonymousAuthenticationProvider` (1, proposed): Checks the key of anonymous tokens; the port's AnonymousAuthenticationFilter makes the token directly.
  - `org.springframework.security.authorization.AuthoritiesAuthorizationManager` (1, proposed): The delegate of AuthorityAuthorizationManager; the port's AuthorityAuthorizationManager checks the authorities itself.
  - `org.springframework.security.authorization.ExpressionAuthorizationDecision` (1, proposed): A decision carrying the expression; the port's AuthorizationDeniedException names the denied expression.
  - `org.springframework.security.context.DelegatingApplicationListener` (1, proposed): Relays application events to listeners Spring's session concurrency registers; the port's registry asks the repository.
  - `org.springframework.security.core.context.DeferredSecurityContext` (1, proposed): A context loaded on first use; the port's AuthorizationManager.authorize takes an Authentication Function().
  - `org.springframework.security.util.InMemoryResource` (1, proposed): A Spring Resource over bytes, used by Spring's own code.
- **differs** (46)
  - `org.springframework.security.access.hierarchicalroles.CycleInRoleHierarchyException` (1, proposed): A cycle in the role hierarchy throws an ArgumentError.
  - `org.springframework.security.access.hierarchicalroles.RoleHierarchyUtils` (1, proposed): RoleHierarchyImpl.fromHierarchy and RoleHierarchyImpl's builder build the hierarchy.
  - `org.springframework.security.*Reactive*` (30, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.authentication.dao.AbstractUserDetailsAuthenticationProvider` (1, proposed): A custom provider implements AuthenticationProvider; DaoAuthenticationProvider has the user-details checks itself, no base class shares them.
  - `org.springframework.security.authentication.event.AuthenticationFailureProxyUntrustedEvent` (1, decided (docs/security-spring-comparison.md)): The failure of an untrusted CAS proxy ticket; CAS is out (OpenID Connect covers single sign-on).
  - `org.springframework.security.concurrent` (5, proposed): Executors that carry the context to other threads; the port keeps the context in the Zone, which follows await and timers.
  - `org.springframework.security.core.context.SecurityContextHolderThreadLocalAccessor` (1, proposed): Micrometer's context propagation of the ThreadLocal; the port keeps the context in the Zone, which follows await and timers.
  - `org.springframework.security.core.userdetails.memory` (2, proposed): Users written as properties text; the port's users come from spring.security.user.*, an InMemoryUserDetailsManager or a UserDetailsService bean.
  - `org.springframework.security.scheduling` (2, proposed): Executors that carry the context to other threads; the port keeps the context in the Zone, which follows await and timers.
  - `org.springframework.security.task` (2, proposed): Executors that carry the context to other threads; the port keeps the context in the Zone, which follows await and timers.
- **generator** (19)
  - `org.springframework.security.aot` (5, proposed): Hints for GraalVM native images; the generator is the port's ahead-of-time step.
  - `org.springframework.security.authorization.method.AuthorizationAdvisor` (1, proposed): Method interceptors as AOP advisors; the generator writes the proxies at build time and MethodSecurityInterceptor runs the rules.
  - `org.springframework.security.authorization.method.AuthorizationInterceptorsOrder` (1, proposed): The order of the method interceptors among advisors; the generator orders the proxies (the security interceptor's order is a constant of the core).
  - `org.springframework.security.authorization.method.Jsr250AuthorizationManager` (1, proposed): Reads the annotation at each call; the generator reads @RolesAllowed, @PermitAll and @DenyAll at build time and MethodSecurityInterceptor runs them.
  - `org.springframework.security.authorization.method.MethodExpressionAuthorizationManager` (1, proposed): An expression rule for a method call; the generator reads the annotations' expressions at build time and MethodSecurityInterceptor evaluates them.
  - `org.springframework.security.authorization.method.PostAuthorizeAuthorizationManager` (1, proposed): Reads the annotation at each call; the generator reads @PostAuthorize at build time and MethodSecurityInterceptor runs it.
  - `org.springframework.security.authorization.method.PostFilterAuthorizationMethodInterceptor` (1, proposed): The generator reads @PostFilter at build time and MethodSecurityInterceptor runs it.
  - `org.springframework.security.authorization.method.PreAuthorizeAuthorizationManager` (1, proposed): Reads the annotation at each call; the generator reads @PreAuthorize at build time and MethodSecurityInterceptor runs it.
  - `org.springframework.security.authorization.method.PreFilterAuthorizationMethodInterceptor` (1, proposed): The generator reads @PreFilter at build time and MethodSecurityInterceptor runs it.
  - `org.springframework.security.authorization.method.SecuredAuthorizationManager` (1, proposed): Reads the annotation at each call; the generator reads @Secured at build time and MethodSecurityInterceptor runs it.
  - `org.springframework.security.core.annotation.SecurityAnnotationScanner*` (2, proposed): Finds the security annotations by reflection; the generator reads them at build time.
  - `org.springframework.security.core.parameters` (3, proposed): Parameter names for expressions (@P); the generator reads them from the source at build time.
- **jvm** (26)
  - `org.springframework.security.authentication.jaas` (17, decided (docs/security-spring-comparison.md)): JAAS, a Java platform API.
  - `org.springframework.security.core.SpringSecurityCoreVersion` (1, proposed): The serialVersionUID of Java serialization and a check of the jars' versions.
  - `org.springframework.security.core.authority.mapping.*Attributes*` (5, proposed): The Java EE container's roles mapped to authorities.
  - `org.springframework.security.util` (3, proposed): Reflection helpers (fields, MethodInvocation) of Spring's own code.

## spring-security-crypto

### Gap `org.springframework.security.crypto.bcrypt`, planned in roadmap/spring_security_core.md: BCrypt ({bcrypt}, Spring's default), only once a vetted Dart implementation exists. (3)

- `org.springframework.security.crypto.bcrypt`: `BCrypt`, `BCryptPasswordEncoder`, `BCryptPasswordEncoder.BCryptVersion`

### Gap `org.springframework.security.crypto.encrypt`, planned in unplanned: Symmetric and RSA encryption (Encryptors, AES-GCM and AES-CBC, RsaSecretEncryptor); not in the comparison doc. (14)

- `org.springframework.security.crypto.encrypt`: `AesBytesEncryptor.CipherAlgorithm`, `AesCbcBytesEncryptor`, `AesCbcBytesEncryptor.Builder`, `AesGcmBytesEncryptor`, `AesGcmBytesEncryptor.Builder`, `BouncyCastleAesCbcBytesEncryptor`, `BouncyCastleAesGcmBytesEncryptor`, `BytesEncryptor`, `Encryptors`, `RsaAlgorithm`, `RsaKeyHolder`, `RsaRawEncryptor`, `RsaSecretEncryptor`, `TextEncryptor`

### Gap `org.springframework.security.crypto.keygen`, planned in unplanned: Key generators (KeyGenerators, random bytes and strings); not in the comparison doc. (4)

- `org.springframework.security.crypto.keygen`: `Base64StringKeyGenerator`, `BytesKeyGenerator`, `KeyGenerators`, `StringKeyGenerator`

### Found types with members missing (4)

- `org.springframework.security.crypto.argon2.Argon2PasswordEncoder`, 4 of 4: `defaultsForSpringSecurity_v5_8`, `encodeNonNullPassword`, `matchesNonNull`, `upgradeEncodingNonNull`
- `org.springframework.security.crypto.password.DelegatingPasswordEncoder`, 3 of 4: `encodeNonNullPassword`, `matchesNonNull`, `upgradeEncodingNonNull`
- `org.springframework.security.crypto.password.Pbkdf2PasswordEncoder`, 3 of 5: `defaultsForSpringSecurity_v5_8`, `encodeNonNullPassword`, `matchesNonNull`
- `org.springframework.security.crypto.scrypt.SCryptPasswordEncoder`, 4 of 4: `defaultsForSpringSecurity_v5_8`, `encodeNonNullPassword`, `matchesNonNull`, `upgradeEncodingNonNull`

### Left out

- **internal** (3)
  - `org.springframework.security.crypto.argon2.Argon2EncodingUtils$*` (1, proposed): The parsed form of an Argon2 hash, inside Argon2PasswordEncoder.
  - `org.springframework.security.crypto.password.AbstractPasswordEncoder` (1, proposed): The base of salted digest encoders, for Spring's own legacy encoders.
  - `org.springframework.security.crypto.util` (1, proposed): Byte array helpers of Spring's own encoders.
- **differs** (3)
  - `org.springframework.security.crypto.codec` (2, proposed): Dart's dart:convert (utf8) and hex encoding serve.
  - `org.springframework.security.crypto.password.AbstractValidatingPasswordEncoder` (1, proposed): A base that checks for null passwords; Dart's String is non-nullable, encoders implement PasswordEncoder directly.
- **jvm** (6)
  - `org.springframework.security.crypto.encrypt.KeyStoreKeyFactory` (1, proposed): Keys from a Java KeyStore (JKS, PKCS12 through the JCA).
  - `org.springframework.security.crypto.password4j` (5, decided (docs/security-spring-comparison.md)): Password4j, a Java library (its Balloon hashing included).

## spring-security-data

### Gap `org.springframework.security.data.repository`, planned in roadmap/spring_security_core.md: The principal in queries (?#{principal}), with the data starter. (1)

- `org.springframework.security.data.repository.query`: `SecurityEvaluationContextExtension`

### Left out

- **generator** (1)
  - `org.springframework.security.data.aot` (1, proposed): Hints for GraalVM native images; the generator is the port's ahead-of-time step.

## spring-security-ldap

### Gap `org.springframework.security.ldap`, planned in roadmap/spring_security_core.md: LDAP authentication (bind, password compare, Active Directory, password policy), once a Dart team LDAP client exists. (44)

- `org.springframework.security.ldap`: `DefaultLdapUsernameToDnMapper`, `DefaultSpringSecurityContextSource`, `LdapUsernameToDnMapper`, `LdapUtils`, `SpringSecurityLdapTemplate`
- `org.springframework.security.ldap.authentication`: `AbstractLdapAuthenticationProvider`, `AbstractLdapAuthenticator`, `BindAuthenticator`, `LdapAuthenticationProvider`, `LdapAuthenticator`, `NullLdapAuthoritiesPopulator`, `PasswordComparisonAuthenticator`, `SpringSecurityAuthenticationSource`, `UserDetailsServiceLdapAuthoritiesPopulator`
- `org.springframework.security.ldap.authentication.ad`: `ActiveDirectoryAuthenticationException`, `ActiveDirectoryLdapAuthenticationProvider`, `DefaultActiveDirectoryAuthoritiesPopulator`
- `org.springframework.security.ldap.ppolicy`: `PasswordPolicyAwareContextSource`, `PasswordPolicyControl`, `PasswordPolicyControlExtractor`, `PasswordPolicyControlFactory`, `PasswordPolicyData`, `PasswordPolicyErrorStatus`, `PasswordPolicyException`, `PasswordPolicyResponseControl`
- `org.springframework.security.ldap.search`: `FilterBasedLdapUserSearch`, `LdapUserSearch`
- `org.springframework.security.ldap.userdetails`: `DefaultLdapAuthoritiesPopulator`, `InetOrgPerson`, `InetOrgPerson.Essence`, `InetOrgPersonContextMapper`, `LdapAuthoritiesPopulator`, `LdapAuthority`, `LdapUserDetails`, `LdapUserDetailsImpl`, `LdapUserDetailsImpl.Essence`, `LdapUserDetailsManager`, `LdapUserDetailsMapper`, `LdapUserDetailsService`, `NestedLdapAuthoritiesPopulator`, `Person`, `Person.Essence`, `PersonContextMapper`, `UserDetailsContextMapper`

### Gap `org.springframework.security.*.jackson.*`, planned in roadmap/spring_boot_starter_security.md: JSON forms of the security types, which a shared session store needs (planned with it); the port's sessions live in memory. (1)

- `org.springframework.security.ldap.jackson`: `LdapJacksonModule`

### Left out

- **integration** (2)
  - `org.springframework.security.ldap.server` (2, proposed): Embedded LDAP servers of tests (UnboundID, a Java library).

## spring-security-messaging

### Gap `org.springframework.security.messaging`, planned in roadmap/spring_boot_starter_security.md: Rules per WebSocket message (AuthorizationManager<Message<?>>, STOMP matchers, CSRF on CONNECT); the handshake passes the chain today. (24)

- `org.springframework.security.messaging.access.expression`: `DefaultMessageSecurityExpressionHandler`, `MessageAuthorizationContextSecurityExpressionHandler`, `MessageExpressionAuthorizationManager`, `MessageExpressionAuthorizationManager.Builder`, `MessageSecurityExpressionRoot`
- `org.springframework.security.messaging.access.intercept`: `AuthorizationChannelInterceptor`, `MessageAuthorizationContext`, `MessageMatcherDelegatingAuthorizationManager`, `MessageMatcherDelegatingAuthorizationManager.Builder`, `MessageMatcherDelegatingAuthorizationManager.Builder.Constraint`
- `org.springframework.security.messaging.context`: `AuthenticationPrincipalArgumentResolver`, `SecurityContextChannelInterceptor`, `SecurityContextPropagationChannelInterceptor`
- `org.springframework.security.messaging.util.matcher`: `AbstractMessageMatcherComposite`, `AndMessageMatcher`, `MessageMatcher`, `MessageMatcher.MatchResult`, `OrMessageMatcher`, `PathPatternMessageMatcher`, `PathPatternMessageMatcher.Builder`, `SimpMessageTypeMatcher`
- `org.springframework.security.messaging.web.csrf`: `CsrfChannelInterceptor`, `XorCsrfChannelInterceptor`
- `org.springframework.security.messaging.web.socket.server`: `CsrfTokenHandshakeInterceptor`

### Left out

- **differs** (2)
  - `org.springframework.security.messaging.handler.invocation.reactive.*` (2, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).

## spring-security-oauth2-client

### Gap `org.springframework.security.oauth2.client.AuthorizedClientServiceOAuth2AuthorizedClientManager$DefaultContextAttributesMapper`, planned in unplanned: A pluggable mapper of the context attributes of the authorized client manager. (1)

- `org.springframework.security.oauth2.client`: `AuthorizedClientServiceOAuth2AuthorizedClientManager.DefaultContextAttributesMapper`

### Gap `org.springframework.security.oauth2.client.JdbcOAuth2AuthorizedClientService*`, planned in roadmap/spring_boot_starter_oauth2_client.md: An authorized client service in a database. (4)

- `org.springframework.security.oauth2.client`: `JdbcOAuth2AuthorizedClientService`, `JdbcOAuth2AuthorizedClientService.OAuth2AuthorizedClientHolder`, `JdbcOAuth2AuthorizedClientService.OAuth2AuthorizedClientParametersMapper`, `JdbcOAuth2AuthorizedClientService.OAuth2AuthorizedClientRowMapper`

### Gap `org.springframework.security.oauth2.client.*JwtBearer*`, planned in roadmap/spring_boot_starter_oauth2_client.md: The JWT bearer grant (RFC 7523). (3)

- `org.springframework.security.oauth2.client`: `JwtBearerOAuth2AuthorizedClientProvider`
- `org.springframework.security.oauth2.client.endpoint`: `JwtBearerGrantRequest`, `RestClientJwtBearerTokenResponseClient`

### Gap `org.springframework.security.oauth2.client.OAuth2Authorization*Handler`, planned in unplanned: Pluggable success and failure handlers of the authorized client manager; it saves on success and removes the client on invalid_grant or invalid_token itself, Spring's defaults. (2)

- `org.springframework.security.oauth2.client`: `OAuth2AuthorizationFailureHandler`, `OAuth2AuthorizationSuccessHandler`

### Gap `org.springframework.security.oauth2.client.*TokenExchange*`, planned in roadmap/spring_boot_starter_oauth2_client.md: The token exchange grant (RFC 8693). (3)

- `org.springframework.security.oauth2.client`: `TokenExchangeOAuth2AuthorizedClientProvider`
- `org.springframework.security.oauth2.client.endpoint`: `RestClientTokenExchangeTokenResponseClient`, `TokenExchangeGrantRequest`

### Gap `org.springframework.security.oauth2.client.annotation.RegisteredOAuth2AuthorizedClient`, planned in roadmap/spring_boot_starter_security.md: The @RegisteredOAuth2AuthorizedClient controller parameter; the OAuth2AuthorizedClientManager bean gives the same. (1)

- `org.springframework.security.oauth2.client.annotation`: `RegisteredOAuth2AuthorizedClient`

### Gap `org.springframework.security.oauth2.client.authentication.OAuth2AuthorizationCodeAuthenticationToken`, planned in roadmap/spring_boot_starter_security.md: oauth2Client(), the authorization code grant without a login. (1)

- `org.springframework.security.oauth2.client.authentication`: `OAuth2AuthorizationCodeAuthenticationToken`

### Gap `org.springframework.security.oauth2.client.endpoint.DefaultOAuth2TokenRequestHeadersConverter`, planned in unplanned: Custom headers of the token requests; the token clients add form parameters only. (1)

- `org.springframework.security.oauth2.client.endpoint`: `DefaultOAuth2TokenRequestHeadersConverter`

### Gap `org.springframework.security.oauth2.client.endpoint.NimbusJwtClientAuthenticationParametersConverter$*`, planned in roadmap/spring_boot_starter_oauth2_client.md: Client authentication with private_key_jwt and client_secret_jwt. (1)

- `org.springframework.security.oauth2.client.endpoint`: `NimbusJwtClientAuthenticationParametersConverter.JwtClientAuthenticationContext`

### Gap `org.springframework.security.oauth2.client.event.OAuth2AuthorizedClientRefreshedEvent`, planned in unplanned: Events after a token refresh; the refresh provider checks the new ID token itself but publishes no event and leaves the OidcUser of the context as it is. (1)

- `org.springframework.security.oauth2.client.event`: `OAuth2AuthorizedClientRefreshedEvent`

### Gap `org.springframework.security.*.jackson.*`, planned in roadmap/spring_boot_starter_security.md: JSON forms of the security types, which a shared session store needs (planned with it); the port's sessions live in memory. (1)

- `org.springframework.security.oauth2.client.jackson`: `OAuth2ClientJacksonModule`

### Gap `org.springframework.security.oauth2.client.oidc.authentication.event.OidcUserRefreshedEvent`, planned in unplanned: Events after a token refresh; the refresh provider checks the new ID token itself but publishes no event and leaves the OidcUser of the context as it is. (1)

- `org.springframework.security.oauth2.client.oidc.authentication.event`: `OidcUserRefreshedEvent`

### Gap `org.springframework.security.oauth2.client.oidc.authentication.logout.*`, planned in roadmap/spring_boot_starter_security.md: OIDC back-channel logout (the logout token). (4)

- `org.springframework.security.oauth2.client.oidc.authentication.logout`: `LogoutTokenClaimAccessor`, `LogoutTokenClaimNames`, `OidcLogoutToken`, `OidcLogoutToken.Builder`

### Gap `org.springframework.security.oauth2.client.oidc.session.*`, planned in roadmap/spring_boot_starter_security.md: OIDC back-channel logout (the registry of OIDC sessions). (3)

- `org.springframework.security.oauth2.client.oidc.session`: `InMemoryOidcSessionRegistry`, `OidcSessionInformation`, `OidcSessionRegistry`

### Gap `org.springframework.security.oauth2.client.oidc.userinfo.OidcUserSource`, planned in unplanned: A custom conversion of what OidcUserService loaded into the OidcUser. (1)

- `org.springframework.security.oauth2.client.oidc.userinfo`: `OidcUserSource`

### Gap `org.springframework.security.oauth2.client.userinfo.DelegatingOAuth2UserService`, planned in unplanned: Several user services tried in order. (1)

- `org.springframework.security.oauth2.client.userinfo`: `DelegatingOAuth2UserService`

### Gap `org.springframework.security.oauth2.client.userinfo.OAuth2UserRequestEntityConverter`, planned in unplanned: A custom request to the user info endpoint. (1)

- `org.springframework.security.oauth2.client.userinfo`: `OAuth2UserRequestEntityConverter`

### Gap `org.springframework.security.oauth2.client.web.OAuth2AuthorizationCodeGrantFilter`, planned in roadmap/spring_boot_starter_security.md: oauth2Client(), the authorization code grant without a login. (1)

- `org.springframework.security.oauth2.client.web`: `OAuth2AuthorizationCodeGrantFilter`

### Gap `org.springframework.security.oauth2.client.web.client.OAuth2ClientHttpRequestInterceptor$*`, planned in unplanned: Pluggable resolvers of the registration and the principal of OAuth2ClientHttpRequestInterceptor; it reads the request attribute (or its default registration) and the security context. (2)

- `org.springframework.security.oauth2.client.web.client`: `OAuth2ClientHttpRequestInterceptor.ClientRegistrationIdResolver`, `OAuth2ClientHttpRequestInterceptor.PrincipalResolver`

### Gap `org.springframework.security.oauth2.client.web.client.RequestAttributePrincipalResolver`, planned in unplanned: The principal of an OAuth2ClientHttpRequestInterceptor call from a request attribute; it reads the security context. (1)

- `org.springframework.security.oauth2.client.web.client`: `RequestAttributePrincipalResolver`

### Gap `org.springframework.security.oauth2.client.web.method.annotation.OAuth2AuthorizedClientArgumentResolver`, planned in roadmap/spring_boot_starter_security.md: The @RegisteredOAuth2AuthorizedClient controller parameter; the OAuth2AuthorizedClientManager bean gives the same. (1)

- `org.springframework.security.oauth2.client.web.method.annotation`: `OAuth2AuthorizedClientArgumentResolver`

### Found types with members missing (29)

- `org.springframework.security.oauth2.client.AuthorizedClientServiceOAuth2AuthorizedClientManager`, 3 of 5: `setAuthorizationFailureHandler`, `setAuthorizationSuccessHandler`, `setContextAttributesMapper`
- `org.springframework.security.oauth2.client.ClientCredentialsOAuth2AuthorizedClientProvider`, 1 of 4: `setClock`
- `org.springframework.security.oauth2.client.OAuth2AuthorizationContext`, 3 of 8: `getAttribute`, `withAuthorizedClient`, `withClientRegistration`
- `org.springframework.security.oauth2.client.OAuth2AuthorizeRequest`, 1 of 7: `getAttribute`
- `org.springframework.security.oauth2.client.OAuth2AuthorizeRequest$Builder` (Dart `OAuth2AuthorizeRequestBuilder`), 1 of 4: `attribute`
- `org.springframework.security.oauth2.client.RefreshTokenOAuth2AuthorizedClientProvider`, 2 of 5: `setApplicationEventPublisher`, `setClock`
- `org.springframework.security.oauth2.client.RemoveAuthorizedClientOAuth2AuthorizationFailureHandler` (Dart `AuthorizedClientServiceOAuth2AuthorizedClientManager`), 2 of 2: `DEFAULT_REMOVE_AUTHORIZED_CLIENT_ERROR_CODES`, `onAuthorizationFailure`
- `org.springframework.security.oauth2.client.annotation.ClientRegistrationId`, 1 of 2: `value`
- `org.springframework.security.oauth2.client.endpoint.AbstractRestClientOAuth2AccessTokenResponseClient` (Dart `AbstractTokenResponseClient`), 6 of 7: `addHeadersConverter`, `addParametersConverter`, `setHeadersConverter`, `setParametersConverter`, `setParametersCustomizer`, `setRestClient`
- `org.springframework.security.oauth2.client.endpoint.NimbusJwtClientAuthenticationParametersConverter` (Dart `OAuth2ClientSecretResolver`), 2 of 2: `convert`, `setJwtClientAssertionCustomizer`
- `org.springframework.security.oauth2.client.oidc.authentication.OidcAuthorizationCodeAuthenticationProvider`, 1 of 4: `setJwtDecoderFactory`
- `org.springframework.security.oauth2.client.oidc.authentication.OidcAuthorizedClientRefreshedEventListener` (Dart `RefreshTokenOAuth2AuthorizedClientProvider`), 6 of 7: `onApplicationEvent`, `setApplicationEventPublisher`, `setAuthoritiesMapper`, `setJwtDecoderFactory`, `setSecurityContextHolderStrategy`, `setUserService`
- `org.springframework.security.oauth2.client.oidc.authentication.OidcIdTokenDecoderFactory`, 5 of 6: `createDefaultClaimTypeConverter`, `createDefaultClaimTypeConverters`, `setClaimTypeConverterFactory`, `setJwsAlgorithmResolver`, `setJwtValidatorFactory`
- `org.springframework.security.oauth2.client.oidc.authentication.OidcIdTokenValidator` (Dart `OidcIdTokenDecoderFactory`), 2 of 3: `setClock`, `validate`
- `org.springframework.security.oauth2.client.oidc.userinfo.OidcUserService`, 5 of 6: `createDefaultClaimTypeConverters`, `setClaimTypeConverterFactory`, `setOauth2UserService`, `setOidcUserConverter`, `setRetrieveUserInfo`
- `org.springframework.security.oauth2.client.oidc.web.logout.OidcClientInitiatedLogoutSuccessHandler`, 1 of 2: `determineTargetUrl`
- `org.springframework.security.oauth2.client.registration.ClientRegistration`, 1 of 12: `getClientSettings`
- `org.springframework.security.oauth2.client.registration.ClientRegistration$Builder` (Dart `ClientRegistrationBuilder`), 1 of 18: `clientSettings`
- `org.springframework.security.oauth2.client.registration.ClientRegistrations`, 1 of 3: `fromOidcConfiguration`
- `org.springframework.security.oauth2.client.registration.InMemoryClientRegistrationRepository`, 1 of 2: `iterator`
- `org.springframework.security.oauth2.client.userinfo.DefaultOAuth2UserService`, 3 of 4: `setAttributesConverter`, `setRequestEntityConverter`, `setRestOperations`
- `org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizationRequestResolver`, 1 of 3: `setAuthorizationRequestCustomizer`
- `org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestCustomizers` (Dart `DefaultOAuth2AuthorizationRequestResolver`), 1 of 1: `withPkce`
- `org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestRedirectFilter`, 5 of 6: `DEFAULT_AUTHORIZATION_REQUEST_BASE_URI`, `doFilterInternal`, `setAuthenticationFailureHandler`, `setAuthorizationRedirectStrategy`, `setRequestCache`
- `org.springframework.security.oauth2.client.web.OAuth2LoginAuthenticationFilter`, 2 of 4: `attemptAuthentication`, `setAuthenticationResultConverter`
- `org.springframework.security.oauth2.client.web.client.ClientRegistrationIdProcessor` (Dart `HttpRequestAttribute`), 2 of 2: `DEFAULT_INSTANCE`, `process`
- `org.springframework.security.oauth2.client.web.client.OAuth2ClientHttpRequestInterceptor` (Dart `OAuth2AccessTokenHeaders`), 5 of 5: `authorizationFailureHandler`, `intercept`, `setAuthorizationFailureHandler`, `setClientRegistrationIdResolver`, `setPrincipalResolver`
- `org.springframework.security.oauth2.client.web.client.RequestAttributeClientRegistrationIdResolver` (Dart `OAuth2ClientHttpRequestInterceptor`), 2 of 2: `clientRegistrationId`, `resolve`
- `org.springframework.security.oauth2.client.web.client.SecurityContextHolderPrincipalResolver` (Dart `OAuth2ClientHttpRequestInterceptor`), 1 of 1: `resolve`

### Left out

- **differs** (74)
  - `org.springframework.security.*Reactive*` (45, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.client.OAuth2AuthorizationContext$Builder` (1, proposed): OAuth2AuthorizationContext's constructor takes the registration, authorized client and principal.
  - `org.springframework.security.oauth2.client.OAuth2AuthorizedClientProviderBuilder$*` (3, proposed): OAuth2AuthorizedClientProviderBuilder's grant methods take each grant's options as named parameters.
  - `org.springframework.security.oauth2.client.endpoint.DefaultOAuth2TokenRequestParametersConverter` (1, proposed): The token clients' parameters function adds form parameters to each request.
  - `org.springframework.security.oauth2.client.oidc.web.server.*` (2, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.client.registration.ClientRegistration$ClientSettings*` (2, proposed): PKCE (S256) is always on, for every registration; no per-registration switch (requireProofKey).
  - `org.springframework.security.oauth2.client.registration.SupplierClientRegistrationRepository` (1, proposed): InMemoryClientRegistrationRepository takes lazy ClientRegistrationSuppliers (discovery at first use).
  - `org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizedClientManager*` (2, proposed): AuthorizedClientServiceOAuth2AuthorizedClientManager serves requests too, for the principal of the security context; no manager over the OAuth2AuthorizedClientRepository.
  - `org.springframework.security.oauth2.client.web.reactive.*` (6, proposed): WebClient, the reactive HTTP client; the port's RestClient takes OAuth2ClientHttpRequestInterceptor.
  - `org.springframework.security.oauth2.client.web.server.*` (11, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
- **internal** (3)
  - `org.springframework.security.oauth2.client.OAuth2AuthorizedClientId` (1, proposed): The key of the in-memory service; InMemoryOAuth2AuthorizedClientService keys by registration id and principal name.
  - `org.springframework.security.oauth2.client.RemoveAuthorizedClientOAuth2AuthorizationFailureHandler$*` (1, proposed): The remover callback of the failure handler; the manager removes the client itself.
  - `org.springframework.security.oauth2.client.http.OAuth2ErrorResponseErrorHandler` (1, proposed): Reads the provider's error answer; the token clients parse it themselves.

## spring-security-oauth2-core

### Gap `org.springframework.security.oauth2.core.DefaultOAuth2AuthenticatedPrincipal`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (the principal of an introspected token). (1)

- `org.springframework.security.oauth2.core`: `DefaultOAuth2AuthenticatedPrincipal`

### Gap `org.springframework.security.oauth2.core.OAuth2TokenIntrospection*`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (the claims of RFC 7662 introspection). (2)

- `org.springframework.security.oauth2.core`: `OAuth2TokenIntrospectionClaimAccessor`, `OAuth2TokenIntrospectionClaimNames`

### Gap `org.springframework.security.oauth2.core.authorization.*OAuth2AuthorizationManagerFactory`, planned in roadmap/spring_security_core.md: The rest of multi-factor authentication (AuthorizationManagerFactory with scopes). (2)

- `org.springframework.security.oauth2.core.authorization`: `DefaultOAuth2AuthorizationManagerFactory`, `OAuth2AuthorizationManagerFactory`

### Gap `org.springframework.security.oauth2.core.authorization.OAuth2AuthorizationManagers`, planned in unplanned: hasScope and hasAnyScope; rules use hasAuthority('SCOPE_...') on the scope authorities today. (1)

- `org.springframework.security.oauth2.core.authorization`: `OAuth2AuthorizationManagers`

### Gap `org.springframework.security.oauth2.core.oidc.OidcScopes`, planned in unplanned: Constants of the OpenID Connect scopes. (1)

- `org.springframework.security.oauth2.core.oidc`: `OidcScopes`

### Found types with members missing (11)

- `org.springframework.security.oauth2.core.AuthorizationGrantType`, 3 of 7: `DEVICE_CODE`, `JWT_BEARER`, `TOKEN_EXCHANGE`
- `org.springframework.security.oauth2.core.ClaimAccessor`, 2 of 9: `getClaim`, `getClaimAsURL`
- `org.springframework.security.oauth2.core.ClientAuthenticationMethod`, 2 of 8: `SELF_SIGNED_TLS_CLIENT_AUTH`, `TLS_CLIENT_AUTH`
- `org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator`, 1 of 2: `setFailOnError`
- `org.springframework.security.oauth2.core.endpoint.OAuth2AccessTokenResponse`, 2 of 5: `withResponse`, `withToken`
- `org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationRequest`, 4 of 13: `authorizationCode`, `from`, `getAttribute`, `getResponseType`
- `org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationResponse`, 2 of 8: `statusOk`, `success`
- `org.springframework.security.oauth2.core.endpoint.OAuth2ParameterNames`, 17 of 35: `ACTOR_TOKEN`, `ACTOR_TOKEN_TYPE`, `ASSERTION`, `AUDIENCE`, `CLIENT_ASSERTION`, `CLIENT_ASSERTION_TYPE`, `DEVICE_CODE`, `INTERVAL`, `ISSUED_TOKEN_TYPE`, `REQUESTED_TOKEN_TYPE`, `REQUEST_URI`, `RESOURCE`, `SUBJECT_TOKEN`, `SUBJECT_TOKEN_TYPE`, `USER_CODE`, `VERIFICATION_URI`, `VERIFICATION_URI_COMPLETE`
- `org.springframework.security.oauth2.core.oidc.OidcIdToken`, 1 of 2: `withTokenValue`
- `org.springframework.security.oauth2.core.oidc.OidcUserInfo`, 1 of 2: `builder`
- `org.springframework.security.oauth2.core.oidc.user.OidcUser` (Dart `OAuth2AuthorizedClient`), 2 of 3: `getClaims`, `getUserInfo`

### Left out

- **differs** (17)
  - `org.springframework.security.oauth2.core.OAuth2DeviceCode` (1, decided (docs/security-spring-comparison.md)): The device authorization grant of the authorization server; use an identity provider.
  - `org.springframework.security.oauth2.core.OAuth2UserCode` (1, decided (docs/security-spring-comparison.md)): The device authorization grant of the authorization server; use an identity provider.
  - `org.springframework.security.*Reactive*` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.core.endpoint.*$*Builder` (4, proposed): Constructors with named parameters and factories (OAuth2AuthorizationRequest.forRegistration, OAuth2AccessTokenResponse.fromJson, OAuth2AuthorizationResponse.fromRedirect).
  - `org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationResponseType` (1, proposed): The authorization request always asks for code, the one type Spring 7 keeps.
  - `org.springframework.security.oauth2.core.*DeviceAuthorizationResponse*` (3, decided (docs/security-spring-comparison.md)): The device authorization grant of the authorization server; use an identity provider.
  - `org.springframework.security.oauth2.core.oidc.*AddressStandardClaim*` (3, proposed): StandardClaimAccessor.address gives the address claim as a map.
  - `org.springframework.security.oauth2.core.oidc.OidcIdToken$Builder` (1, proposed): OidcIdToken's constructor and OidcIdToken.parse.
  - `org.springframework.security.oauth2.core.oidc.OidcUserInfo$Builder` (1, proposed): OidcUserInfo's constructor takes the claims.
  - `org.springframework.security.oauth2.core.web.reactive.*` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
- **internal** (6)
  - `org.springframework.security.oauth2.core.converter.*` (2, proposed): Conversion of claims to Java types; ClaimAccessor's getters convert them.
  - `org.springframework.security.oauth2.core.endpoint.Default*Converter` (2, proposed): Parsing and writing of the token response; OAuth2AccessTokenResponse.fromJson does it.
  - `org.springframework.security.oauth2.core.http.converter.*` (2, proposed): HTTP message converters of the token response and errors; the token clients parse them themselves.

## spring-security-oauth2-jose

### Gap `org.springframework.security.oauth2.jwt.JoseHeaderNames`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (the names of the JOSE header's parameters). (1)

- `org.springframework.security.oauth2.jwt`: `JoseHeaderNames`

### Gap `org.springframework.security.oauth2.jwt.JwsHeader*`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (the header of a JWT to encode). (2)

- `org.springframework.security.oauth2.jwt`: `JwsHeader`, `JwsHeader.Builder`

### Gap `org.springframework.security.oauth2.jwt.JwtClaimNames`, planned in unplanned: Constants of the JWT claim names; Jwt's getters read them. (1)

- `org.springframework.security.oauth2.jwt`: `JwtClaimNames`

### Gap `org.springframework.security.oauth2.jwt.JwtClaimsSet*`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (the claims of a JWT to encode). (2)

- `org.springframework.security.oauth2.jwt`: `JwtClaimsSet`, `JwtClaimsSet.Builder`

### Gap `org.springframework.security.oauth2.jwt.JwtEncoder*`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (NimbusJwtEncoder). (2)

- `org.springframework.security.oauth2.jwt`: `JwtEncoder`, `JwtEncoderParameters`

### Gap `org.springframework.security.oauth2.jwt.JwtEncodingException`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (NimbusJwtEncoder). (1)

- `org.springframework.security.oauth2.jwt`: `JwtEncodingException`

### Gap `org.springframework.security.oauth2.jwt.JwtIssuedAtValidator`, planned in unplanned: A validator of the iat claim. (1)

- `org.springframework.security.oauth2.jwt`: `JwtIssuedAtValidator`

### Gap `org.springframework.security.oauth2.jwt.JwtValidators$AtJwtBuilder`, planned in unplanned: The validators of RFC 9068 access tokens (JwtValidators.createAtJwtValidator()). (1)

- `org.springframework.security.oauth2.jwt`: `JwtValidators.AtJwtBuilder`

### Gap `org.springframework.security.oauth2.jwt.MappedJwtClaimSetConverter`, planned in unplanned: A custom conversion of the claims (NimbusJwtDecoder.setClaimSetConverter). (1)

- `org.springframework.security.oauth2.jwt`: `MappedJwtClaimSetConverter`

### Gap `org.springframework.security.oauth2.jwt.NimbusJwtEncoder*`, planned in roadmap/spring_boot_starter_security.md: Minting JWTs (NimbusJwtEncoder). (4)

- `org.springframework.security.oauth2.jwt`: `NimbusJwtEncoder`, `NimbusJwtEncoder.EcKeyPairJwtEncoderBuilder`, `NimbusJwtEncoder.RsaKeyPairJwtEncoderBuilder`, `NimbusJwtEncoder.SecretKeyJwtEncoderBuilder`

### Found types with members missing (9)

- `org.springframework.security.oauth2.jwt.DPoPProofContext`, 1 of 5: `withDPoPProof`
- `org.springframework.security.oauth2.jwt.DPoPProofJwtDecoderFactory`, 3 of 4: `DEFAULT_JWT_VALIDATOR_FACTORY`, `createDefaultJwtValidatorFactory`, `setJwtValidatorFactory`
- `org.springframework.security.oauth2.jwt.DPoPProofReplayValidator` (Dart `DPoPProofJtiCache`), 3 of 3: `setClock`, `setClockSkew`, `validate`
- `org.springframework.security.oauth2.jwt.DPoPProofReplayValidator$InMemoryCache` (Dart `InMemoryDPoPProofJtiCache`), 11 of 11: `clear`, `evict`, `get`, `getMaxRequestsPerKey`, `getMaxSize`, `getName`, `getNativeCache`, `put`, `putIfAbsent`, `setMaxRequestsPerKey`, `setMaxSize`
- `org.springframework.security.oauth2.jwt.Jwt`, 1 of 3: `withTokenValue`
- `org.springframework.security.oauth2.jwt.JwtDecoders`, 1 of 2: `fromOidcIssuerLocation`
- `org.springframework.security.oauth2.jwt.JwtTimestampValidator`, 3 of 4: `setAllowEmptyExpiryClaim`, `setAllowEmptyNotBeforeClaim`, `setClock`
- `org.springframework.security.oauth2.jwt.JwtValidators`, 2 of 4: `createAtJwtValidator`, `createDefaultWithValidators`
- `org.springframework.security.oauth2.jwt.NimbusJwtDecoder` (Dart `RemoteJwkSource`), 8 of 8: `decode`, `setClaimSetConverter`, `setJwtValidator`, `withIssuerLocation`, `withJwkSetUri`, `withJwkSource`, `withPublicKey`, `withSecretKey`

### Left out

- **differs** (18)
  - `org.springframework.security.oauth2.jose.JwaAlgorithm` (1, proposed): The JwsAlgorithm enum names the algorithms.
  - `org.springframework.security.oauth2.jose.jws.JwsAlgorithms` (1, proposed): The JwsAlgorithm enum names the algorithms.
  - `org.springframework.security.oauth2.jwt.DPoPProofContext$Builder` (1, proposed): DPoPProofContext's constructor takes the proof, method, target URI and access token as named parameters.
  - `org.springframework.security.oauth2.jwt.Jwt$Builder` (1, proposed): Jwt's constructor takes the headers and claims maps (for tests).
  - `org.springframework.security.oauth2.jwt.NimbusJwtDecoder$*` (4, proposed): NimbusJwtDecoder's named constructors take the options as named parameters (withJwkSetUri(uri, jwsAlgorithms:, validator:), withPublicKey, withSecretKey, withJwkSource).
  - `org.springframework.security.*Reactive*` (9, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.jwt.SupplierJwtDecoder` (1, proposed): JwtDecoders.fromIssuerLocation gives a decoder that discovers the issuer at its first use.
- **internal** (2)
  - `org.springframework.security.oauth2.jwt.DPoPProofReplayValidator$CacheValue` (1, proposed): The entry of the replay cache; DPoPProofJtiCache keeps the jti values.
  - `org.springframework.security.oauth2.jwt.JwtDecoderInitializationException` (1, proposed): A decoder that could not discover its issuer throws a JwtException at its first use.

## spring-security-oauth2-resource-server

### Gap `org.springframework.security.oauth2.server.resource.*ProtectedResourceMetadata*`, planned in roadmap/spring_boot_starter_security.md: Protected resource metadata (RFC 9728), served by Spring 7's oauth2ResourceServer by default. (5)

- `org.springframework.security.oauth2.server.resource`: `OAuth2ProtectedResourceMetadata`, `OAuth2ProtectedResourceMetadata.Builder`, `OAuth2ProtectedResourceMetadataClaimAccessor`, `OAuth2ProtectedResourceMetadataClaimNames`
- `org.springframework.security.oauth2.server.resource.web`: `OAuth2ProtectedResourceMetadataFilter`

### Gap `org.springframework.security.oauth2.server.resource.authentication.BearerTokenAuthentication*`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (opaqueToken(), RFC 7662 introspection). (2)

- `org.springframework.security.oauth2.server.resource.authentication`: `BearerTokenAuthentication`, `BearerTokenAuthentication.Builder`

### Gap `org.springframework.security.oauth2.server.resource.authentication.JwtBearerTokenAuthenticationConverter`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (a JWT as BearerTokenAuthentication, the type of introspected tokens). (1)

- `org.springframework.security.oauth2.server.resource.authentication`: `JwtBearerTokenAuthenticationConverter`

### Gap `org.springframework.security.oauth2.server.resource.authentication.JwtIssuerAuthenticationManagerResolver`, planned in roadmap/spring_boot_starter_security.md: Several issuers in one chain (multi-tenancy); several chains by path work today. (1)

- `org.springframework.security.oauth2.server.resource.authentication`: `JwtIssuerAuthenticationManagerResolver`

### Gap `org.springframework.security.oauth2.server.resource.authentication.OpaqueTokenAuthenticationProvider`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (opaqueToken(), RFC 7662 introspection). (1)

- `org.springframework.security.oauth2.server.resource.authentication`: `OpaqueTokenAuthenticationProvider`

### Gap `org.springframework.security.oauth2.server.resource.introspection.*`, planned in roadmap/spring_boot_starter_security.md: Opaque tokens (opaqueToken(), RFC 7662 introspection). (9)

- `org.springframework.security.oauth2.server.resource.introspection`: `BadOpaqueTokenException`, `OAuth2IntrospectionAuthenticatedPrincipal`, `OAuth2IntrospectionException`, `OpaqueTokenAuthenticationConverter`, `OpaqueTokenIntrospector`, `RestClientOpaqueTokenIntrospector`, `RestClientOpaqueTokenIntrospector.Builder`, `SpringOpaqueTokenIntrospector`, `SpringOpaqueTokenIntrospector.Builder`

### Gap `org.springframework.security.oauth2.server.resource.web.BearerTokenResolver`, planned in unplanned: A custom bearer token resolver (a token from a cookie, say); DefaultBearerTokenResolver's options only today. (1)

- `org.springframework.security.oauth2.server.resource.web`: `BearerTokenResolver`

### Found types with members missing (6)

- `org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter`, 2 of 4: `setJwtGrantedAuthoritiesConverter`, `setJwtPrincipalConverter`
- `org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationProvider`, 1 of 3: `setJwtAuthenticationConverter`
- `org.springframework.security.oauth2.server.resource.web.BearerTokenAuthenticationEntryPoint`, 1 of 3: `setResourceMetadataParameterResolver`
- `org.springframework.security.oauth2.server.resource.web.DefaultBearerTokenResolver`, 1 of 4: `setAllowFormEncodedBodyParameter`
- `org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter`, 3 of 5: `doFilterInternal`, `setAuthenticationFailureHandler`, `setSecurityContextHolderStrategy`
- `org.springframework.security.oauth2.server.resource.web.authentication.DPoPAuthenticationConverter` (Dart `DPoPAuthenticationFilter`), 1 of 1: `convert`

### Left out

- **differs** (19)
  - `org.springframework.security.oauth2.server.resource.BearerTokenError*` (3, proposed): The entry point and the access-denied handler write RFC 6750 errors from OAuth2Error and OAuth2ErrorCodes (invalid_token, insufficient_scope).
  - `org.springframework.security.*Reactive*` (10, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.server.resource.web.HeaderBearerTokenResolver` (1, proposed): DefaultBearerTokenResolver(bearerTokenHeaderName:) reads another header.
  - `org.springframework.security.oauth2.server.resource.web.access.server.*` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.oauth2.server.resource.web.reactive.*` (2, proposed): WebClient filter functions that pass the bearer token on; the port's RestClient takes interceptors.
  - `org.springframework.security.oauth2.server.resource.web.server.*` (2, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
- **internal** (3)
  - `org.springframework.security.oauth2.server.resource.authentication.AbstractOAuth2TokenAuthenticationToken*` (2, proposed): The base of the token authentications; JwtAuthenticationToken holds its token itself.
  - `org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationConverter` (1, proposed): Reads the bearer token for the filter; BearerTokenAuthenticationFilter uses DefaultBearerTokenResolver itself.

## spring-security-test

### Gap `org.springframework.security.test.context.support.WithUserDetails`, planned in roadmap/spring_security_core.md: A test helper like @WithUserDetails; withAuthentication with a loaded user today. (1)

- `org.springframework.security.test.context.support`: `WithUserDetails`

### Gap `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestBuilders*`, planned in roadmap/spring_boot_starter_security.md: The formLogin() and logout() request builders of tests. (3)

- `org.springframework.security.test.web.servlet.request`: `SecurityMockMvcRequestBuilders`, `SecurityMockMvcRequestBuilders.FormLoginRequestBuilder`, `SecurityMockMvcRequestBuilders.LogoutRequestBuilder`

### Gap `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$OAuth2*`, planned in roadmap/spring_boot_starter_security.md: The oauth2Login() and oauth2Client() post-processors of tests; authentication(...) with an OAuth2AuthenticationToken today. (2)

- `org.springframework.security.test.web.servlet.request`: `SecurityMockMvcRequestPostProcessors.OAuth2ClientRequestPostProcessor`, `SecurityMockMvcRequestPostProcessors.OAuth2LoginRequestPostProcessor`

### Gap `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$OidcLoginRequestPostProcessor`, planned in roadmap/spring_boot_starter_security.md: The oidcLogin() post-processor of tests. (1)

- `org.springframework.security.test.web.servlet.request`: `SecurityMockMvcRequestPostProcessors.OidcLoginRequestPostProcessor`

### Gap `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$OpaqueTokenRequestPostProcessor`, planned in roadmap/spring_boot_starter_security.md: The opaqueToken() post-processor of tests. (1)

- `org.springframework.security.test.web.servlet.request`: `SecurityMockMvcRequestPostProcessors.OpaqueTokenRequestPostProcessor`

### Gap `org.springframework.security.test.web.servlet.response.SecurityMockMvcResultHandlers`, planned in unplanned: Exports the test's security context to the request (exportTestSecurityContext()). (1)

- `org.springframework.security.test.web.servlet.response`: `SecurityMockMvcResultHandlers`

### Gap `org.springframework.security.test.web.servlet.response.SecurityMockMvcResultMatchers*`, planned in roadmap/spring_boot_starter_security.md: The authenticated() and unauthenticated() result matchers of tests. (2)

- `org.springframework.security.test.web.servlet.response`: `SecurityMockMvcResultMatchers`, `SecurityMockMvcResultMatchers.AuthenticatedMatcher`

### Found types with members missing (2)

- `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$CsrfRequestPostProcessor` (Dart `CsrfRequestPostProcessor`), 1 of 3: `asHeader`
- `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$JwtRequestPostProcessor` (Dart `JwtRequestPostProcessor`), 1 of 3: `jwt`

### Left out

- **differs** (21)
  - `org.springframework.security.test.context.TestSecurityContextHolder*` (2, proposed): The test helpers withMockUser, withAnonymousUser and withAuthentication run the test body in a Zone with that user.
  - `org.springframework.security.test.context.annotation.SecurityTestExecutionListeners` (1, proposed): The test helpers withMockUser, withAnonymousUser and withAuthentication are functions; no test execution listeners.
  - `org.springframework.security.test.context.support.ReactorContextTestExecutionListener` (1, proposed): Reactor's context in tests, of the reactive stack.
  - `org.springframework.security.test.context.support.*` (6, proposed): Functions instead of annotations and listeners; withMockUser, withAnonymousUser and withAuthentication run the test body in a Zone with that user.
  - `org.springframework.security.test.web.reactive.*` (8, proposed): WebTestClient helpers of the reactive stack; the port tests with MockMvc.
  - `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors` (1, proposed): Top-level functions of the starter's testing.dart (user, userDetails, authentication, anonymous, httpBasic, csrf, jwt).
  - `org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors$DigestRequestPostProcessor` (1, decided (docs/security-spring-comparison.md)): Digest authentication; Spring advises against it (passwords in plain text or MD5 on the server).
  - `org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers` (1, proposed): The application's MockMvc runs the security filter chain already; nothing to apply.
- **internal** (1)
  - `org.springframework.security.test.web.support.WebTestUtils` (1, proposed): Reaches the repositories inside the filter chain for Spring's test helpers.

## spring-security-web

### Gap `org.springframework.security.web.*RedirectStrategy`, planned in unplanned: A pluggable redirect strategy (and the form-post one for long logout URLs); the handlers redirect with one built-in function, Spring's DefaultRedirectStrategy rules. (3)

- `org.springframework.security.web`: `DefaultRedirectStrategy`, `FormPostRedirectStrategy`, `RedirectStrategy`

### Gap `org.springframework.security.*Observation*`, planned in roadmap/spring_boot_starter_security.md: Observability of the filters and of authorization (Micrometer observations); the family's observation API is not used by security yet. (5)

- `org.springframework.security.web`: `ObservationFilterChainDecorator`, `ObservationFilterChainDecorator.AroundFilterObservation.SimpleAroundFilterObservation`, `ObservationFilterChainDecorator.FilterObservation.SimpleFilterObservation`
- `org.springframework.security.web.access`: `ObservationMarkingAccessDeniedHandler`
- `org.springframework.security.web.firewall`: `ObservationMarkingRequestRejectedHandler`

### Gap `org.springframework.security.web.PortMapper*`, planned in roadmap/spring_boot_starter_security.md: Redirect to HTTPS (redirectToHttps(), port mapping). (2)

- `org.springframework.security.web`: `PortMapper`, `PortMapperImpl`

### Gap `org.springframework.security.web.RequestMatcherRedirectFilter`, planned in roadmap/spring_boot_starter_security.md: The redirect of /.well-known/change-password (passwordManagement()). (1)

- `org.springframework.security.web`: `RequestMatcherRedirectFilter`

### Gap `org.springframework.security.web.UnreachableFilterChainException`, planned in unplanned: Startup fails when a chain after an any-request chain can never match. (1)

- `org.springframework.security.web`: `UnreachableFilterChainException`

### Gap `org.springframework.security.web.access.*InvocationPrivilegeEvaluator*`, planned in unplanned: Asking whether the current user may call a URL (for menus and views). (3)

- `org.springframework.security.web.access`: `AuthorizationManagerWebInvocationPrivilegeEvaluator`, `AuthorizationManagerWebInvocationPrivilegeEvaluator.HttpServletRequestTransformer`, `WebInvocationPrivilegeEvaluator`

### Gap `org.springframework.security.web.access.CompositeAccessDeniedHandler`, planned in unplanned: Handler variants (composite, by status, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.access`: `CompositeAccessDeniedHandler`

### Gap `org.springframework.security.web.access.DelegatingMissingAuthorityAccessDeniedHandler*`, planned in roadmap/spring_boot_starter_security.md: The web part of multi-factor authentication (sending the user to the login of the missing factor). (2)

- `org.springframework.security.web.access`: `DelegatingMissingAuthorityAccessDeniedHandler`, `DelegatingMissingAuthorityAccessDeniedHandler.Builder`

### Gap `org.springframework.security.web.access.HttpStatusAccessDeniedHandler`, planned in unplanned: Handler variants (composite, by status, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.access`: `HttpStatusAccessDeniedHandler`

### Gap `org.springframework.security.web.access.IpAddressAuthorizationManager`, planned in roadmap/spring_boot_starter_security.md: An IP address matcher (hasIpAddress, InetAddressMatcher); a custom RequestMatcher today. (1)

- `org.springframework.security.web.access`: `IpAddressAuthorizationManager`

### Gap `org.springframework.security.web.access.NoOpAccessDeniedHandler`, planned in unplanned: Handler variants (composite, by status, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.access`: `NoOpAccessDeniedHandler`

### Gap `org.springframework.security.web.access.PathPatternRequestTransformer`, planned in unplanned: Asking whether the current user may call a URL (for menus and views). (1)

- `org.springframework.security.web.access`: `PathPatternRequestTransformer`

### Gap `org.springframework.security.web.access.expression.*`, planned in roadmap/spring_boot_starter_security.md: SpEL in request rules (WebExpressionAuthorizationManager); access(AuthorizationManager) takes a function today. (4)

- `org.springframework.security.web.access.expression`: `DefaultHttpSecurityExpressionHandler`, `WebExpressionAuthorizationManager`, `WebExpressionAuthorizationManager.Builder`, `WebSecurityExpressionRoot`

### Gap `org.springframework.security.web.authentication.AbstractAuthenticationProcessingFilter`, planned in unplanned: The building blocks of a custom login filter (a base class, AuthenticationConverter); a custom login is a WebFilter calling the AuthenticationManager today. (1)

- `org.springframework.security.web.authentication`: `AbstractAuthenticationProcessingFilter`

### Gap `org.springframework.security.web.authentication.AuthenticationConverter`, planned in unplanned: The building blocks of a custom login filter (a base class, AuthenticationConverter); a custom login is a WebFilter calling the AuthenticationManager today. (1)

- `org.springframework.security.web.authentication`: `AuthenticationConverter`

### Gap `org.springframework.security.web.authentication.AuthenticationFilter`, planned in unplanned: The generic filter of an AuthenticationConverter and an AuthenticationManager; the port has one filter per login. (1)

- `org.springframework.security.web.authentication`: `AuthenticationFilter`

### Gap `org.springframework.security.web.authentication.DelegatingAuthenticationConverter`, planned in unplanned: The building blocks of a custom login filter (a base class, AuthenticationConverter); a custom login is a WebFilter calling the AuthenticationManager today. (1)

- `org.springframework.security.web.authentication`: `DelegatingAuthenticationConverter`

### Gap `org.springframework.security.web.authentication.DelegatingAuthenticationFailureHandler`, planned in unplanned: Handler variants (delegating, by exception, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.authentication`: `DelegatingAuthenticationFailureHandler`

### Gap `org.springframework.security.web.authentication.ExceptionMappingAuthenticationFailureHandler`, planned in unplanned: Handler variants (delegating, by exception, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.authentication`: `ExceptionMappingAuthenticationFailureHandler`

### Gap `org.springframework.security.web.authentication.HttpMessageConverterAuthenticationSuccessHandler*`, planned in unplanned: A login success answered as JSON (for single-page applications). (2)

- `org.springframework.security.web.authentication`: `HttpMessageConverterAuthenticationSuccessHandler`, `HttpMessageConverterAuthenticationSuccessHandler.AuthenticationSuccess`

### Gap `org.springframework.security.web.authentication.NoOpAuthenticationEntryPoint`, planned in unplanned: Handler variants (delegating, by exception, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.authentication`: `NoOpAuthenticationEntryPoint`

### Gap `org.springframework.security.*RememberMe*`, planned in roadmap/spring_boot_starter_security.md: Remember-me (rememberMe(), token-based and persistent). (9)

- `org.springframework.security.web.authentication`: `NullRememberMeServices`, `RememberMeServices`
- `org.springframework.security.web.authentication.rememberme`: `AbstractRememberMeServices`, `PersistentRememberMeToken`, `PersistentTokenBasedRememberMeServices`, `RememberMeAuthenticationException`, `RememberMeAuthenticationFilter`, `TokenBasedRememberMeServices`, `TokenBasedRememberMeServices.RememberMeTokenAlgorithm`

### Gap `org.springframework.security.web.authentication.RequestMatcherDelegatingAuthenticationManagerResolver*`, planned in roadmap/spring_boot_starter_security.md: An AuthenticationManager chosen per request, the base of multi-tenancy (several issuers). (2)

- `org.springframework.security.web.authentication`: `RequestMatcherDelegatingAuthenticationManagerResolver`, `RequestMatcherDelegatingAuthenticationManagerResolver.Builder`

### Gap `org.springframework.security.web.authentication.WebAuthenticationDetailsSource`, planned in unplanned: A pluggable source of the authentication details; the login filters make WebAuthenticationDetails themselves. (1)

- `org.springframework.security.web.authentication`: `WebAuthenticationDetailsSource`

### Gap `org.springframework.security.web.authentication.logout.DelegatingLogoutSuccessHandler`, planned in unplanned: Handler variants (delegating, by exception, no-op); a custom handler does the same. (1)

- `org.springframework.security.web.authentication.logout`: `DelegatingLogoutSuccessHandler`

### Gap `org.springframework.security.web.authentication.logout.HeaderWriterLogoutHandler`, planned in roadmap/spring_boot_starter_security.md: Clear-Site-Data on logout. (1)

- `org.springframework.security.web.authentication.logout`: `HeaderWriterLogoutHandler`

### Gap `org.springframework.security.web.authentication.ott`, planned in roadmap/spring_boot_starter_security.md: One-time token login (oneTimeTokenLogin(), magic links). (7)

- `org.springframework.security.web.authentication.ott`: `DefaultGenerateOneTimeTokenRequestResolver`, `GenerateOneTimeTokenFilter`, `GenerateOneTimeTokenRequestResolver`, `OneTimeTokenAuthenticationConverter`, `OneTimeTokenAuthenticationFilter`, `OneTimeTokenGenerationSuccessHandler`, `RedirectOneTimeTokenGenerationSuccessHandler`

### Gap `org.springframework.security.web.authentication.password`, planned in roadmap/spring_security_core.md: Compromised password checking (HaveIBeenPwnedRestApiPasswordChecker). (1)

- `org.springframework.security.web.authentication.password`: `HaveIBeenPwnedRestApiPasswordChecker`

### Gap `org.springframework.security.web.authentication.preauth`, planned in roadmap/spring_boot_starter_security.md: Pre-authentication (RequestHeaderAuthenticationFilter, a proxy that already logged the user in). (7)

- `org.springframework.security.web.authentication.preauth`: `AbstractPreAuthenticatedProcessingFilter`, `PreAuthenticatedAuthenticationProvider`, `PreAuthenticatedCredentialsNotFoundException`, `PreAuthenticatedGrantedAuthoritiesUserDetailsService`, `PreAuthenticatedGrantedAuthoritiesWebAuthenticationDetails`, `RequestAttributeAuthenticationFilter`, `RequestHeaderAuthenticationFilter`

### Gap `org.springframework.security.web.authentication.preauth.x509`, planned in roadmap/spring_boot_starter_security.md: X.509 client certificates (x509()); the web starter asks for them, no filter turns them into a user. (3)

- `org.springframework.security.web.authentication.preauth.x509`: `SubjectX500PrincipalExtractor`, `X509AuthenticationFilter`, `X509PrincipalExtractor`

### Gap `org.springframework.security.web.authentication.rememberme.*`, planned in roadmap/spring_boot_starter_security.md: Remember-me (rememberMe(), token-based and persistent). (5)

- `org.springframework.security.web.authentication.rememberme`: `CookieTheftException`, `InMemoryTokenRepositoryImpl`, `InvalidCookieException`, `JdbcTokenRepositoryImpl`, `PersistentTokenRepository`

### Gap `org.springframework.security.web.authentication.session.SessionLimit`, planned in unplanned: The session limit as a function of the user; maximumSessions(int) takes one number. (1)

- `org.springframework.security.web.authentication.session`: `SessionLimit`

### Gap `org.springframework.security.web.authentication.switchuser`, planned in roadmap/spring_boot_starter_security.md: Switch user (SwitchUserFilter, impersonation). (4)

- `org.springframework.security.web.authentication.switchuser`: `AuthenticationSwitchUserEvent`, `SwitchUserAuthorityChanger`, `SwitchUserFilter`, `SwitchUserGrantedAuthority`

### Gap `org.springframework.security.web.authentication.ui.DefaultOneTimeTokenSubmitPageGeneratingFilter`, planned in roadmap/spring_boot_starter_security.md: One-time token login (oneTimeTokenLogin(), magic links). (1)

- `org.springframework.security.web.authentication.ui`: `DefaultOneTimeTokenSubmitPageGeneratingFilter`

### Gap `org.springframework.security.web.firewall.CompositeRequestRejectedHandler`, planned in unplanned: Handler variants (composite); a custom handler does the same. (1)

- `org.springframework.security.web.firewall`: `CompositeRequestRejectedHandler`

### Gap `org.springframework.security.web.header.ContentSecurityPolicyNonce*`, planned in unplanned: A CSP nonce per request for inline scripts. (2)

- `org.springframework.security.web.header`: `ContentSecurityPolicyNonce`, `ContentSecurityPolicyNonceGeneratingFilter`

### Gap `org.springframework.security.web.header.writers.ClearSiteDataHeaderWriter*`, planned in roadmap/spring_boot_starter_security.md: Clear-Site-Data on logout. (2)

- `org.springframework.security.web.header.writers`: `ClearSiteDataHeaderWriter`, `ClearSiteDataHeaderWriter.Directive`

### Gap `org.springframework.security.web.header.writers.CrossOrigin*`, planned in roadmap/spring_boot_starter_security.md: DSL methods and writers for Cross-Origin-Opener/Embedder/Resource-Policy; addHeaderWriter with a StaticHeadersWriter today. (6)

- `org.springframework.security.web.header.writers`: `CrossOriginEmbedderPolicyHeaderWriter`, `CrossOriginEmbedderPolicyHeaderWriter.CrossOriginEmbedderPolicy`, `CrossOriginOpenerPolicyHeaderWriter`, `CrossOriginOpenerPolicyHeaderWriter.CrossOriginOpenerPolicy`, `CrossOriginResourcePolicyHeaderWriter`, `CrossOriginResourcePolicyHeaderWriter.CrossOriginResourcePolicy`

### Gap `org.springframework.security.web.header.writers.DelegatingRequestMatcherHeaderWriter`, planned in unplanned: A header written only for the requests a matcher matches. (1)

- `org.springframework.security.web.header.writers`: `DelegatingRequestMatcherHeaderWriter`

### Gap `org.springframework.security.web.header.writers.FeaturePolicyHeaderWriter`, planned in roadmap/spring_boot_starter_security.md: Feature-Policy, the older name of Permissions-Policy (planned as DSL methods). (1)

- `org.springframework.security.web.header.writers`: `FeaturePolicyHeaderWriter`

### Gap `org.springframework.security.web.header.writers.PermissionsPolicyHeaderWriter`, planned in roadmap/spring_boot_starter_security.md: DSL methods and writers for Permissions-Policy; addHeaderWriter with a StaticHeadersWriter today. (1)

- `org.springframework.security.web.header.writers`: `PermissionsPolicyHeaderWriter`

### Gap `org.springframework.security.*.jackson.*`, planned in roadmap/spring_boot_starter_security.md: JSON forms of the security types, which a shared session store needs (planned with it); the port's sessions live in memory. (2)

- `org.springframework.security.web.jackson`: `WebJacksonModule`, `WebServletJacksonModule`

### Gap `org.springframework.security.web.session.ForceEagerSessionCreationFilter`, planned in roadmap/spring_boot_starter_security.md: The always and never session creation policies. (1)

- `org.springframework.security.web.session`: `ForceEagerSessionCreationFilter`

### Gap `org.springframework.security.web.session.HttpSession*Event`, planned in unplanned: Session lifecycle events (created, destroyed, id changed); the web starter publishes none. (3)

- `org.springframework.security.web.session`: `HttpSessionCreatedEvent`, `HttpSessionDestroyedEvent`, `HttpSessionIdChangedEvent`

### Gap `org.springframework.security.web.session.*InvalidSession*`, planned in roadmap/spring_boot_starter_security.md: Invalid session detection (invalidSessionUrl). (4)

- `org.springframework.security.web.session`: `InvalidSessionAccessDeniedHandler`, `InvalidSessionStrategy`, `RequestedUrlRedirectInvalidSessionStrategy`, `SimpleRedirectInvalidSessionStrategy`

### Gap `org.springframework.security.web.transport.*`, planned in roadmap/spring_boot_starter_security.md: Redirect to HTTPS (redirectToHttps(), port mapping). (1)

- `org.springframework.security.web.transport`: `HttpsRedirectFilter`

### Gap `org.springframework.security.web.util.matcher.ParameterRequestMatcher`, planned in unplanned: A matcher on a request parameter; a custom RequestMatcher today. (1)

- `org.springframework.security.web.util.matcher`: `ParameterRequestMatcher`

### Found types with members missing (46)

- `org.springframework.security.web.DefaultSecurityFilterChain`, 2 of 5: `setBeanFactory`, `setBeanName`
- `org.springframework.security.web.FilterChainProxy`, 6 of 9: `afterPropertiesSet`, `getFilterChains`, `getFilters`, `setFilterChainDecorator`, `setFilterChainValidator`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.access.AccessDeniedHandlerImpl`, 2 of 3: `logger`, `setErrorPage`
- `org.springframework.security.web.access.ExceptionTranslationFilter`, 8 of 11: `afterPropertiesSet`, `getAuthenticationTrustResolver`, `messages`, `sendStartAuthentication`, `setAuthenticationTrustResolver`, `setMessageSource`, `setSecurityContextHolderStrategy`, `setThrowableAnalyzer`
- `org.springframework.security.web.access.intercept.AuthorizationFilter`, 6 of 8: `isObserveOncePerRequest`, `setAuthorizationEventPublisher`, `setFilterAsyncDispatch`, `setFilterErrorDispatch`, `setObserveOncePerRequest`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.access.intercept.RequestMatcherDelegatingAuthorizationManager`, 1 of 2: `builder`
- `org.springframework.security.web.access.intercept.RequestMatcherDelegatingAuthorizationManager$Builder$AuthorizedUrl` (Dart `AuthorizedUrl`), 1 of 10: `rememberMe`
- `org.springframework.security.web.authentication.AnonymousAuthenticationFilter`, 4 of 7: `afterPropertiesSet`, `createAuthentication`, `setAuthenticationDetailsSource`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.authentication.AuthenticationEntryPointFailureHandler`, 1 of 2: `setRethrowAuthenticationServiceException`
- `org.springframework.security.web.authentication.DelegatingAuthenticationEntryPoint`, 2 of 3: `afterPropertiesSet`, `builder`
- `org.springframework.security.web.authentication.LoginUrlAuthenticationEntryPoint`, 12 of 14: `afterPropertiesSet`, `buildHttpsRedirectUrlForRequest`, `buildRedirectUrlToLoginPage`, `determineUrlToUseForThisRequest`, `getPortMapper`, `getServerPort`, `isForceHttps`, `isUseForward`, `setFavorRelativeUris`, `setForceHttps`, `setPortMapper`, `setUseForward`
- `org.springframework.security.web.authentication.SavedRequestAwareAuthenticationSuccessHandler`, 1 of 3: `logger`
- `org.springframework.security.web.authentication.SimpleUrlAuthenticationFailureHandler`, 9 of 10: `getRedirectStrategy`, `isAllowSessionCreation`, `isUseForward`, `logger`, `saveException`, `setAllowSessionCreation`, `setDefaultFailureUrl`, `setRedirectStrategy`, `setUseForward`
- `org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter`, 7 of 11: `SPRING_SECURITY_FORM_PASSWORD_KEY`, `SPRING_SECURITY_FORM_USERNAME_KEY`, `attemptAuthentication`, `obtainPassword`, `obtainUsername`, `setDetails`, `setPostOnly`
- `org.springframework.security.web.authentication.logout.LogoutFilter`, 3 of 5: `requiresLogout`, `setFilterProcessesUrl`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.authentication.logout.SecurityContextLogoutHandler`, 3 of 7: `logger`, `setClearAuthentication`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.authentication.session.ConcurrentSessionControlAuthenticationStrategy`, 4 of 7: `allowableSessionsExceeded`, `getMaximumSessionsForThisUser`, `messages`, `setMessageSource`
- `org.springframework.security.web.authentication.ui.DefaultLoginPageGeneratingFilter`, 18 of 23: `DEFAULT_LOGIN_PAGE_URL`, `ERROR_PARAMETER_NAME`, `getLoginPageUrl`, `isEnabled`, `setAuthenticationUrl`, `setFailureUrl`, `setLoginPageUrl`, `setLogoutSuccessUrl`, `setOauth2LoginEnabled`, `setOneTimeTokenEnabled`, `setOneTimeTokenGenerationUrl`, `setPasskeysEnabled`, `setRememberMeParameter`, `setResolveHeaders`, `setResolveHiddenInputs`, `setSaml2AuthenticationUrlToProviderName`, `setSaml2LoginEnabled`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.authentication.ui.DefaultLogoutPageGeneratingFilter`, 2 of 2: `doFilterInternal`, `setResolveHiddenInputs`
- `org.springframework.security.web.authentication.www.BasicAuthenticationEntryPoint`, 2 of 5: `afterPropertiesSet`, `setCharset`
- `org.springframework.security.web.authentication.www.BasicAuthenticationFilter`, 13 of 16: `afterPropertiesSet`, `authenticationIsRequired`, `doFilterInternal`, `getCredentialsCharset`, `isIgnoreFailure`, `onSuccessfulAuthentication`, `onUnsuccessfulAuthentication`, `setAuthenticationConverter`, `setAuthenticationDetailsSource`, `setCredentialsCharset`, `setMfaEnabled`, `setRememberMeServices`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.context.DelegatingSecurityContextRepository`, 1 of 3: `loadDeferredContext`
- `org.springframework.security.web.context.HttpSessionSecurityContextRepository`, 6 of 11: `generateNewContext`, `loadDeferredContext`, `logger`, `setAllowSessionCreation`, `setDisableUrlRewriting`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.context.NullSecurityContextRepository`, 1 of 3: `setSecurityContextHolderStrategy`
- `org.springframework.security.web.context.RequestAttributeSecurityContextRepository`, 3 of 5: `DEFAULT_REQUEST_ATTR_NAME`, `loadDeferredContext`, `setSecurityContextHolderStrategy`
- `org.springframework.security.web.context.SecurityContextHolderFilter`, 1 of 2: `setSecurityContextHolderStrategy`
- `org.springframework.security.web.context.SecurityContextRepository`, 1 of 3: `loadDeferredContext`
- `org.springframework.security.web.csrf.CookieCsrfTokenRepository`, 1 of 10: `setCookieCustomizer`
- `org.springframework.security.web.csrf.CsrfAuthenticationStrategy`, 1 of 2: `setRequestHandler`
- `org.springframework.security.web.csrf.CsrfFilter`, 2 of 5: `DEFAULT_CSRF_MATCHER`, `skipRequest`
- `org.springframework.security.web.csrf.CsrfTokenRepository`, 1 of 4: `loadDeferredToken`
- `org.springframework.security.web.csrf.CsrfTokenRequestAttributeHandler`, 1 of 2: `setCsrfRequestAttributeName`
- `org.springframework.security.web.csrf.XorCsrfTokenRequestAttributeHandler`, 1 of 3: `setSecureRandom`
- `org.springframework.security.web.firewall.HttpFirewall`, 2 of 2: `getFirewalledRequest`, `getFirewalledResponse`
- `org.springframework.security.web.firewall.StrictHttpFirewall`, 22 of 27: `ALLOWED_HEADER_NAMES`, `ALLOWED_HEADER_VALUES`, `ALLOWED_PARAMETER_NAMES`, `ALLOWED_PARAMETER_VALUES`, `getDecodedUrlBlacklist`, `getDecodedUrlBlocklist`, `getEncodedUrlBlocklist`, `getFirewalledRequest`, `getFirewalledResponse`, `setAllowNull`, `setAllowUrlEncodedCarriageReturn`, `setAllowUrlEncodedDoubleSlash`, `setAllowUrlEncodedLineFeed`, `setAllowUrlEncodedLineSeparator`, `setAllowUrlEncodedParagraphSeparator`, `setAllowedHeaderNames`, `setAllowedHeaderValues`, `setAllowedHostnames`, `setAllowedHttpMethods`, `setAllowedParameterNames`, `setAllowedParameterValues`, `setUnsafeAllowAnyHttpMethod`
- `org.springframework.security.web.header.HeaderWriterFilter`, 2 of 2: `doFilterInternal`, `setShouldWriteHeadersEagerly`
- `org.springframework.security.web.header.writers.HstsHeaderWriter`, 2 of 5: `setMaxAgeInSeconds`, `setRequestMatcher`
- `org.springframework.security.web.method.annotation.AuthenticationPrincipalArgumentResolver` (Dart `SecurityArgumentResolver`), 3 of 5: `setBeanResolver`, `setSecurityContextHolderStrategy`, `setTemplateDefaults`
- `org.springframework.security.web.method.annotation.CurrentSecurityContextArgumentResolver` (Dart `SecurityArgumentResolver`), 3 of 5: `setBeanResolver`, `setSecurityContextHolderStrategy`, `setTemplateDefaults`
- `org.springframework.security.web.savedrequest.CookieRequestCache`, 4 of 7: `getMatchingRequest`, `getRequest`, `logger`, `setCookieCustomizer`
- `org.springframework.security.web.savedrequest.HttpSessionRequestCache`, 5 of 9: `getMatchingRequest`, `getRequest`, `logger`, `setCreateSessionAllowed`, `setSessionAttrName`
- `org.springframework.security.web.savedrequest.NullRequestCache`, 2 of 4: `getMatchingRequest`, `getRequest`
- `org.springframework.security.web.savedrequest.RequestCache`, 2 of 4: `getMatchingRequest`, `getRequest`
- `org.springframework.security.web.servlet.util.matcher.PathPatternRequestMatcher`, 3 of 5: `pathPattern`, `withDefaults`, `withPathPatternParser`
- `org.springframework.security.web.servletapi.SecurityContextHolderAwareRequestFilter`, 7 of 9: `afterPropertiesSet`, `setAuthenticationEntryPoint`, `setAuthenticationManager`, `setLogoutHandlers`, `setRolePrefix`, `setSecurityContextHolderStrategy`, `setSecurityContextRepository`
- `org.springframework.security.web.util.matcher.IpAddressMatcher` (Dart `IpRange`), 1 of 1: `matches`

### Left out

- **internal** (21)
  - `org.springframework.security.web.FilterChainProxy$*` (3, proposed): Decorators and validators of the filter chains; FilterChainProxy runs the chains itself.
  - `org.springframework.security.web.WebAttributes` (1, proposed): Names of request and session attributes of Spring's own code.
  - `org.springframework.security.web.access.intercept.RequestKey` (1, proposed): A key of the old access API's request metadata.
  - `org.springframework.security.web.authentication.AbstractAuthenticationTargetUrlRequestHandler` (1, proposed): The base of the URL handlers; SavedRequestAwareAuthenticationSuccessHandler and SimpleUrlLogoutSuccessHandler have their settings themselves.
  - `org.springframework.security.web.authentication.logout.CompositeLogoutHandler` (1, proposed): LogoutFilter takes the list of LogoutHandlers itself.
  - `org.springframework.security.web.authentication.logout.LogoutSuccessEventPublishingLogoutHandler` (1, proposed): LogoutFilter publishes the LogoutSuccessEvent itself.
  - `org.springframework.security.web.authentication.ui.DefaultResourcesFilter` (1, proposed): Serves the CSS of the generated login and logout pages; the port's generated pages use no stylesheet.
  - `org.springframework.security.web.authentication.www.BasicAuthenticationConverter` (1, proposed): BasicAuthenticationFilter parses the Authorization header itself, with the same steps.
  - `org.springframework.security.web.header.Header` (1, proposed): A header name and values for StaticHeadersWriter; the port's StaticHeadersWriter takes the name and value.
  - `org.springframework.security.web.header.writers.CompositeHeaderWriter` (1, proposed): HeaderWriterFilter takes the list of HeaderWriters itself.
  - `org.springframework.security.web.savedrequest.Enumerator` (1, proposed): A servlet-style enumeration helper of the saved request.
  - `org.springframework.security.web.savedrequest.FastHttpDateFormat` (1, proposed): A date format helper of the saved request.
  - `org.springframework.security.web.session.SessionManagementFilter` (1, proposed): Runs the session strategy for logins outside the login filters and detects invalid sessions; the port's login filters run the SessionAuthenticationStrategy themselves.
  - `org.springframework.security.web.util.RedirectUrlBuilder` (1, proposed): URL, redirect, escaping and exception helpers of Spring's own code.
  - `org.springframework.security.web.util.TextEscapeUtils` (1, proposed): URL, redirect, escaping and exception helpers of Spring's own code.
  - `org.springframework.security.web.util.Throwable*` (2, proposed): URL, redirect, escaping and exception helpers of Spring's own code.
  - `org.springframework.security.web.util.UrlUtils` (1, proposed): URL, redirect, escaping and exception helpers of Spring's own code.
  - `org.springframework.security.web.util.matcher.RequestMatcherEntry` (1, proposed): A pair of a matcher and a value; the port's lists hold Dart records.
- **jvm** (20)
  - `org.springframework.security.web.FilterInvocation` (1, proposed): The servlet request, response and chain of one filter call.
  - `org.springframework.security.web.authentication.Forward*` (2, proposed): Servlet forwards (RequestDispatcher); the port's handlers redirect or answer.
  - `org.springframework.security.web.authentication.logout.ForwardLogoutSuccessHandler` (1, proposed): Servlet forwards (RequestDispatcher); the port's handlers redirect or answer.
  - `org.springframework.security.web.authentication.preauth.j2ee.*` (3, proposed): Java EE container pre-authentication.
  - `org.springframework.security.web.authentication.preauth.websphere.*` (2, proposed): WebSphere's container pre-authentication.
  - `org.springframework.security.web.context.AbstractSecurityWebApplicationInitializer` (1, proposed): Registers the filter in a servlet container.
  - `org.springframework.security.web.context.request.async.*` (2, proposed): The servlet API's asynchronous requests; the port's context follows the Zone across await.
  - `org.springframework.security.web.context.support.*` (1, proposed): Bean lookups in the servlet context.
  - `org.springframework.security.web.firewall.FirewalledRequest` (1, proposed): The servlet request wrapper of the firewall.
  - `org.springframework.security.web.jaasapi` (1, decided (docs/security-spring-comparison.md)): JAAS, a Java platform API.
  - `org.springframework.security.web.servletapi.SecurityContextHolderAwareRequestWrapper` (1, proposed): The servlet request wrapper; the port's request has principal itself.
  - `org.springframework.security.web.session.DisableEncodeUrlFilter` (1, proposed): Turns off the servlet API's session ids in URLs; the port never puts them there.
  - `org.springframework.security.web.session.HttpSessionEventPublisher` (1, proposed): A servlet HttpSessionListener; the port's SessionRegistryImpl asks the session repository which sessions live.
  - `org.springframework.security.web.util.OnCommittedResponseWrapper` (1, proposed): A servlet response wrapper.
  - `org.springframework.security.web.util.matcher.DispatcherTypeRequestMatcher` (1, decided (docs/security-spring-comparison.md)): Servlet dispatch types; Dart has no servlet dispatches.
- **differs** (189)
  - `org.springframework.security.web.access.intercept.RequestMatcherDelegatingAuthorizationManager$Builder` (1, proposed): RequestMatcherDelegatingAuthorizationManager's constructor takes the (matcher, manager) list; AuthorizeHttpRequestsConfigurer builds it.
  - `org.springframework.security.web.authentication.DelegatingAuthenticationEntryPoint$Builder` (1, proposed): DelegatingAuthenticationEntryPoint's constructor takes the (matcher, entry point) list and the default.
  - `org.springframework.security.web.authentication.SimpleUrlAuthenticationSuccessHandler` (1, proposed): SavedRequestAwareAuthenticationSuccessHandler with alwaysUseDefaultTargetUrl (formLogin's defaultSuccessUrl(url, alwaysUse true)).
  - `org.springframework.security.*Reactive*` (7, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.web.authentication.session.*SessionFixationProtection*` (4, proposed): A new session id at login only (ChangeSessionIdAuthenticationStrategy); migrateSession and newSession are not offered.
  - `org.springframework.security.web.authentication.www.Digest*` (2, decided (docs/security-spring-comparison.md)): Digest authentication; Spring advises against it (passwords in plain text or MD5 on the server). Basic over TLS or form login instead.
  - `org.springframework.security.web.authentication.www.NonceExpiredException` (1, decided (docs/security-spring-comparison.md)): Digest authentication; Spring advises against it (passwords in plain text or MD5 on the server). Basic over TLS or form login instead.
  - `org.springframework.security.web.csrf.DeferredCsrfToken` (1, proposed): CsrfTokenRequestHandler.handle receives a CsrfToken Function(), loaded on first use.
  - `org.springframework.security.web.debug.DebugFilter` (1, proposed): The security filters log what they do at the debug level; no debug filter.
  - `org.springframework.security.web.firewall.DefaultHttpFirewall` (1, proposed): StrictHttpFirewall only, the secure default; no lenient firewall.
  - `org.springframework.security.web.firewall.DefaultRequestRejectedHandler` (1, proposed): Rejected requests get HttpStatusRequestRejectedHandler's 400 by default.
  - `org.springframework.security.web.header.writers.ContentSecurityPolicyHeaderWriter` (1, proposed): HeadersConfigurer.contentSecurityPolicy(policy) writes it with a StaticHeadersWriter; the report-only form is missing (planned with the other DSL methods in roadmap/spring_boot_starter_security.md).
  - `org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter*` (2, proposed): HeadersConfigurer.referrerPolicy(policy) writes it with a StaticHeadersWriter.
  - `org.springframework.security.web.header.writers.XContentTypeOptionsHeaderWriter` (1, proposed): HeadersConfigurer.contentTypeOptions(enabled:) writes it with a StaticHeadersWriter.
  - `org.springframework.security.web.header.writers.XXssProtectionHeaderWriter*` (2, proposed): HeadersConfigurer.xssProtection(enabled:) writes it with a StaticHeadersWriter.
  - `org.springframework.security.web.header.writers.frameoptions.XFrameOptionsHeaderWriter` (1, proposed): HeadersConfigurer.frameOptions(XFrameOptionsMode) writes it with a StaticHeadersWriter.
  - `org.springframework.security.web.http.SecurityHeaders` (1, proposed): OAuth2AccessTokenHeaders.of writes the Authorization header of a token (Bearer, or DPoP with its proof).
  - `org.springframework.security.web.method.annotation.CsrfTokenArgumentResolver` (1, proposed): A handler gets the token with csrfTokenOf(request); no CsrfToken controller parameter.
  - `org.springframework.security.web.reactive.*` (3, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.web.savedrequest.DefaultSavedRequest*` (2, proposed): The request caches keep the saved request's address only (a signed cookie or a session attribute), not its headers and parameters.
  - `org.springframework.security.web.savedrequest.RequestCacheAwareFilter` (1, proposed): After the login the browser is redirected to the saved address; the saved request is not replayed.
  - `org.springframework.security.web.savedrequest.SavedCookie` (1, proposed): The request caches keep the saved request's address only (a signed cookie or a session attribute), not its cookies.
  - `org.springframework.security.web.savedrequest.SavedRequest` (1, proposed): The port saves only the path and query to go back to (RequestCache.getRedirectUrl), not the request's headers and parameters.
  - `org.springframework.security.web.savedrequest.SimpleSavedRequest` (1, proposed): The request caches keep the saved request's address only (a signed cookie or a session attribute), not its headers and parameters.
  - `org.springframework.security.web.server.*` (140, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.security.web.servlet.support.csrf.CsrfRequestDataValueProcessor` (1, proposed): Adds the token to forms of server-side views; the port has no view layer, a page reads the CsrfToken request attribute or the cookie.
  - `org.springframework.security.web.servlet.util.matcher.PathPatternRequestMatcher$Builder` (1, proposed): PathPatternRequestMatcher's constructor takes the pattern and the method.
  - `org.springframework.security.web.session.ConcurrentSessionFilter` (1, proposed): A session above the limit is removed from the repository, not marked expired, so the old browser is simply logged out; no expiredUrl. The tool finds SessionRegistryImpl under this name because its documentation mentions the filter.
  - `org.springframework.security.web.session.SessionInformationExpired*` (2, proposed): A session above the limit is removed from the repository, not marked expired, so the old browser is simply logged out; no expiredUrl (ConcurrentSessionFilter has no counterpart).
  - `org.springframework.security.web.session.SimpleRedirectSessionInformationExpiredStrategy` (1, proposed): A session above the limit is removed from the repository, not marked expired, so the old browser is simply logged out; no expiredUrl (ConcurrentSessionFilter has no counterpart).
  - `org.springframework.security.web.util.matcher.ELRequestMatcher` (1, decided (docs/security-spring-comparison.md)): A SpEL request matcher for the XML namespace's entry points; the port is configured in Dart code.
  - `org.springframework.security.web.util.matcher.RegexRequestMatcher` (1, decided (docs/security-spring-comparison.md)): No regex matcher on purpose, one path model (the router's PathPattern).
  - `org.springframework.security.web.util.matcher.RequestMatcherEditor` (1, decided (docs/security-spring-comparison.md)): A property editor turning XML text into a matcher; the port is configured in Dart code.
  - `org.springframework.security.web.util.matcher.RequestMatchers` (1, proposed): AndRequestMatcher, OrRequestMatcher and NegatedRequestMatcher combine matchers.

## spring-security-webauthn

### Gap `org.springframework.security.web.webauthn`, planned in roadmap/spring_boot_starter_security.md: Passkeys (webAuthn()); needs COSE keys and CBOR attestation parsing. (77)

- `org.springframework.security.web.webauthn.api`: `AttestationConveyancePreference`, `AuthenticationExtensionsClientInput`, `AuthenticationExtensionsClientInputs`, `AuthenticationExtensionsClientOutput`, `AuthenticationExtensionsClientOutputs`, `AuthenticatorAssertionResponse`, `AuthenticatorAssertionResponse.AuthenticatorAssertionResponseBuilder`, `AuthenticatorAttachment`, `AuthenticatorAttestationResponse`, `AuthenticatorAttestationResponse.AuthenticatorAttestationResponseBuilder`, `AuthenticatorResponse`, `AuthenticatorSelectionCriteria`, `AuthenticatorSelectionCriteria.AuthenticatorSelectionCriteriaBuilder`, `AuthenticatorTransport`, `Bytes`, `COSEAlgorithmIdentifier`, `CredProtectAuthenticationExtensionsClientInput`, `CredProtectAuthenticationExtensionsClientInput.CredProtect`, `CredProtectAuthenticationExtensionsClientInput.CredProtect.ProtectionPolicy`, `CredentialPropertiesOutput`, `CredentialPropertiesOutput.ExtensionOutput`, `CredentialRecord`, `ImmutableAuthenticationExtensionsClientInput`, `ImmutableAuthenticationExtensionsClientInputs`, `ImmutableAuthenticationExtensionsClientOutputs`, `ImmutableCredentialRecord`, `ImmutableCredentialRecord.ImmutableCredentialRecordBuilder`, `ImmutablePublicKeyCose`, `ImmutablePublicKeyCredentialUserEntity`, `ImmutablePublicKeyCredentialUserEntity.PublicKeyCredentialUserEntityBuilder`, `PublicKeyCose`, `PublicKeyCredential`, `PublicKeyCredential.PublicKeyCredentialBuilder`, `PublicKeyCredentialCreationOptions`, `PublicKeyCredentialCreationOptions.PublicKeyCredentialCreationOptionsBuilder`, `PublicKeyCredentialDescriptor`, `PublicKeyCredentialDescriptor.PublicKeyCredentialDescriptorBuilder`, `PublicKeyCredentialParameters`, `PublicKeyCredentialRequestOptions`, `PublicKeyCredentialRequestOptions.PublicKeyCredentialRequestOptionsBuilder`, `PublicKeyCredentialRpEntity`, `PublicKeyCredentialRpEntity.PublicKeyCredentialRpEntityBuilder`, `PublicKeyCredentialType`, `PublicKeyCredentialUserEntity`, `ResidentKeyRequirement`, `UserVerificationRequirement`
- `org.springframework.security.web.webauthn.authentication`: `HttpSessionPublicKeyCredentialRequestOptionsRepository`, `PublicKeyCredentialRequestOptionsFilter`, `PublicKeyCredentialRequestOptionsRepository`, `WebAuthnAuthentication`, `WebAuthnAuthentication.Builder`, `WebAuthnAuthenticationFilter`, `WebAuthnAuthenticationProvider`, `WebAuthnAuthenticationRequestToken`
- `org.springframework.security.web.webauthn.management`: `CredentialRecordOwnerAuthorizationManager`, `ImmutablePublicKeyCredentialCreationOptionsRequest`, `ImmutablePublicKeyCredentialRequestOptionsRequest`, `ImmutableRelyingPartyRegistrationRequest`, `JdbcPublicKeyCredentialUserEntityRepository`, `JdbcUserCredentialRepository`, `MapPublicKeyCredentialUserEntityRepository`, `MapUserCredentialRepository`, `PublicKeyCredentialCreationOptionsRequest`, `PublicKeyCredentialRequestOptionsRequest`, `PublicKeyCredentialUserEntityRepository`, `RelyingPartyAuthenticationRequest`, `RelyingPartyPublicKey`, `RelyingPartyRegistrationRequest`, `UserCredentialRepository`, `WebAuthnRelyingPartyOperations`, `Webauthn4JRelyingPartyOperations`
- `org.springframework.security.web.webauthn.registration`: `DefaultWebAuthnRegistrationPageGeneratingFilter`, `HttpSessionPublicKeyCredentialCreationOptionsRepository`, `PublicKeyCredentialCreationOptionsFilter`, `PublicKeyCredentialCreationOptionsRepository`, `WebAuthnRegistrationFilter`, `WebAuthnRegistrationFilter.SuccessfulUserRegistrationResponse`

### Gap `org.springframework.security.*.jackson.*`, planned in roadmap/spring_boot_starter_security.md: JSON forms of the security types, which a shared session store needs (planned with it); the port's sessions live in memory. (1)

- `org.springframework.security.web.webauthn.jackson`: `WebauthnJacksonModule`
