# Release 0.11.1

The family caught up with Spring's November 2026 releases (the owner,
1 December 2026): Spring Framework 7.1.0 and Spring Boot 4.2.0 (19
November), Spring Security 7.2.0 and Spring Data 2026.1 (20 November),
and what Spring 7.0 and Boot 4.0–4.1 had that the port missed. Spring
AI 2.1.0 and MCP 2026-07-28 were current already; the AI providers'
own changes are taken in too. How the gap was found, and how it is kept
closed from now on: [spring_parity.md](spring_parity.md).

Everything below ships in 0.11.1, the breaking changes named
**Breaking** in the CHANGELOGs, with no deprecated aliases (nothing is
deprecated before 1.0).

## Decisions (the owner, 1 December 2026)

- DPoP in the resource server is opt-in, as in Spring Security 7.1+
  (it was on for every `jwt()` chain).
- The OAuth2 client checks an ID token's signature by default, as
  Spring's `OidcIdTokenDecoderFactory` (the decoder that trusted TLS
  goes).
- `spring_boot_starter_web` keeps its name: Boot 4 deprecated
  `spring-boot-starter-web` for `-webmvc`, but pub.dev cannot rename a
  package. The README says so.
- Server-side API versioning, Spring 7's, is in this release, not after
  1.0.
- The MCP items (multi round-trip requests, the modern client's scopes)
  are in this release too.
- The version is 0.11.1, breaking changes included (2 December 2026).
- Without `spring.ai.mcp.server.modern.request-state-secret` the server
  seals with a random key of the process and warns once; the start does
  not stop (2 December 2026). On a cloud platform it warns as it starts
  too, as replicas need the secret (2 December 2026).

## 1. Security

- DPoP opt-in through the resource server's DSL (Spring's
  `oauth2ResourceServer(o -> o.dPoP(...))`; Boot has no property, so
  neither has the port); the Supabase starter no longer turns it on.
- ID tokens verified with the provider's JWK Set by default (the OAuth2
  client and the Flutter security starter).
- `Default*TokenResponseClient` renamed `RestClient*TokenResponseClient`
  (Spring 7.0 removed the old names).
- The factor authorities of Spring 7.0's multi-factor authentication on
  every login: `FACTOR_PASSWORD`, `FACTOR_BEARER`,
  `FACTOR_AUTHORIZATION_CODE`.
- `Authentication.toBuilder()` and `Authentication.Builder` (7.0).
- `spring.security.oauth2.resourceserver.jwt.authorities-claim-expressions`
  (Boot 4.1) in place of the port's own dotted path in
  `authorities-claim-name`; the Supabase starter's default moves to it.
- The request cache skips the browser's background requests (7.2:
  `manifest.json`, `.webmanifest`, `apple-touch-icon*.png`,
  `browserconfig.xml`, the Chrome DevTools probe).

## 2. Core, Boot, web, actuator, logging

- Forwarded headers as Boot 4.2 and Framework 7.1:
  `server.request.header.forwarded.{strategy, naming, use-prefix}`,
  `X-Forwarded-*` by default, the other form never read;
  `trusted-proxies` under the same group.
- `HttpMethod.query` (7.1).
- Media types parsed as strictly as Framework 7.1: a repeated or
  value-less parameter is an error, a bad `Accept` gives 406, a bad
  response `Content-Type` fails.
- `ProblemDetail.instance` no longer filled with the request's path
  (7.1).
- JSON read limits: a nesting depth of 500 by default and
  `spring.json.factory.constraints.*` (Boot 4.1's Jackson constraints).
- `BeanRegistry.containsBean` (7.1).
- `SPRING_APPLICATION_JSON`: `null`, `{}` and `[]` give `""` (4.2);
  `@DefaultValue` resolves `${...}` placeholders (4.2).
- Actuator: `management.endpoint.<id>.enabled` and
  `management.endpoints.enabled-by-default` are gone (Boot 4.0; the
  start stops naming `.access`), the liveness and readiness probes are
  on everywhere (4.0), `management.endpoints.access.max-permitted`.
- Logging: the keys Boot 4.1 removed stop the start, as every renamed
  key does.

## 2a. Data: ids, callbacks, migrations

- Ids as Spring Data JDBC gives them, on every store the capabilities
  allow: `@Sequence`, a `String`/UUID id the database makes
  (`DEFAULT gen_random_uuid()`), a non-nullable `int` id of 0 as no id
  yet, `Persistable`, `JdbcAggregateTemplate` (`insert`, `update` for an
  id that arrives set); the core's `IdGenerator`, `RandomIdGenerator`
  and `SimpleIdGenerator` (Spring Framework's, `JdkIdGenerator` named
  after what it does).
- The six entity callbacks and six events of Spring Data JDBC, in its
  order, matched by the aggregate's class; the build reads the type
  argument of callback classes (`EntityCallbackTypes`).
- The migrations' checksum is Flyway's (the old one still accepted).
- Tested by an independent adversarial pass on the memory store, SQLite
  and PostgreSQL; its twelve findings fixed (class callbacks matched the
  wrong way, `@Query` pages and slices and `@Procedure` results without
  AfterConvert, a stream's error wrapped, an auditor's error translated,
  an `int` id of 0 under `schema=create` on PostgreSQL, the key holder's
  `RETURNING` after a `;` or a comment, among them).

## 3. Server-side API versioning (Spring Framework 7.0, Boot 4.0)

`version` on the request mappings (`1.2`, and the baseline `1.2+` for
that version and every later one), the version read from a header, a
query parameter, a path segment or a media type parameter, semantic
versions parsed, the supported versions (declared and detected from the
mappings), a default version, a required version, `400` for an invalid
or missing one, the `Deprecation` and `Sunset` headers of RFC 9745
through a deprecation handler, `spring.mvc.apiversion.*`; the generator
routes by version. The client side (`ApiVersionInserter`) exists.

## 4. AI

- Anthropic's web search tool `web_search_20260318` with an
  `allowed-callers` option (`web_search_20260209` without it is refused
  by models without programmatic tool calling and by some hosts).
- The Anthropic beta headers no longer needed (Skills, Files, code
  execution) are not sent.
- OpenAI: the docs say that the tools of GPT-6 Astra and GPT-6.1 Sol need
  `spring.ai.openai.chat.api: responses`.
- The examples name current models (no `gpt-4o-transcribe`,
  `gemini-2.5-flash-image`, `-tts`).
- Checked: what session compaction does to Anthropic's thinking blocks
  (a replayed block after a changed prefix is refused), and whether a
  browser's preflight lets Gemini's `api-revision` header through.
- The `OpenAiConnectionDetails` bean (Spring AI 2.1).
- MCP with a pool of server isolates: without a secret the request
  states are sealed with one key for the process (each isolate had its
  own, so a retry reaching another isolate was refused); the pool's
  warning names the transport's sessions and listen streams. How a pool
  should route a session to its isolate is left for the design of the
  isolate mode.
- **Breaking:** the document id generators are `DocumentIdGenerator`,
  `RandomDocumentIdGenerator` and `Sha256DocumentIdGenerator`: the core
  now has Spring Framework's `IdGenerator`, a separate concept.
- MCP: the multi round-trip requests of 2026-07-28 (`InputRequired`),
  on the client and the server; the modern client's scopes
  (`per-request` by default, `shared`, `custom`) and tools resolved per
  request, as Spring AI 2.1.
- The MCP server behind Spring Security, tested end to end (the security
  starter's `test/mcp_security_test.dart`, over a real socket too):
  method security on `@McpTool`, `@McpResource` and `@McpPrompt` methods
  meets the user of each request in every protocol; a Streamable HTTP
  session belongs to the user who opened it (`404` for anyone else, the
  MCP specification's advice; before, any holder of the id could use it).

## 5. Verification

- The inventory of Spring against the port (`tool/spring_inventory`,
  [roadmap/parity/](parity/README.md)): every artifact of the Spring
  versions followed, decided in its `scope.yaml`; the public types,
  members and configuration properties of those that are in, compared
  with the port's. Every type and property is triaged (found, a gap, or
  left out with its kind and reason); the left-out ones are proposals
  waiting for the owner.
- The reference application of the differential tests
  (`tool/security_reference`) on Spring Boot 4.2.0, Framework 7.1.0 and
  Security 7.2.0 (it was on Boot 4.1.2); the security, static resources
  and actuator differential tests pass against it.

## 6. Documentation

- `docs/security-spring-comparison.md` and the READMEs brought to
  Framework 7.1, Boot 4.2, Security 7.2 and Data 2026.1 (rows that were
  wrong: `EndpointRequest`, the proxy settings, the `jwt.*` keys).
- The data starter's schema text (Spring Data JDBC 4.2 creates foreign
  keys), the MCP features the protocol deprecated (Roots, Sampling,
  Logging) next to their annotations.
- The site's pages (English and Japanese) for every change, pushed with
  the release.
