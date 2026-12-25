## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Fixed:** `HandlerMethod.resolveBean()` does not go past the advice of a controller's proxy. A controller whose class a proxy cannot implement (`final` or `sealed`, or a build with `aop_proxies: interfaces`) is proxied through its interfaces only, and a handler method an interface declares was called on the controller itself: its `@PreAuthorize`, `@Transactional` or `@Cacheable` was skipped. The controller itself is called only when the proxy advises nothing of the method; when it does, the request fails with an `AopConfigException` that says what to change (`IntrospectedMethod.receiverOf` of `spring_core_dart`). Advice that matches a handler method none of the interfaces declares, which such a proxy has no member for, fails the build, or the start when the build cannot read it. **Breaking** for an application that ran such a handler without its advice.
- **Added:** `HttpRequest.maxResponseBytes`, the most bytes of a response `HttpTransport.send` reads into memory: a larger 2xx response fails with a `DataBufferLimitException` as soon as its `Content-Length` or the bytes read show it, the body of any other status is cut there, and the connection is closed. It is a request attribute (`HttpRequest.maxResponseBytesAttribute`), so a `RestClient` call sets it with `attribute(...)`, to an `int` or a `DataSize`. `IoHttpTransport`, `FetchHttpTransport`, `MockHttpTransport` and `StreamedHttpResponse.read` keep to it; without it, or with a negative one, there is no limit.
- **Added:** `ResponseSpec.toEntityStream()`, the status and headers of an answer with its body as it arrives (`ResponseEntity<Stream<List<int>>>`): a large download that needs an `ETag` or a `304`. An error status fails it as `toEntity` does; a status an `onStatus` handler lets through is the entity's. Spring (Java): `WebClient`'s `retrieve().toEntityFlux(DataBuffer.class)`.
- **Fixed:** a streamed call (`bodyStream`, `eventStream`) whose interceptor sent the request again after a success failed with a `LateInitializationError`, and an answer an interceptor refused or replaced kept its connection open. The caller gets the answer the interceptors return, and every other one is closed, also the slower of two requests sent at once.
- **Fixed:** the body of an error status of a streamed call is read within the request's `readTimeout` (`StreamedHttpResponse.read`); a server that stalled in the middle of it held the call for ever.
- **Fixed:** the logger `web.client.RestClient` writes the streamed calls too, as every other call, and at debug no longer fails a call whose query is not UTF-8 (`?name=%E9`).
- **Fixed:** `IoHttpTransport` waited for the body of a redirect it follows, whatever the `readTimeout`: a server that stalled in it held the call. It reads a short one, so that the connection serves the next call, for a second at most.
- **Fixed:** `FetchHttpTransport` sends the user and password of an address (`https://user:password@host/`) as Basic authentication, as the Dart VM does; `fetch` refused such an address.
- **Added:** `HttpSecrets.maskedUrl`, an address, whole or relative, as messages and log lines show it: its password and the credential parameters of its query masked.
- **Changed:** no message shows a secret of the address: `HttpRequest.toString()` and the lines of the `web.client.RestClient` log mask its password and secret query parameters, the signature of a signed address among them (`sig`, `X-Amz-Signature`), as does `WebSocketException.toString()`, and an `HttpTransportException` no longer repeats the URL the platform puts into its own error.
- **Fixed:** `IoHttpTransport` sends nothing for a request its caller has been told has failed: one whose `timeout` ran out while its connection was being opened was sent when it opened, and its streamed answer kept the connection. A connection that opens after the `connectTimeout` is closed.
- **Fixed:** a header value HTTP does not carry (`José`, a non-breaking space after a token) fails the call with an `HttpTransportException` that names the header; it was a `FormatException` that showed the value, and the connection stayed open.
- **Fixed:** a timeout of the source of a streamed upload (`stream.timeout(...)`) on a request without a `timeout` is that failure; it was a `Null check operator used on a null value`.
- **Fixed:** a redirect to an absolute address of the same origin keeps the user and password of the first one, as one to a path does.
- **Fixed:** a `RequestDeadline` that passes while an interceptor works (a token is fetched, an attempt repeated) sends nothing any more: it is checked before every attempt, not only before the call.
- **Fixed:** `FetchHttpTransport.stream` waits for its reader: a body passed on to something slower was read into memory at the network's speed.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Fix: the messages of the `RestClient` and of `connectServerSentEvents` (an `UnknownContentTypeException`, a status error, a failed body, a deadline) name the URL without its user-info, as they did without its query: `https://ada:s3cret@api.example.com/events` was shown with the password.
- **Breaking:** `retrieve().eventStream()` and `connectServerSentEvents` answered with a success whose `Content-Type` is not `text/event-stream` fail with an `UnknownContentTypeException` that no `retryIf` sees, so the stream is never opened again, as `EventSource` fails the connection; they read the body (a page that answered in the server's place, a proxy's or a captive portal's, or JSON from a server that ignored the request for a stream) as an event stream: no events, then a reconnect for a `GET`, or an empty stream that completed for a `POST`, a model's answer that never came read as an empty answer. `connectServerSentEvents(ifNotEventStream:)` makes another error in its place (the Feign starter's `DecodeException`).
- `UnknownContentTypeException`, a `RestClientException` (Spring's name): the status, the headers, the `Content-Type`, the type asked for, the request and the body bytes, which its message and `toString` never show, only the status, the type and the size. `body<T>()` throws it too when no converter reads the body into `T` (an HTML page for a `Map`), where it threw a plain `RestClientException`.
- **Breaking:** a body read as data is decoded strictly in the `charset` of its `Content-Type` (UTF-8 unless it says ISO-8859-1 or US-ASCII), as Jackson reads JSON: `HttpResponse.decodeBody` throws a `FormatException` naming the charset, the size and the place, never the text, for bytes that are not valid in it (a body in Windows-1252 sent without a charset, one cut in the middle of a character), where it replaced them; `allowMalformed: true` keeps the replacement for text shown to people, as `HttpResponse.bodyText`, `ConvertibleClientHttpResponse.bodyText` and `RestClientResponseException.bodyText` still do. The `String` and JSON converters read through it, so `body<String>()`, `body<Map>()` and a JSON type throw a `RestClientException` for such a body, where `{"name":"café"}` sent in ISO-8859-1 read as `caf�` without a word; `ServerHttpRequest.readBodyText` throws the `FormatException` as well (the AI starter's MCP server answers it as a parse error, the Telegram starter's webhook with a 400). `benchmark/body_decode_benchmark.dart` measures the decoding: it costs the same on valid bodies.

- `ResponseCookieBuilder` builds a `ResponseCookie` one attribute at a time and `ResponseCookie.mutate()` gives one that starts from a cookie, as Spring's `ResponseCookie.ResponseCookieBuilder` and `mutate()`; `build()` checks the attributes as the constructor does. It is what a customizer of a cookie written by another part gets (the security starter's `CookieCsrfTokenRepository.cookieCustomizer`).
- `JsonHttpMessageConverter` writes a body with a declared type through `ObjectMapper.writeValueAsString`, as it writes one without: the mapper's `wrapRootValue` (`@JsonRootName`) and `indentOutput` apply to it too, where it encoded `valueToTree` itself.
- **Breaking:** `AllowedOrigins.checkOrigin(origin, allowCredentials: true)` throws a `StateError` when a pattern takes any site, its hosts not being those of one domain: `*`, `https://*`, `*.*`, `https://*.*.*`; a host that ends in `*` (`*localhost*` takes `https://localhost.evil.com`, `https://shop.example*` takes `https://shop.example.evil.com`); a `*` followed by no dot (`https://*shop.com` takes `https://evilshop.com`) or by a domain anyone may register a name under (`https://*.com`, `https://*.co.uk`, `https://*.github.io`, `https://*.pages.dev`: the top-level domains and a list of the common others, not the whole Public Suffix List). It would echo the origin of sites anyone may set up, so they could read the answers with the user's cookies (Spring allows it). New `AllowedOrigins.allowsAnyOriginByPattern` tells such patterns; patterns of one domain's hosts (`https://*.shop.example`, `https://*-eu.shop.example`, `https://*.localhost`, `http://localhost:[*]`) keep working with credentials.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- `WebFilter`, `WebFilterChain`, `OncePerRequestFilter`, `HandlerMethod`, `MethodParameter` and `HandlerMethodArgumentResolver` are here (they were the web starter's, which re-exports them): a library that does not depend on the web starter (the Telegram starter's Mini App) declares a filter or an argument resolver for the server. Regenerate.
- `StaticResourceLocations`: a bean of it adds directories to the server's default static resources, after `spring.web.resources.static-locations` (a library's built front).

- `HttpExchange` and its shortcuts (`GetExchange`, `PostExchange`, `PutExchange`, `PatchExchange`, `DeleteExchange`) are marked `@BeanMethodAnnotation()`, so a controller implementing an HTTP service interface has its calls among its bean's methods: the web starter serves them.
- `HttpMethod.query` (RFC 10008, Spring Framework 7.1's `HttpMethod.QUERY`) and `HttpHeaders.acceptQueryHeader`. As in Spring there is no `@QueryMapping` and no `RestClient.query()`: `@RequestMapping.of(method: HttpMethod.query)`, `RestClient.method(HttpMethod.query)`, `@HttpExchange.of(method: HttpMethod.query)`. A `QUERY` answered with server-sent events reconnects by itself, as the other safe methods. `HttpMethod.parse` stays case-sensitive (Spring 7.1's `valueOf` no longer is).
- **Breaking:** media types are parsed as strictly as Spring Framework 7.1 (#36729): a parameter given twice (in any case) or without a value (`text/plain;foo`, `foo=`), and a value without a name, are an `InvalidMediaTypeException` (a parameter without `=` was skipped, a repeated name kept the last value). Parameter values compare without their quotes (`charset="utf-8"` is `charset=utf-8`), and `getParameter` reads a quoted pair (`\"`) as the character after the backslash. `MediaType.parse` keeps the 64 types read last (not `multipart/*`), as Spring's `MimeTypeUtils`.
- **Breaking:** a `RestClient` reading a response whose `Content-Type` is invalid throws `InvalidMediaTypeException` before any converter reads it, as Spring 7.1 does (an empty `Content-Type` is none).
- The server side of API versions (Spring Framework 7's `org.springframework.web.accept`): `ApiVersionResolver` (`HeaderApiVersionResolver`, `QueryApiVersionResolver`, `PathApiVersionResolver`, `MediaTypeParamApiVersionResolver`, `ApiVersionResolver.of`), `ApiVersionParser` with `SemanticApiVersionParser` and `SemanticApiVersion`, `ApiVersionStrategy` and `DefaultApiVersionStrategy`, `InvalidApiVersionException`, `MissingApiVersionException`, `NotAcceptableApiVersionException` (400 problems), `ApiVersionDeprecationHandler` and `StandardApiVersionDeprecationHandler` (`Deprecation`, `Sunset` and `Link` headers, RFC 9745 and 8594) with `DeprecatedApiVersionSpec`. The mapping annotations take `version:` (`'1.2'`, or `'1.2+'` for that version and above), and `Mapping.version` reads it; the web starter routes by it.
- The documentation of `ProblemDetail.instance` says that the server no longer fills it with the request path, as Spring Framework 7.1.

## 0.11.0

- **Security:** an entry of `AllowedAddresses` may name a port: `host:port`, `*.domain:port`, `203.0.113.7:8080`, `[2001:db8::7]:9000` (and `[2001:db8::7]` without one). It is then allowed on that port only; an entry without a port keeps its meaning (every port). `checkUrl` checks the URL's port (the scheme's when it writes none), `allowedAddressesOf(host, addresses, port:)` the port of the connection (`IoHttpTransport` passes it), `allowsHostName(host, port:)` a port or, without one, any; a denied call says when the host or the address is listed on another port, a loopback or private address too (it was refused as "denied unless the address ... is on the allow list"). A CIDR block and `*` take no port.
- **Breaking:** a URL entry of `AllowedAddresses` is its host on its port, the scheme's when it writes none (`https://api.neon.books` is `api.neon.books:443`, `http://localhost:11434` is `localhost:11434`; `ws` and `wss` on 80 and 443), where it allowed every port of its host: a starter that hands over the URL it was given as it is (the AI starter's providers and MCP connections, the security starter's `jwk-set-uri` or `issuer-uri`) no longer opens the other ports of that host. A starter that hands over a bare host still opens every port of it; the OAuth2 client, Supabase and Flutter security starters, which did, hand over the host on its port from this release (see their changelogs). An entry, a URL entry included, with a port that is no number from 1 to 65535 is refused with an `ArgumentError` (`https://api.neon.books:99999`).
- **Security:** `checkUrl` checks a `ws` or `wss` URL without a port on 80 or 443, as `http` and `https`: such a URL was denied as "not on port null" by every entry with a port.
- **Breaking:** a `RestClient` built without a transport (`RestClient.create(baseUrl)`, `RestClient.builder()...build()`) calls the host of its base URL on its port only, as the base URL of a `spring.http.serviceclient` group: it called every port of that host.
- `AllowedAddresses.allowHostName(host, port:)` allows a host name learned at run time on one port only; without `port`, on every port, as before.
- **Breaking:** `RestClient`'s `eventStream<T>()` (and an HTTP service method that returns an `EventStream`) reconnects by itself only for a safe method (`GET`, `HEAD`, `OPTIONS`, `TRACE`). A `POST` answered with server-sent events (a model's streamed answer, an MCP request) was sent again when its connection ended, doing its work again; without `reconnect:` it now ends with its first connection (`SseReconnect.never`), as Spring's `bodyToFlux` does. `reconnect:` still sets any rules. A class that implements `ResponseSpec` changes its `eventStream` parameter to `SseReconnect? reconnect` (no default), and code that relied on a `POST` event stream reconnecting passes `reconnect: const SseReconnect()`.
- **Security:** `IoHttpTransport.send` stops reading a body and closes its connection when the request's timeout runs out or its caller aborts it while the body still comes: the body was read on in the background, keeping the connection open as long as the server wrote.
- A URL entry of `AllowedAddresses` on port 0 (`http://localhost:0/supplier`) allows nothing: no call reaches port 0, and a base URL that names the application's own `server.port=0` (a port chosen when the server starts, as in tests) is such a URL. A `host:0` entry is refused.

## 0.10.1

- The documentation names HTTP service interfaces and `RestClient` as the clients of the annotations and transports: the request mapping annotations (`@GetMapping`, ...) are a server's, a client's calls are the exchange annotations' (`@GetExchange`, ...), and the parameter annotations serve both. The example declares an `@HttpExchange` interface.
- `RestClient`, Spring's fluent HTTP client, on the `HttpTransport`: `RestClient.create`, `RestClient.builder()` and `RestClientBuilder` (base URL, default headers, cookies and URI variables, `defaultRequest`, `defaultStatusHandler`, interceptors, message converters, the `ObjectMapper`, the transport, read and connect timeouts, redirects, sensitive headers, `apply`, `clone`, `build`), `mutate()`; `get`/`head`/`post`/`put`/`patch`/`delete`/`options`/`method`; `uri` with a template and its variables as a list, a map or one value, a `Uri`, or a `UriBuilder` function (`path`, `pathSegment`, `queryParam`, `queryParamIfPresent`, `replaceQueryParam`, `fragment`, `build`); `header`, `headers`, `accept`, `cookie`, `contentType`, `body`; `retrieve()` with `onStatus`, `body<T>`, `toEntity<T>`, `toBodilessEntity`, `eventStream<T>` (server-sent events) and `bodyStream`; `exchange`. URI templates are compiled once per client and encoded as Spring's `TEMPLATE_AND_VALUES`; a missing or extra value and a path variable `.` or `..` are errors. A call honours the `RequestDeadline` of the code that makes it (its timeouts are cut to the time left; a shorter timeout of the request's own is kept), and its log (`web.client.RestClient`) masks credential headers and query parameters.
- The exceptions of `RestClient`: `RestClientException`, `RestClientResponseException` (status, headers, body bytes and text, `bodyAs<T>()`), `HttpStatusCodeException`, `HttpClientErrorException`, `HttpServerErrorException`, `UnknownHttpStatusCodeException`, `ResourceAccessException`.
- `ClientHttpRequestInterceptor` and `ClientHttpRequestExecution`; `HttpMessageConverter` with `ByteArrayHttpMessageConverter`, `StringHttpMessageConverter`, `MultipartHttpMessageConverter`, `FormHttpMessageConverter` and `JsonHttpMessageConverter`.
- The annotations of HTTP service interfaces, in the main library: `@HttpExchange`, `@GetExchange`, `@PostExchange`, `@PutExchange`, `@PatchExchange`, `@DeleteExchange`, `@ImportHttpServices(group:, types:)`, and `HttpRequestAttribute`, the base of an annotation that sets a request attribute on the generated calls (the OAuth2 client's `@ClientRegistrationId`).
- Request attributes: `attribute(name, value)` and `attributes(configure)` on a `RestClient` request (in `defaultRequest` for every call), handed to the interceptors as `HttpRequest.attributes` and never sent, as Spring's `HttpRequest.getAttributes()`.
- **Security:** outgoing addresses can be limited: `AllowedAddresses` (host names, `*.` subdomains, address literals, CIDR blocks, `*`) on `IoHttpTransport`, `FetchHttpTransport` and `platformHttpTransport(allowedAddresses:)`. Loopback, private networks, link-local and cloud metadata are denied unless an entry within their own block opens them. On `dart:io` the transport resolves the name, checks each address and connects to the addresses it checked, in order until one answers (`localhost` is `::1`, then `127.0.0.1`; against DNS rebinding), and checks each redirect; with `fetch` only the URL's host is checked (and each redirect in a server runtime). A denied call fails with a `FilteredHostException`. `AllowedAddresses.allowHostName` adds a host name learned at run time from a trusted source (never an address, a block, a wildcard or `localhost`), as the OAuth2 client does with the endpoints a provider's discovery names. `InetAddressFilter` (Spring Boot 4.1's), `IpAddress` and `IpAddressRange` describe addresses on every platform.
- **Security:** `RestClient.create(baseUrl)` and a `RestClient.builder()` built without a transport call only the host of the base URL (a host name that resolves to loopback or a private network included, unless it is `localhost` or the base URL gives the address); every other address, and every address without a base URL, fails with a `FilteredHostException` that says how to allow it: a transport with `AllowedAddresses`, or the RestClient starter's `spring.http.clients.allowed-addresses`. Spring's `RestClient.create()` calls any address.
- `EventStreamRetryAdapter`, a `RetryStreamAdapter` that keeps the `EventStream` of a retried `@Retryable` method an `EventStream` with its whole events (the web and RestClient starters declare it with `spring.resilience.enabled: true`).
- `RequestDeadline` and `RequestDeadlineExceededException` moved to `spring_core_dart` (`core.dart`), so the retries read the same deadline; this package re-exports them, and nothing changes for code that imports them from here.
- `HttpRequest.connectTimeout`: the longest wait for this request's connection (on `dart:io` within the transport's own). `IoHttpTransport` takes `allowBadCertificates`, `securityContext` and `lookup` (a resolver of its own).

- **API versions**, as Spring Framework 7's `RestClient`: `ApiVersionInserter` (`useHeader`, `useQueryParam`, `usePathSegment`, `useMediaTypeParam`, and `ApiVersionInserter.builder()` for several places and a `withVersionFormatter(ApiVersionFormatter)`; a class of its own extends it and overrides `insertVersionIntoUri` or `insertVersionIntoHeaders`), `RestClientBuilder.apiVersionInserter(...)` and `defaultApiVersion(...)` (and their `configured...` getters), and `apiVersion(...)` on a request (`null`: none). A call with a version on a client without an inserter fails with a `StateError` (`No ApiVersionInserter configured`), as Spring's `IllegalStateException`. The media type parameter goes on the `Content-Type` the request ends up with, the body converter's too; the query parameter and path segment are encoded for their place; a path segment index past the end is a `StateError`, as Spring's.
- **Security:** a `RestClient` request refuses, with an `ArgumentError` before anything is sent and whatever the transport, a header value with CR, LF or NUL, a cookie value with a control character or `;`, and a header or cookie name that is no token: in `header`, `headers` (checked after its function), `cookie`, the builder's default headers and cookies (checked by `build`) and the API version header. A value from outside (a `Map` parameter of an HTTP service) cannot add a header or a cookie of its own.
- `UriBuilder.queryParams(Map<String, Object?>)`: one query parameter per entry, one per item of an `Iterable` value, `null` values and items left out (Spring's `queryParams(MultiValueMap)`).
- `UriBuilderFactory`: a base URL and default URI variables, `builder()`, `uriString(template)` and `expand(template, [variables])`, a whole URL left as it is (Spring's `UriBuilderFactory` with `DefaultUriBuilderFactory`); the parameter of an HTTP service method that gives its call another base.
- `@RequestAttribute`: a parameter of an HTTP service method that is a request attribute of the call (a `Map<String, T>`: one per entry), as Spring's `RequestAttributeArgumentResolver`.
- `@ImportHttpServices(basePackages:, basePackageClasses:)`: library URI prefixes of the package being built, and types whose library's directory is searched, read by the generator; with `types:` in one annotation.
- **Streamed request bodies.** `StreamingBody` (Spring's `StreamingHttpOutputMessage.Body`): a body read while it is sent, made from a stream (sent once) or with `StreamingBody.repeatable(open)` (opened again for each attempt), with an optional exact `length`; `HttpRequest.streamingBody`, `HttpRequest.hasBody` and `HttpRequest.withBody`. `IoHttpTransport` writes it at the pace of the connection, with `Content-Length` when the length is known, else chunked, and opens it only once the address is allowed. `FetchHttpTransport` gives `fetch` a `ReadableStream` with `duplex: 'half'` where the platform takes one (found out by trying the feature once: Chromium over HTTP/2 and HTTP/3, Node, Deno), reads the body whole first elsewhere (Firefox and Safari for now), and when Chromium refuses a stream over HTTP/1.1 before reading any of it, sends it read whole and does so for that origin from then on. `MockHttpTransport` passes it on unread to a `respondWith` handler and reads it to its end before the other prepared answers, keeping the bytes read as the recorded request's `body` (as Spring's `MockClientHttpRequest`), so a test checks a streamed upload as any other. On the benchmark of a 100 MB upload through a `RestClient` to a local server (`benchmark/upload_benchmark.dart`, AOT), the peak RSS of the process is 28-34 MB instead of 354-365 MB, the upload 54-61 ms instead of 43-48 ms.
- `NonRepeatableBodyException` (a `NonRetryableException`): a body read from a stream that is to be sent a second time (a retry, a redirect that sends the body again, an interceptor that calls `execute` twice) fails with it instead of sending what is left of the stream; `@Retryable` and `RetryTemplate` stop at it. A redirect that keeps the method follows only with a body that opens again, else the `3xx` is the answer (Apache HttpClient's rule for a body that is not repeatable); a `POST` answered with `307` or `308` is still not followed.
- **Streamed multipart bodies.** `MultipartBodyPart.stream(name, stream, length:, filename:, contentType:)`, `MultipartBodyPart.streaming(name, StreamingBody)`, `MultipartBodyPart.fromPath(name, path)` (a file on disk read while it is sent and opened again for a retry, Spring's `FileSystemResource`; `dart:io` only, an `UnsupportedError` in a browser) and `MultipartBodyPart.multipartFile(name, file)` (an uploaded `MultipartFile` passed on through `openRead()` and `size` instead of `await file.bytes`). `MultipartBody.isStreamed`, `contentLength` (exact when every length is known) and `toStreamingBody()`; `encode()` throws a `StateError` for a body with a streamed part, and a streamed part's `body` throws one too (`MultipartBodyPart.open`, `length`, `isStreamed`, `isRepeatable`).
- `RestClient` sends a `Stream<List<int>>` or a `StreamingBody` given to `body(...)` as it is read (`StreamingBodyHttpMessageConverter`, a default converter), and a `MultipartBody` with a streamed part as a stream (`MultipartHttpMessageConverter` is a `StreamingHttpMessageConverter`, the interface of a converter that writes a `StreamingBody`). Its interceptors get the body as bytes, as Spring's (`InterceptingClientHttpRequest` buffers it): a streamed body is read whole first unless every interceptor of the client is a `StreamingClientHttpRequestInterceptor` (new, with `StreamingClientHttpRequestInterceptor.of`), which never reads the body and gets it as `request.streamingBody`.

## 0.10.0

- `HttpSecrets`: the one rule for the headers and parameters a log never shows (credentials, cookies, the DPoP proof, OAuth's `code`, `state`, `code_verifier`, `client_assertion`, signed-URL signatures, and names `SecretNames` calls secret), shared by the web starter's request logs and the Feign client's.
- `IoHttpTransport` follows redirects itself: a redirect to another origin drops the headers that carry a credential (`HttpSecrets` and the new `HttpRequest.sensitiveHeaders`), and one from `https` to `http` is not followed (the `3xx` is returned).
- **Security:** `FetchHttpTransport` no longer leaves a request with a credential header to `fetch`'s redirect rules, which kept `X-Api-Key` and other custom headers on another origin (seen in Chromium, WebKit, Deno, workerd and Supabase's Edge Runtime; workerd kept `Cookie` too) and followed `https` to `http`. In an edge runtime it follows such a redirect itself, by the rules of `IoHttpTransport`. A browser hides a redirect's target, so there a request with a custom credential header fails with an `HttpTransportException` on a redirect, also to the same origin, and the target gets nothing; a request whose only credentials are `Authorization` or `Cookie` is still followed, as the browser removes them itself. Differs from Spring and OpenFeign, whose clients keep custom headers on another origin.
- `HttpTransportException.isRetryable`: `false` for a redirect the browser's transport refuses, which the server has already handled, so an event stream does not reconnect to it. `HttpRequest.withHeaders` copies a request with other headers and keeps its `sensitiveHeaders`.

## 0.9.0

- No changes of its own; released with the family version 0.9.0.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- **Fixed (Dart 3.14):** a WebSocket connection whose socket the other side reset before the session was made no longer fails the upgrade. Dart 3.14 reads the socket's remote address and port when it makes the `WebSocket` (for the profiler of its tools), and a socket closed by then throws for them; the session is made without them, and the reset shows where it is handled, as a close with 1006 and the error as the reason.
- `HttpRequest(abort:)`: a future that completes when the caller no longer wants the response. `IoHttpTransport` and `FetchHttpTransport` then give up a request that still waits for the status and headers (the connection closes, the call fails with an `HttpTransportException`, `request aborted`); once the headers arrived it has no effect, the body's subscription is cancelled instead. A transport of your own that wraps another one copies it to the request it passes on; one that ignores it keeps working, the request then runs until the server answers.
- `WebSocketTransport.connect(url, maxTextMessageSize:, maxBinaryMessageSize:)`: the largest messages this one connection receives, in bytes (`-1`: no limit); `null`, the default, keeps the transport's own limits. `IoWebSocketTransport` uses them for the session it opens, the browser (which has no limit) ignores them, and a `MockWebSocket` keeps them (`maxTextMessageSize`, `maxBinaryMessageSize`) and closes with 1009 when the test pushes a larger message. A class that implements `WebSocketTransport` adds the two parameters to its `connect`.

## 0.7.4

- No changes of its own; released with the family version 0.7.4.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- `platformHttpTransport(allowBadCertificates:)` accepts a certificate that is expired, self-signed or for another host (`dart:io` only), for the configuration's downloads with `spring.remote.allow-insecure`.

## 0.7.1

- `MappingDescriptions`: a bean that describes the addresses a part of the application answers (the web server's handlers, an app's screens), for the actuator's `mappings` endpoint and the editor.
- `CacheControl`, Spring's builder of `Cache-Control` values (`maxAge`, `noCache`, `noStore`, `mustRevalidate`, `noTransform`, `cachePublic`, `cachePrivate`, `proxyRevalidate`, `sMaxAge`, `staleIfError`, `staleWhileRevalidate`, `immutable`, `headerValue`).
- `PathPattern.extractPathWithinPattern`: the part of a path a pattern does not fix (`css/app.css` of `/assets/css/app.css` under `/assets/**`).
- `MediaTypeFactory` knows `.webmanifest` (`application/manifest+json`).

## 0.7.0

- No changes of its own; released with the family version 0.7.0.

## 0.6.3

- Ships `lib/spring_gen/spring_metadata.json`, written by hand and empty (the library reads no properties and declares no beans), so editors know the package is complete.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

### Changes

- The doc comments name the renamed properties (`spring.web.multipart.*`, `server.context-path`; see `spring_boot_starter_web`).
- `RequestDeadline`, a time limit for the total work of a request and the calls it makes, carried in the `Zone` like a transaction (an extension: Spring has no counterpart): `RequestDeadline.run(budget, body)` and `runUntil(instant, body)` (a nested deadline ends at the earlier of the two, never later), `RequestDeadline.current` (`null` outside any), `remaining`, `isExpired`, `check()`, which throws a `RequestDeadlineExceededException`. It works in the browser too. The web starter's `server.request-timeout` and the Feign starter's `call-timeout` use it.

## 0.5.0

### Breaking

- `ResponseCookie` checks its name, value, domain and path as Spring's `ResponseCookie` does (RFC 6265): a character that would end the value or start another attribute (`;`, `,`, a space, a quote, a control character, non-ASCII) is an `ArgumentError`, so text from a request can never add `; Domain=...`. Its constructor is no longer `const`.
- `IoWebSocketTransport` (and `platformWebSocketTransport()` on `dart:io`) does not read a message over 8 KB, text or binary, and closes the session with 1009, as Tomcat's client in Spring; raise the limits with `maxTextMessageSize` / `maxBinaryMessageSize` (`-1`: no limit).
- An `IoWebSocketSession` of the transport (or of the web starter's server) drops the connection with 4500 (`CloseStatus.sessionNotReliable`) when more than 512 KB wait to be sent or what was sent has not left within 10 seconds, as Spring's `ConcurrentWebSocketSessionDecorator`; set other limits with `IoWebSocketTransport(sendBufferSizeLimit:, sendTimeLimit:)`.
- A connection the other side resets ends `messages` without an error, with `closeStatus` 1006 (`CloseStatus.noCloseFrame`) and the error as the reason, as Tomcat reports it (was a `WebSocketException` and 1002), whether a read or a write met it first, over TLS too.
- `isOpen` is `false` right after `close()`, and `sendMessage` then throws a `WebSocketException`.
- An `IoWebSocketSession` listens to its `dart:io` socket from the start, paused until `messages` is listened to: don't listen to a socket you wrapped in one. Messages that arrive after `close()` while nobody listens are dropped.
- The WebSocket client refuses a handshake answer that picks a subprotocol it did not offer, or any extension (it offers none, so no permessage-deflate), as RFC 6455 asks, and does not follow redirects, as browsers.

### Changes

- `AllowedOrigins`: the origin check of Spring's `CorsConfiguration`, shared by the web starter's CORS and the WebSocket starter's handshake. Origins are compared without case, patterns with case; `*` matches any text, as Spring's `.*`; a port list at the end takes the ports listed (`http://localhost:[3000,3001]`) or, with `[*]`, any port or none; a value may list several, separated by commas; a trailing `/` is ignored.
- `AllowedOrigins` matches patterns in time that grows with the origin's length, however many `*` they have; one difference from Spring: an origin longer than 1024 characters (`maxOriginLength`) is never allowed.
- `@CrossOrigin(allowPrivateNetwork:)`, Spring's attribute for Chrome's Private Network Access; `@CrossOrigin()` without `methods` documents Spring's default, the method the handler is mapped to.
- `@ControllerAdvice.of` and `@RestControllerAdvice.of` narrow an advice to some controllers, as Spring's attributes: `basePackages` (library URI prefixes such as `package:shop/admin/`), `assignableTypes` or `annotations`.
- `PathPattern` leaves matrix parameters out of the match, as Spring: `/books/1111;v=1` matches `/books/{isbn}` with `isbn` `1111`. An escape that is not UTF-8 is matched as written.
- `MultipartParser`: an error in the middle of a part (a size limit, a client that went away) ends that part's content with the error, so its reader never waits for ever; cancelling the parts stops reading the body.
- `IoWebSocketSession.flush()` completes once everything sent has left (and fails with a `WebSocketException` when the connection ends first): await it after each message to send at the network's pace, as Spring's blocking `sendMessage` does. `done` completes when the connection has closed.
- `IoWebSocketSession.fromUpgradedSocket` makes a session, with the limits above, over a socket whose handshake was done by hand (what it sends follows the handshake answer); `webSocketAccept(key)` gives the `Sec-WebSocket-Accept` value.
- `platformWebSocketTransport(maxTextMessageSize:, maxBinaryMessageSize:)`; the browser has no such limits and ignores them.
- A ping between the fragments of a message is answered at once and the message arrives whole (`dart:io`'s own `WebSocket` loses the fragments before it); an unfinished message takes the memory of its payload, however many fragments, empty ones too, it comes in.
- A session goes on reading while its messages wait to be sent, so two peers that both send more than the network holds no longer wait for each other for ever.

## 0.4.3

- Flutter security (#15)
- feat: single sign-on with OAuth 2.0 / OpenID Connect (spring_boot_sta… (#11)
- docs: the READMEs and docs/ rewritten: what it is, why and when you need it, an example, then Spring (#10)

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs
- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- `Principal` now comes from `spring_core_dart` (still exported here, the same type).
- `RequestPostProcessor` and `FunctionRequestPostProcessor` moved here from `spring_boot_starter_test` (`package:spring_web_dart/testing.dart`), so other starters can offer post-processors (the security starter's `user()`, `jwt()`, `csrf()`); the test starter still exports them.

## 0.3.2

- feat: spring_boot_starter_web, WebSocket server endpoints, uploads and downloads

## 0.3.1

- No changes of its own.

## 0.3.0

- feat(spring_boot_starter_flutter): themes from properties, free reads in Spring widgets

## 0.2.3

- add spring application handling
- docs(spring_boot_starter_flutter): add an example for pub.dev

## 0.2.2

- ci: run only the tests of the packages a change affects

## 0.2.1

- feat: spring_boot_starter_flutter, @Log, --dart-define properties, Flutter counter example

## 0.2.0

- `ResponseEntity.status(...).headers(h)` replaces the values of those names like Spring's `putAll` (it added them).
- `ResponseEntity` and `ResponseEntity.status` take only three-digit status codes (100–999), like Spring's `HttpStatusCode.valueOf`; others throw an `ArgumentError`. `HttpResponse` and `StreamedHttpResponse` take those and 0, the opaque redirect a browser gives for `followRedirects: false` (any other code throws).
- `HttpHeaders.addAll(name, values)`, `addHeaders`, `putAll`, `setAll`, `clear`, `size`, `containsHeaderValue`, `isNotEmpty`, `==` / `hashCode` (names in any case), `HttpHeaders.readOnly` (a view whose setters throw).
- `ResponseEntity`: read-only headers, `==` / `hashCode`, `ResponseEntity.of` / `ofNullable` (200 with the body, 404 without one).
- `HttpResponse.bodyText` decodes with the `charset` of the `Content-Type`, quoted or not and in any spelling Dart knows (only `charset=iso-8859-1` / `latin1` were seen); `HttpResponse.decodeBody`.
- `HttpHeaders.lastModified` is lenient like Spring's: `null` for a value that is not an HTTP date (it threw).
- `MediaType.parse` and the constructor check parameters like Spring: names are tokens, values tokens or quoted strings (also single quotes), no empty values, a legal charset name; a parameter without `=` is ignored (it threw) and a repeated name (any case) keeps the last value.
- `MediaType.parse` / `parseMediaTypes` give `MediaType` objects with `includes`, `isCompatibleWith`, `charset`, `qualityValue`, `subtypeSuffix` (Spring's rules for wildcards and `+json` suffixes; `InvalidMediaTypeException`); more constants: `applicationXml`, `applicationProblemJson`, `applicationProblemXml`, `applicationNdjson`, `applicationPdf`, `applicationYaml`, `textXml`, `textMarkdown`, images, multipart, ...
- `HttpHeaders.accept`, `eTag` (quoted like Spring's `setETag`), `ifNoneMatch`, `lastModified`, `date` (HTTP dates: RFC 1123, RFC 850, asctime; `formatDate` / `parseDate`), `contentDisposition` (new `ContentDisposition`, `filename*` for non-ASCII names), `setContentDispositionFormData`.
- `ResponseEntity.status(...)`, `created(uri)`, `accepted()`, `noContent()`, `badRequest()`, `notFound()`, `unprocessableContent()`, `internalServerError()` builders (`header`, `headers`, `location`, `contentType`, `eTag`, `lastModified`, then `body(x)` or `build<T>()`), and `hasBody`.
- Breaking: `HttpMethod.parse` is case-sensitive and does not trim, like Spring's `HttpMethod.valueOf` (`'get'` throws).

## 0.1.7

- Breaking: `HttpStatus` has every Spring Framework 7 constant with Spring 7's names (`unprocessableContent` instead of `unprocessableEntity`, `contentTooLarge`, ...), as an extension type over `int`; `reasonPhrase`, `series` (`HttpStatusSeries`) and `is1xxInformational` / `is2xxSuccessful` / `is3xxRedirection` / `is4xxClientError` / `is5xxServerError` / `isError` are getters, `valueOf` / `resolve` find a constant. The static `HttpStatus.reasonPhrase(int)`, `isSuccess`, `isClientError`, `isServerError` and `isError` are gone.
- Breaking: `statusCode` of `ResponseEntity`, `HttpResponse` and `StreamedHttpResponse` is an `HttpStatusCode` (still an `int`; `HttpStatusCode.valueOf` for any code).
- Breaking: `HttpHeaders.forEach` passes each name once with all its values (`(name, values)`, Spring 7); the name constants end in `Header` (`HttpHeaders.contentType` → `HttpHeaders.contentTypeHeader`, also `acceptHeader`, `authorizationHeader`, `contentLengthHeader`, `userAgentHeader`) and there are many more. New: `toSingleValueMap()`, `contentType`, `location`, `contentLength`, `setBearerAuth`, `setBasicAuth`, `encodeBasicAuth`.
- Breaking: mapping `headers` use Spring's `'Name=value'` syntax; `'Name: value'` is no longer accepted by clients.
- Breaking: `WebSocketConnection` → `WebSocketSession` (`send` → `sendMessage`, `protocol` → `acceptedProtocol`, new `uri` and `isOpen`; `closeCode` / `closeReason` → `closeStatus`); `WebSocketStatus` → `CloseStatus` with Spring's constants (`normal`, `goingAway`, `noStatusCode`, `noCloseFrame`, `serverError`, `serviceRestarted`, `serviceOverload`, ...), `close([CloseStatus status = CloseStatus.normal])` (a normal closure by default, like Spring). `MockWebSocket.url` → `uri`, `closeFromServer([CloseStatus])`.
- `HttpRequest.readTimeout`: the longest wait for data (for the response, then between two chunks of the body), next to `timeout` (the whole exchange); `HttpRequest.followRedirects` (default `true`; `IoHttpTransport` no longer limits it to `GET` and `HEAD` itself).
- Breaking: mapping attributes next to a path use the `.of` constructor, because the path is now an optional positional parameter: `@GetMapping('/books', produces: ...)` is `@GetMapping.of(path: '/books', produces: ...)` (also `PostMapping`, `PutMapping`, `PatchMapping`, `DeleteMapping`); `@RequestMapping('/x', method: ...)` is `@RequestMapping.of(path: '/x', method: ...)`.
- `path` is optional in `@GetMapping()` and the other mapping annotations (`''`: the base path of the client or class).
- `required` and `defaultValue` (`.of` constructors) on `@RequestParam` and `@RequestHeader`, `required` on `@PathVariable`, as in Spring: `required` is `true` by default, a default value implies `false`, a nullable Dart parameter of a query parameter or header is never required.
- `@CookieValue`; `@RequestBody(required:)`; `@RequestParam` / `@RequestHeader` document `Map` parameters (one query parameter / header per entry).
- README: a "Differences from Spring" section.

## 0.1.6

- update road map
- ci: release with a button on main, skip new packages when publishing; shorter pubspec descriptions

## 0.1.5

- Initial version: Request mapping annotations, ResponseEntity, HttpHeaders, HTTP client transport (dart:io and fetch), MockHttpTransport.
- Streaming responses: `HttpTransport.stream` and `StreamedHttpResponse` (dart:io and fetch).
- Server-sent events: `EventStream<T>` (a `Stream<T>` with the whole events in `.events`), `ServerSentEvent<T>`, `SseDecoder`, `connectServerSentEvents` with `EventSource`-style reconnection (`SseReconnect`, `Last-Event-ID`), `MediaType.textEventStream`.
- WebSocket transports: `WebSocketTransport`, `IoWebSocketTransport` (dart:io), `BrowserWebSocketTransport` (js_interop), `platformWebSocketTransport()`, `WebSocketStatus`.
- Testing: `MockHttpTransport.respondEvents` / `respondStream`, `MockWebSocketTransport`.
- `IoHttpTransport`: request headers replace `HttpClient`'s defaults (a `User-Agent` is no longer appended to `Dart/x (dart:io)`).
