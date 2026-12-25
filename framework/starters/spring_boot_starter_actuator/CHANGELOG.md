## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- Docs: the README's JSON examples are pretty-printed.

## 0.11.1

- **Breaking:** the liveness and readiness probes are on by default on every platform, as in Spring Boot 4 (`management.endpoint.health.probes.enabled`, before only on Kubernetes and Cloud Foundry): the health report lists the `liveness` and `readiness` groups, and its status includes the `livenessState` and `readinessState` indicators.
- **Breaking:** the endpoints follow `management.endpoint.<id>.access`, `management.endpoints.access.default` and the new `management.endpoints.access.max-permitted` only; `management.endpoint.<id>.enabled` and `management.endpoints.enabled-by-default` stop the start (see spring_boot_actuator).

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- No changes of its own; released with the family version 0.10.1.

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

- No changes of its own; released with the family version 0.8.0.

## 0.7.4

- The `isolatesEndpoint` bean: the `isolates` endpoint over HTTP once exposed (`management.endpoints.web.exposure.include=isolates`).
- The `qps` endpoint (`QpsEndpoint`, `GET /actuator/qps` and `/actuator/qps/now`) of the web starter's debug feature, in the build by the same property (`spring.web.debug.qps.enabled: true`); answered the same by every isolate of a pool.
- The modules are only where a server can run (`ModulePlatform.native`).

## 0.7.3

- The `jsonSchemasEndpoint` bean: the `jsonschemas` endpoint, over HTTP once exposed (`management.endpoints.web.exposure.include=jsonschemas`).

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- First version: the endpoints of `spring_boot_actuator` over HTTP through the web starter: `/actuator/health` (with `{*path}`, groups, the Kubernetes probes and their additional paths, `503` for `DOWN` and `OUT_OF_SERVICE`), `/actuator/info`, `/actuator/mappings`, the discovery page with `_links`, Spring Boot's media types (`application/vnd.spring-boot.actuator.v3+json`, `v2`, `application/json`), `management.endpoints.web.base-path`, `.exposure.include` / `.exclude` (only `health` by default), `.path-mapping`, `.discovery.enabled`, `management.endpoint.<id>.enabled` / `.access` and `management.endpoints.enabled-by-default`; the request attribute `EndpointRequest` of the security starter reads.
