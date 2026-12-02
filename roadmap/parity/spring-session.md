# Spring Session

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `spring-session-core` | in | 4 / 27 | 23 | 0 | 13 / 30 | 0 / 0 |
| `spring-session-data-redis` | in | 0 / 15 | 15 | 0 | 0 / 0 | 0 / 0 |
| `spring-session-jdbc` | in | 0 / 11 | 11 | 0 | 0 / 0 | 0 / 0 |

## spring-session-core

### Gap `org.springframework.session.*IndexResolver`, planned in roadmap/spring_boot_starter_security.md: Finding a user's sessions in a shared store (the principal-name index), for session concurrency across instances. (4)

- `org.springframework.session`: `DelegatingIndexResolver`, `IndexResolver`, `PrincipalNameIndexResolver`, `SingleIndexResolver`

### Gap `org.springframework.session.FindByIndexNameSessionRepository`, planned in roadmap/spring_boot_starter_security.md: Finding a user's sessions in a shared store (the principal-name index), for session concurrency across instances; SessionRegistryImpl keeps the ids in one process today. (1)

- `org.springframework.session`: `FindByIndexNameSessionRepository`

### Gap `org.springframework.session.FlushMode`, planned in roadmap/spring_boot_starter_security.md: When a shared session store writes changes (with the shared store). (1)

- `org.springframework.session`: `FlushMode`

### Gap `org.springframework.session.SaveMode`, planned in roadmap/spring_boot_starter_security.md: Which attributes a shared session store writes (with the shared store). (1)

- `org.springframework.session`: `SaveMode`

### Gap `org.springframework.session.config.SessionRepositoryCustomizer`, planned in roadmap/spring_boot_starter_security.md: Customizing a ready session store (its SQL, its keys), with the shared store. (1)

- `org.springframework.session.config`: `SessionRepositoryCustomizer`

### Gap `org.springframework.session.events.*`, planned in unplanned: Session lifecycle events (created, deleted, destroyed, expired); the web starter publishes none. (5)

- `org.springframework.session.events`: `AbstractSessionEvent`, `SessionCreatedEvent`, `SessionDeletedEvent`, `SessionDestroyedEvent`, `SessionExpiredEvent`

### Gap `org.springframework.session.security.SpringSessionBackedSessionRegistry`, planned in roadmap/spring_boot_starter_security.md: Session concurrency over a shared session store; SessionRegistryImpl counts in one process today. (1)

- `org.springframework.session.security`: `SpringSessionBackedSessionRegistry`

### Gap `org.springframework.session.security.web.authentication.SpringSessionRememberMeServices`, planned in roadmap/spring_boot_starter_security.md: Remember-me as a longer session lifetime (remember-me is planned in the security starter). (1)

- `org.springframework.session.security.web.authentication`: `SpringSessionRememberMeServices`

### Gap `org.springframework.session.web.http.*HttpSessionIdResolver`, planned in unplanned: Session ids from a header (X-Auth-Token) or a custom resolver; the web starter reads the cookie only. (3)

- `org.springframework.session.web.http`: `CompositeHttpSessionIdResolver`, `HeaderHttpSessionIdResolver`, `HttpSessionIdResolver`

### Gap `org.springframework.session.web.socket.*`, planned in unplanned: WebSocket connections that keep the HTTP session alive and close when it ends (the STOMP broker integration). (5)

- `org.springframework.session.web.socket.config.annotation`: `AbstractSessionWebSocketMessageBrokerConfigurer`
- `org.springframework.session.web.socket.events`: `SessionConnectEvent`
- `org.springframework.session.web.socket.handler`: `WebSocketConnectHandlerDecoratorFactory`, `WebSocketRegistryListener`
- `org.springframework.session.web.socket.server`: `SessionRepositoryMessageInterceptor`

### Found types with members missing (4)

- `org.springframework.session.MapSessionRepository` (Dart `InMemoryHttpSessionRepository`), 3 of 6: `save`, `setDefaultMaxInactiveInterval`, `setSessionIdGenerator`
- `org.springframework.session.Session` (Dart `StoredHttpSession`), 3 of 14: `changeSessionId`, `getAttributeOrDefault`, `getRequiredAttribute`
- `org.springframework.session.SessionRepository` (Dart `HttpSessionRepository`), 1 of 4: `save`
- `org.springframework.session.web.http.SessionRepositoryFilter` (Dart `HttpSessionFilter`), 6 of 6: `DEFAULT_ORDER`, `INVALID_SESSION_ID_ATTR`, `SESSION_REPOSITORY_ATTR`, `doFilterInternal`, `doFilterNestedErrorDispatch`, `setHttpSessionIdResolver`

### Left out

- **differs** (17)
  - `org.springframework.session.MapSession` (1, proposed): A repository's sessions extend StoredHttpSession; InMemoryHttpSessionRepository keeps its own.
  - `org.springframework.session.*Reactive*` (5, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.session.*SessionIdGenerator` (2, proposed): A repository makes its sessions' ids itself (HttpSessionRepository.createSession and changeSessionId).
  - `org.springframework.session.config.annotation.web.http.*` (2, proposed): The web starter's auto-configuration puts the HttpSessionRepository bean behind HttpSessionFilter; no annotation turns it on.
  - `org.springframework.session.config.annotation.web.server.*` (2, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.session.web.http.Cookie*` (3, proposed): The web starter's HttpSessionManager reads and writes the session cookie, configured by server.servlet.session.cookie.* (HttpSessionProperties). The tool finds the web package's CookieValue annotation under CookieSerializer.CookieValue without this rule.
  - `org.springframework.session.web.http.DefaultCookieSerializer` (1, proposed): The web starter's HttpSessionManager reads and writes the session cookie, configured by server.servlet.session.cookie.* (HttpSessionProperties).
  - `org.springframework.session.web.server.*` (1, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
- **jvm** (2)
  - `org.springframework.session.web.context.AbstractHttpSessionApplicationInitializer` (1, proposed): Registers the filter in a servlet container.
  - `org.springframework.session.web.http.SessionEventHttpSessionListenerAdapter` (1, proposed): Relays session events to servlet HttpSessionListeners.

## spring-session-data-redis

### Gap `org.springframework.session.data.redis`, planned in roadmap/spring_boot_starter_data.md: Sessions in Redis (spring.session.store-type=redis), planned with Redis in the data starter, which the owner postponed indefinitely (November 2026). (15)

- `org.springframework.session.data.redis`: `RedisIndexedSessionRepository`, `RedisIndexedSessionRepository.RedisSession`, `RedisSessionExpirationStore`, `RedisSessionMapper`, `RedisSessionRepository`, `SortedSetRedisSessionExpirationStore`
- `org.springframework.session.data.redis.config`: `ConfigureNotifyKeyspaceEventsAction`, `ConfigureRedisAction`
- `org.springframework.session.data.redis.config.annotation`: `SpringSessionRedisConnectionFactory`, `SpringSessionRedisOperations`
- `org.springframework.session.data.redis.config.annotation.web.http`: `AbstractRedisHttpSessionConfiguration`, `EnableRedisHttpSession`, `EnableRedisIndexedHttpSession`, `RedisHttpSessionConfiguration`, `RedisIndexedHttpSessionConfiguration`

### Left out

- **differs** (10)
  - `org.springframework.session.*Reactive*` (5, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).
  - `org.springframework.session.data.redis.config.annotation.web.server.*` (5, proposed): The reactive (WebFlux) stack; the port has one asynchronous web stack in the style of Web MVC (scope.yaml leaves spring-webflux out).

## spring-session-jdbc

### Gap `org.springframework.session.jdbc`, planned in roadmap/spring_boot_starter_security.md: Sessions in a database (JdbcIndexedSessionRepository), the shared session store; an application can implement HttpSessionRepository over the data starter today. (11)

- `org.springframework.session.jdbc`: `Db2JdbcIndexedSessionRepositoryCustomizer`, `JdbcIndexedSessionRepository`, `MySqlJdbcIndexedSessionRepositoryCustomizer`, `OracleJdbcIndexedSessionRepositoryCustomizer`, `PostgreSqlJdbcIndexedSessionRepositoryCustomizer`, `SqlServerJdbcIndexedSessionRepositoryCustomizer`
- `org.springframework.session.jdbc.config.annotation`: `SpringSessionDataSource`, `SpringSessionTransactionManager`
- `org.springframework.session.jdbc.config.annotation.web.http`: `EnableJdbcHttpSession`, `JdbcHttpSessionConfiguration`
- `org.springframework.session.jdbc.util`: `JdbcSchemaUtils`
