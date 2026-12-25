## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Added:** the `urlFetcher` bean (`RestClientUrlFetcher`): the application context reads its addresses (a location of the configuration, `@Value`, `spring.config.import` after the start) with the client of the HTTP service group whose `base-url` the address starts with (its `default-header`, timeouts, redirects, the `RestClientHttpServiceGroupConfigurer` interceptors), else with a client of the `RestClientBuilder` setup. The host of an address written in the configuration is allowed by itself; private networks and loopback stay denied unless `spring.http.clients.allowed-addresses` opens them. With `spring.remote.allow-insecure`, an `https://` address with a certificate that is not valid is read by a transport that accepts it, under the same allow list. The exchanger's API and properties do not change.
- **Added:** the `urlFetcher` bean stops a body at the request's limit (`spring.remote.max-size`, or a feature's own) as soon as its `Content-Length` or the bytes read show it (`HttpRequest.maxResponseBytes`). It is an ordinary call of the client: its interceptors see the body, its read timeout covers it, and it is logged. Every status is still the answer; the body of an error status is read up to the limit and dropped.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: "An API that wraps its answers": `@JsonRootName` on the class and a group whose `RestClientHttpServiceGroupConfigurer` gives its builder a mapper with `unwrapRootValue`, so the HTTP service's calls return the object itself; the same with a `RestClient` of your own.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- The README says that a `@RestController` implementing an HTTP service interface serves its calls (the web starter), so a client and a server share one interface.

## 0.11.0

- **Security:** `spring.http.clients.allowed-addresses` and `AllowedAddressesContributor` entries may name a port (`localhost:11434`, `*.neon.books:8443`, `203.0.113.7:8080`, `[2001:db8::7]:9000`), allowed on that port only (spring_web_dart's `AllowedAddresses`); an entry without a port is allowed on every port, as before.
- **Breaking:** the base URL of a `spring.http.serviceclient.<group>` is on the allow list as its host on its port (`http://127.0.0.1:8080` opens `127.0.0.1:8080`, `https://catalog.neon.books` opens `catalog.neon.books:443`), where it opened every port of its host; so is a URL a contributor gives. A scheme-relative base URL (`//catalog.neon.books/v1`) is its host on the port it writes, or on every port without one, instead of failing the start with an `ArgumentError`.
- The documentation of `spring.http.clients.allowed-addresses` and the README say that a browser checks the host and the port of a URL, not the host only.
- A base URL of a group on port 0, with a scheme or without (`http://localhost:${server.port}/supplier` with `server.port=0`, as in tests; `//stock.neon.books:0/v1`), adds nothing to the allow list: no call reaches port 0.

## 0.10.1

- The README describes the HTTP service clients as built (no longer "in a later release") and the build error for an interface that another starter implements too (`@InterfaceProxy`).
- First release: Spring Boot's `spring-boot-starter-restclient` for the family. The `RestClientBuilder` bean (a new one for each injection, prototype as in Spring Boot), set up by the `restClientBuilderConfigurer` bean from the `httpTransport` bean, the application's `ObjectMapper`, `spring.http.clients.*` (`connect-timeout`, `read-timeout`, `redirects`) and the `RestClientCustomizer` beans in their order.
- HTTP service groups: `spring.http.serviceclient.<group>.*` (`base-url`, `default-header`, `connect-timeout`, `read-timeout`, `redirects`), the `HttpServiceGroup` beans (which the generator declares for `@ImportHttpServices`), the `RestClientHttpServiceGroupConfigurer` beans, and the `httpServiceGroups` bean with `restClient(group)`; an unknown group is an error naming the property to set.
- **Security:** the `httpTransport` bean calls only the addresses allowed by hand: `spring.http.clients.allowed-addresses` and the hosts of the groups' base URLs (`httpClientAllowedAddresses`, an `AllowedAddresses` bean an application may replace, narrowed by an `InetAddressFilter` bean). Private networks, loopback and cloud metadata are denied unless listed; on `dart:io` the resolved address is the one checked and connected to, on each redirect too. There is no property to switch it off; `*` allows any host with a public address.
- `AllowedAddressesContributor` beans add to the allow list what another starter was given by hand (the OAuth2 client's provider endpoints).
- With `spring.resilience.enabled: true`, the `eventStreamRetryAdapter` bean (`springBootStarterRestclientResilienceAutoConfiguration`): a `@Retryable` method that returns an `EventStream` stays an `EventStream` when retried. Without the switch the build has none of it.
- HTTP service clients: the generator implements each interface an `@ImportHttpServices` imports with the `RestClient` calls of its exchange annotations written out, a bean on the client of its group (`HttpServiceGroups.restClient`), with an `HttpServiceGroup` bean per group; see the README's "HTTP service clients".
- **API versions** per HTTP service group, Spring Boot 4's properties: `spring.http.serviceclient.<group>.apiversion.default` and `apiversion.insert.header`, `.query-parameter`, `.path-segment`, `.media-type-parameter` (`ApiversionProperties`, `ApiversionInsertProperties`). The calls of the group send the method's `version:`, else the interface's, else the default. With no `insert.*` a group keeps its builder's inserter (a `RestClientCustomizer`'s), where Spring Boot sets one that inserts nothing; a group with a default version and no inserter fails the start, naming the properties. As in Spring Boot 4 there is no `spring.http.clients.apiversion`.
- HTTP service interfaces take the parameters Spring's do: `Map<String, T>` and `Map<String, List<T>>` (Spring's `Map` and `MultiValueMap`) with `@RequestParam`, `@RequestHeader`, `@CookieValue` and `@PathVariable`, a `@RequestHeader() HttpHeaders`, `@RequestAttribute` and a `UriBuilderFactory`; and `@ImportHttpServices(basePackages:, basePackageClasses:)` imports the interfaces the build finds below them. The README's "HTTP service clients" has them, the API versions and the new build errors.
- The README describes uploads: a `MultipartFile` part of an HTTP service method read through `openRead()` while it is sent, the same with `MultipartBodyPart.multipartFile` and `fromPath` on a `RestClient`, and which interceptors let a streamed body through.
