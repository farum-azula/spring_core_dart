## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Fixed:** a method of a `@WebSocketEndpoint` bean behind a proxy of its interfaces only (a `final` or `sealed` class, or a build with `aop_proxies: interfaces`) is not called past the advice of that proxy: a `@PreAuthorize` or another advice of a method an interface declares was skipped. The call now fails with an `AopConfigException` that says what to change; a method the proxy advises nothing of is called as before. Advice that matches an endpoint method none of the interfaces declares, which such a proxy has no member for, fails the build, or the start when the build cannot read it. **Breaking** for an application that ran such a method without its advice.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- A binary message read as JSON into an `@OnMessage` parameter is decoded strictly, as a `String` parameter already was: bytes that are not UTF-8 are a `FormatException` for `@OnError` (`cannot read the message as ...`), where the object got replacement characters.

- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- A connection or reply that is already there is wrapped with `Future.syncValue` (faster than `Future.value`, as the analyzer of Dart 3.14.2 asks); nothing changes for its users.

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- The documentation compares `@WebSocketClient`, `@PhoenixChannel` and the `spring.websocket.client.config.*` keys with HTTP service interfaces and `spring.http.serviceclient.*`.

## 0.10.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.10.0.

## 0.9.0

- Its code names the introspection classes by their new names (`Introspector`, `Introspection`, `IntrospectedProperty`, `IntrospectedMethod`, `IntrospectedConstructor`, `IntrospectedParameter`; spring_core_dart's renames); nothing changes for its users.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- Fixed: `PhoenixChannelSession.send` made while the channel is not joined waits at most the push timeout (`phoenix.push-timeout`): its future then fails with a `TimeoutException` and the event is dropped. Before, such events waited without limit while the server was away and were all sent at once after the join.
- Fixed: a topic of a `@PhoenixChannel` that only `@Push` methods used was never left, so pushes to `room:{id}` over many ids kept a joined channel per id, joined again at every reconnection. A topic is now left once it stayed unused, with no `@OnEvent` listener and no push on its way, for the push timeout (`phoenix.push-timeout`); a push or a listener within that time keeps it, so a client that pushes now and then does not join for every push. The same wait applies after the last listener cancelled (before, the topic was left at once, also under a push on its way). A topic whose join failed is given up when its push failed. `leave` and closing the application leave at once.
- A Phoenix Channels client, for Phoenix (Elixir) servers and services that speak their protocol: many topics over one WebSocket connection. Declared like a `@WebSocketClient`: a `@PhoenixChannel(name, topic: 'room:{id}', url:, vsn:)` interface with `@OnEvent('name')` methods (`Stream<T>`), `@Push('name')` methods (`Future<T>` of the reply's response, `Future<void>`, `reply: false` for an event without a reply) and an optional `leave`; the topic's `{name}` is filled from the method's parameters, each topic is joined on its first listener or push and left with its last listener. The join payload comes from a `@JoinPayload()` parameter and from `PhoenixJoinInterceptor` beans. In code: the `PhoenixSocketFactory` bean gives a `PhoenixSocket` per client name and address, which gives a `PhoenixChannelSession` per topic (`join`, `push`, `send`, `messages`, `on(event)`, `states`, `leave`); `PhoenixMessage`, `PhoenixReply`, `PhoenixJoinException`, `PhoenixPushException`; the wire formats `PhoenixSerializerV2` (`vsn` 2.0.0, the default) and `PhoenixSerializerV1`, a `PhoenixSerializer` bean adds another. The socket uses the client's connection handling (transport, `reconnect.*`, handshake interceptors), sends a heartbeat and reconnects when one is not answered, and joins every channel again, with a fresh payload, after a reconnection and after a `phx_error`. New properties `spring.websocket.client.config.<name>.phoenix.heartbeat-interval` (`30s`), `phoenix.push-timeout` (`10s`) and `phoenix.vsn` (`2.0.0`); `WebSocketClientConfig.phoenix` (`PhoenixSocketConfig`).
- Message size limits per client: `spring.websocket.client.config.<name>.max-text-message-size` and `max-binary-message-size` (falling back to `config.default.*`, then to the application's `spring.websocket.client.max-text-message-size` / `max-binary-message-size`, 8 KB), so one server that sends large messages gets a limit of its own. `WebSocketClientConfig.maxTextMessageSize` / `maxBinaryMessageSize` (`null`: the transport's limits); the `WebSocketConnectionManager` asks the transport for them at every connection, so they hold for `@WebSocketClient` interfaces, `@PhoenixChannel` interfaces and `PhoenixSocket`s, and for a `WebSocketTransport` bean of the application. Nothing changes while the new properties are not set.
- `WebSocketConnectionManager.connectionChanges` (each change of `isConnected`) and `reconnect([reason])` (drops the open connection and opens a new one with the reconnect policy), for a protocol kept on top of the connection.

## 0.7.4

- The server side (`webSocketSessionRegistry`, `webSocketHandlerMapping`) is a module of its own, `springBootStarterWebsocketServerAutoConfiguration`, only where a server can run (`ModulePlatform.native`): a Flutter web app that uses the starter for its `@WebSocketClient`s carries no server code. A test that builds a context by hand and has server endpoints names both modules. `WebSocketSessionRegistry` is an `IsolateLocalState`: with a pool of server isolates a broadcast reaches the sessions of its own isolate, and the pool's warning says so.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- No changes of its own; released with the family version 0.7.1.

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

### Changes

- The editor metadata of `spring.websocket.client.*` is made from code and the starter reads the same classes: `WebSocketProperties` and `WebSocketClientSettings` are bound by the Binder. The hand-written `spring_metadata_additional.json` is gone.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

### Changes

- The server logs its WebSocket life at debug as Spring does: handshake accepted or refused (with the origin, quoted and cut), session opened and closed with its close code; at trace the size of each message received. Never the text of a message, a token or a header of the handshake.

## 0.5.0

### Breaking

- On `dart:io`, `@WebSocketClient` connections do not read a server message over 8 KB (text or binary): the connection closes with 1009 and the streams end with a `WebSocketException`, as with Tomcat's default for Spring's `StandardWebSocketClient`. Raise the limits with `spring.websocket.client.max-text-message-size` and `max-binary-message-size` (`-1`: no limit).
- Endpoint origin patterns (`allowedOriginPatterns`, `setAllowedOriginPatterns`) are compared with case (origins without), checked by `AllowedOrigins` as Spring's `CorsConfiguration` checks them.
- The server's own origin needs the same scheme too, as Spring's `OriginHandshakeInterceptor`: `Origin: wss://host` is not an `https` server's own origin.

### Changes

- On `dart:io` a client connection whose server takes nothing is dropped (4500) when more than 512 KB wait to be sent or what was sent has not left within 10 seconds, and reconnects as after any lost connection (4500 counts as temporary); declare an `IoWebSocketTransport(sendBufferSizeLimit: ..., sendTimeLimit: ...)` bean for other limits.
- The client's log lines and the exceptions it passes on show query values and user information as `***` (`ws://chat.test/ws?token=***`); the original error stays the exception's `cause`.
- Server endpoints: the connection is not read while a message is handled, so a client that sends faster than the handler works waits instead of filling the server's memory.
- A session closed in `afterConnectionEstablished` or `@OnOpen` (or an `@OnOpen` that throws) no longer crashes the server process: anything that fails for a connection is logged and closes it with 1011, `afterConnectionClosed` / `@OnClose` runs once, and the session leaves `WebSocketSessionRegistry`.
- A client that resets the connection ends the session with 1006 and the error as the reason, over TLS too; after `session.close(status)`, `@OnClose` gets that status.
- An endpoint's `@PathVariable` may be an `int`, `double`, `bool`, enum, ..., converted by the `ConversionService` as on controllers: a value that does not convert answers the handshake with 400 (it failed every connection), and a type nothing converts a `String` to stops the start.
- Session ids are random UUIDs, as Spring's (they were sequential).
- Origins take Spring's port lists (`http://localhost:[3000,3001]`, `[*]`: any port or none), comma-separated values and a trailing `/`; `*` matches any text, as Spring's `.*`. An `Origin` longer than 1024 characters, or one that is not a URL, gets a 403.
- `ServerWebSocketSession.messages` is read by the server itself (listening to it again throws); receive messages in `handleMessage` or the `@OnMessage` method.

## 0.4.3

- Flutter security (#15)
- feat(security): spring_boot_starter_flutter_security — app login on e… (#13)
- feat: single sign-on with OAuth 2.0 / OpenID Connect (spring_boot_sta… (#11)
- docs: the READMEs and docs/ rewritten: what it is, why and when you need it, an example, then Spring (#10)

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- feat: spring_security_core, spring_boot_starter_security and a CI quality gate

## 0.3.2

- feat: hot reload on the Dart VM, flutter_notes example, fixes for example resources and workspace builds
- feat: spring_boot_starter_web, WebSocket server endpoints, uploads and downloads

## 0.3.1

- **Brings logging, like every Spring Boot starter:** depends on and re-exports `spring_boot_starter_logging` (and through it `spring_boot_dart` and `spring_core_dart`), so the starter is the only dependency an application lists, and one import gives everything. An application using it now gets the logging system (Boot's console format, `logging.*` properties) without adding the logging starter; `logging.enabled=false` turns it off.
- The example is a Spring Boot application: a `@WebSocketClient` against a local echo server.
- Tests take `MockWebSocketTransport` from `spring_boot_starter_test` (README).
- `spring_auto_configuration.dart` re-exports the logging starter's (and through it `spring_boot_dart`'s) auto-configuration, so a test naming `springBootAutoConfiguration` (`ApplicationContextRunner`) needs no other dependency.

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

- the auto-configured `webSocketTransport` backs off for a `WebSocketTransport` registered by an `@Import`ed `BeanRegistrar` / `ImportBeanDefinitionRegistrar` of the application; its condition is decided when the auto-configuration is read, like Boot's `OnBeanCondition`
- `reconnect.delay=0` waits nothing (± `jitter`) on every attempt; from attempt 1074 the wait was NaN, which threw and stopped reconnecting.
- After giving up on a server that accepts and closes at once, the retry count starts over for the next listener (it got a single attempt).
- No reconnect is made once every listener cancelled (a scheduled attempt still connected); the next listener starts afresh.
- `reconnect.*` is checked like Spring 7's `RetryPolicy.Builder` (`WebSocketReconnectPolicy.validate`): `delay` and `jitter` not negative, `multiplier` at least 1, `max-delay` positive, `max-retries` not negative; anything else fails the start naming the property, with the duration written like `1m` or `500ms`. A `delay` above `max-delay` is accepted, as in Spring (the waits are then `max-delay`).
- The retry count is reset only once a connection proves stable (a message, or open for `reconnect.max-delay`): a server that accepts and closes at once no longer keeps `reconnect.max-retries` from stopping.
- A send (or `connect()`) without a connection waits for the next attempt only and fails with it (it waited forever while listeners kept reconnecting without `max-retries`).
- `WebSocketClientFactory.destroy()` returns a future that completes once the open connections are closed (awaited by `closeAsync()`).
- A client's `default-request-headers` replace `default`'s of the same name in any case (both were sent).
- `reconnect.enabled` takes true / false in any case (and on / off, yes / no, 1 / 0); anything else fails the start (`nope` was on).
- Breaking: `WebSocketClientConfig.defaultRequestHeaders` is a `Map<String, List<String>>` bound through the Binder: `X: a,b` and YAML lists (`X[0]`) give several header values.

## 0.1.7

- `spring.websocket.client.config.*` keys with relaxed names: `connectTimeout`, `reconnect.maxRetries`, `defaultRequestHeaders.X-Shop`, environment variables
- Breaking: the reconnect properties are named like Spring 7's `RetryPolicy`, under `reconnect.*`: `reconnect` → `reconnect.enabled`, `reconnect-delay` → `reconnect.delay`, `max-reconnect-delay` → `reconnect.max-delay`, `max-attempts` → `reconnect.max-retries` (retries after the first attempt: `max-attempts=N` is `max-retries=N-1`); new `reconnect.multiplier` (default 2) and `reconnect.jitter` (default none), computed like Spring's `ExponentialBackOff`.
- Breaking: `WebSocketClientConfig.reconnect` is a `WebSocketReconnectPolicy` (`enabled`, `delay`, `multiplier`, `maxDelay`, `jitter`, `maxRetries`, `delayFor(retry)`); `reconnectDelay`, `maxReconnectDelay` and `maxAttempts` are gone.
- Breaking: the reconnecting `WebSocketSession` is now `WebSocketConnectionManager` (Spring's name; `isOpen` → `isConnected`, `send` → `sendMessage`), `WebSocketInvocationHandler.session` → `connectionManager`; `WebSocketSession` is now `spring_web_dart`'s open connection (formerly `WebSocketConnection`).

## 0.1.6

- update road map
- ci: release with a button on main, skip new packages when publishing; shorter pubspec descriptions

## 0.1.5

- Initial version: @WebSocketClient interfaces with @OnMessage streams and @SendMessage methods, JSON through ObjectMapper, one shared connection per client opened on demand, reconnection with backoff, handshake interceptors, spring.websocket.client.config.* properties.
