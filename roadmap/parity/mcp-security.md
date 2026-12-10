# MCP Security (Spring AI community)

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

A community project the Spring AI reference documents ("MCP Security (WIP)", not endorsed by Spring AI yet). 0.1.15 (2 December 2026) is the newest version on Maven Central and follows Spring Boot 4.2.0, Spring AI 2.1.0 and the MCP Java SDK 2.2.0.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `mcp-authorization-server` | out (differs), decided (docs/security-spring-comparison.md): An authorization server; use an identity provider (Keycloak, Auth0, ...). |  |  |  |  |  |
| `mcp-authorization-server-spring-boot` | out (differs), decided (docs/security-spring-comparison.md): An authorization server; use an identity provider (Keycloak, Auth0, ...). |  |  |  |  |  |
| `mcp-client-security` | in | 0 / 28 | 28 | 0 | 0 / 0 | 0 / 0 |
| `mcp-client-security-spring-boot` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 2 |
| `mcp-security-common` | in | 0 / 3 | 3 | 0 | 0 / 0 | 0 / 0 |
| `mcp-server-security` | in | 0 / 17 | 17 | 0 | 0 / 0 | 0 / 0 |
| `mcp-server-security-spring-boot` | in | 1 / 1 | 0 | 0 | 2 / 3 | 1 / 2 |

## mcp-client-security

### Gap `org.springaicommunity.mcp.security.client.sync.AuthenticationMcpTransportContextProvider`, planned in roadmap/spring_ai_mcp.md: The caller's authentication handed to the MCP client transport (transportContextProvider), for tokens per user. (1)

- `org.springaicommunity.mcp.security.client.sync`: `AuthenticationMcpTransportContextProvider`

### Gap `org.springaicommunity.mcp.security.client.sync.config.McpClientOAuth2Configurer`, planned in unplanned: The application's security chain set up for the MCP client's OAuth2 login (redirects, the client ID metadata document's endpoint). (1)

- `org.springaicommunity.mcp.security.client.sync.config`: `McpClientOAuth2Configurer`

### Gap `org.springaicommunity.mcp.security.client.sync.oauth2.http.client.*`, planned in unplanned: OAuth2 tokens on the MCP client's HTTP transport (authorization code, client credentials), with dynamic client registration or a client ID metadata document and scope step-up on a 401 or 403; the transport sends fixed headers today. (6)

- `org.springaicommunity.mcp.security.client.sync.oauth2.http.client`: `OAuth2AuthorizationCodeSyncHttpRequestCustomizer`, `OAuth2CimdHttpClientTransportCustomizer`, `OAuth2CimdSyncAuthorizationErrorHandler`, `OAuth2ClientCredentialsSyncHttpRequestCustomizer`, `OAuth2DcrHttpClientTransportCustomizer`, `OAuth2DcrSyncAuthorizationErrorHandler`

### Gap `org.springaicommunity.mcp.security.client.sync.oauth2.metadata.*`, planned in unplanned: The client's discovery of the protected resource metadata (RFC 9728) and of the authorization server from the WWW-Authenticate challenge. (4)

- `org.springaicommunity.mcp.security.client.sync.oauth2.metadata`: `McpMetadata`, `McpMetadataDiscoveryService`, `ProtectedResourceMetadata`, `WwwAuthenticateParameters`

### Gap `org.springaicommunity.mcp.security.client.sync.oauth2.registration.*`, planned in unplanned: Dynamic client registration (RFC 7591), client ID metadata documents (CIMD) and scope step-up of the MCP client. (16)

- `org.springaicommunity.mcp.security.client.sync.oauth2.registration`: `DefaultMcpOAuth2DcrClientManager`, `DynamicClientRegistrationParameterNames`, `DynamicClientRegistrationRequest`, `DynamicClientRegistrationRequest.Builder`, `DynamicClientRegistrationResponse`, `DynamicClientRegistrationService`, `InMemoryMcpClientRegistrationRepository`, `McpClientRegistrationRepository`, `McpOAuth2DcrClientManager`, `OidcApplicationType`, `ScopeStepUp`, `ScopeStepUpMcpOAuth2DcrClientManager`
- `org.springaicommunity.mcp.security.client.sync.oauth2.registration.cimd`: `ClientAlreadyExistsException`, `DefaultMcpOAuth2CimdClientManager`, `McpOAuth2CimdClientManager`
- `org.springaicommunity.mcp.security.client.sync.oauth2.registration.cimd.web`: `OAuth2CimdEndpointFilter`

### Left out

- **differs** (3)
  - `org.springaicommunity.mcp.security.client.sync.oauth2.webclient.*` (3, proposed): The same OAuth2 support for WebClient, the reactive HTTP client; the port's MCP client transport sends through an HttpTransport (the gap is recorded on the HTTP client customizers).

## mcp-client-security-spring-boot

### Gap `org.springaicommunity.mcp.security.client.boot.*`, planned in unplanned: The properties of the MCP client's dynamic client registration. (2)

- `org.springaicommunity.mcp.security.client.boot`: `McpOAuth2ClientProperties`, `McpOAuth2ClientProperties.DynamicClientRegistration`

### Property gaps (2)

- `spring.ai.mcp.client.authorization.dynamic-client-registration.allow-loopback-addresses` (Boolean, default `false`), planned in unplanned
- `spring.ai.mcp.client.authorization.dynamic-client-registration.enabled` (Boolean, default `false`), planned in unplanned

### Auto-configurations (2), compared by their beans and properties

`McpOAuth2ClientAutoConfiguration`, `HttpClientStreamableHttpTransportAutoConfiguration`

## mcp-security-common

### Gap `org.springaicommunity.mcp.security.common.url.*`, planned in unplanned: Checks of the URLs the MCP client's OAuth2 flow discovers (https, no loopback unless allowed); part of the client's OAuth2 support. (3)

- `org.springaicommunity.mcp.security.common.url`: `DefaultUrlValidator`, `InvalidUrlException`, `UrlValidator`

## mcp-server-security

### Gap `org.springaicommunity.mcp.security.server.apikey.*`, planned in roadmap/spring_boot_starter_security.md: API-key authentication (keys, their repository, the filter and provider); the security starter's roadmap plans API keys with opaque tokens. The tool finds the AI starter's model ApiKey under ApiKey. (11)

- `org.springaicommunity.mcp.security.server.apikey`: `ApiKey`, `ApiKeyEntity`, `ApiKeyEntityRepository`, `ApiKeyImpl`
- `org.springaicommunity.mcp.security.server.apikey.authentication`: `ApiKeyAuthenticationProvider`, `ApiKeyAuthenticationToken`
- `org.springaicommunity.mcp.security.server.apikey.memory`: `ApiKeyEntityImpl`, `ApiKeyEntityImpl.Builder`, `InMemoryApiKeyEntityRepository`
- `org.springaicommunity.mcp.security.server.apikey.web`: `ApiKeyAuthenticationConverter`, `ApiKeyAuthenticationFilter`

### Gap `org.springaicommunity.mcp.security.server.config.McpApiKeyConfigurer`, planned in roadmap/spring_boot_starter_security.md: API-key authentication of the MCP server (mcpServerApiKey()); the security starter's roadmap plans API keys with opaque tokens, not for MCP specifically. (1)

- `org.springaicommunity.mcp.security.server.config`: `McpApiKeyConfigurer`

### Gap `org.springaicommunity.mcp.security.server.config.McpServerOAuth2Configurer`, planned in roadmap/spring_ai_mcp.md: The MCP server as an OAuth 2.1 resource server (mcpServerOAuth2()); the security starter's JWT resource server works on its endpoint, without the MCP parts below. (1)

- `org.springaicommunity.mcp.security.server.config`: `McpServerOAuth2Configurer`

### Gap `org.springaicommunity.mcp.security.server.oauth2.*`, planned in roadmap/spring_ai_mcp.md: Protected resource metadata (RFC 9728) named in the WWW-Authenticate challenge, and the token's audience checked against the server's resource identifier (RFC 8707); JwtAudienceValidator checks a fixed audience today. (4)

- `org.springaicommunity.mcp.security.server.oauth2.authentication`: `BearerResourceMetadataTokenAuthenticationEntryPoint`
- `org.springaicommunity.mcp.security.server.oauth2.jwt`: `AudienceValidationJwtDecoder`, `JwtResourceValidator`
- `org.springaicommunity.mcp.security.server.oauth2.metadata`: `ResourceIdentifier`

### Left out

- **differs** (7)
  - `org.springaicommunity.mcp.security.server.config.SessionBindingConfigurer` (1, proposed): McpHttpServerTransport binds each session to the principal that opened it and answers 404 to a request from another user or none; always on, no configurer.
  - `org.springaicommunity.mcp.security.server.session.*` (4, proposed): McpHttpServerTransport binds each session to the principal that opened it and answers 404 to a request from another user or none; always on, kept with the session, no repository.
  - `org.springaicommunity.mcp.security.server.web.OriginValidationFilter` (1, proposed): McpHttpServerTransport refuses a browser request whose Origin is not allowed (spring.ai.mcp.server.allowed-origins and allowed-origin-patterns), against DNS rebinding.
  - `org.springaicommunity.mcp.security.server.web.OriginValidationWebFilter` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).

## mcp-server-security-spring-boot

### Found types with members missing (1)

- `org.springaicommunity.mcp.security.server.boot.McpServerSecurityProperties` (Dart `McpServerProperties`), 2 of 3: `CONFIG_PREFIX`, `getAllowedHosts`

### Property gaps (1)

- `spring.ai.mcp.server.security.allowed-hosts` (List<String>), planned in unplanned

### Properties the port names otherwise (1)

- `spring.ai.mcp.server.security.allowed-origins`: `spring.ai.mcp.server.security.allowed-origins` is `spring.ai.mcp.server.allowed-origins` (proposed): The MCP server's allowed origins are McpServerProperties' (spring.ai.mcp.server.allowed-origins, with allowed-origin-patterns).

### Auto-configurations (2), compared by their beans and properties

`McpServerSecurityAutoConfiguration`, `ReactiveMcpServerSecurityAutoConfiguration`
