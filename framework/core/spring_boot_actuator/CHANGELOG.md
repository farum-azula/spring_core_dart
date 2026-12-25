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

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- **Breaking:** `management.endpoint.<id>.enabled` and `management.endpoints.enabled-by-default` are no longer read (they stop the start, naming the `access` key, see spring_boot_dart), as Spring Boot 4 replaced them with `management.endpoint.<id>.access` and `management.endpoints.access.default`; `EndpointsProperties.enabledByDefault` and the `enabled` of `HealthEndpointProperties`, `InfoEndpointProperties` and `MappingsEndpointProperties` are gone.
- **Breaking:** `@Endpoint(enableByDefault: false)` is `@Endpoint(defaultAccess: EndpointAccess.none)`, Spring Boot 4's `defaultAccess`; `ExposableEndpoint.enableByDefault` is `defaultAccess`, and `isEndpointEnabled` takes `defaultAccess`.
- `management.endpoints.access.max-permitted` (`EndpointsAccessProperties.maxPermitted`, `unrestricted` by default), Spring Boot's cap of every endpoint's access: `none` turns every endpoint off. `endpointAccess` gives an endpoint's access, `EndpointAccess.cap` caps one.
- **Breaking:** `HealthProbesProperties.enabled` is `true` by default (Spring Boot 4: the probes everywhere, not only on Kubernetes and Cloud Foundry).

## 0.11.0

- No changes of its own; released with the family version 0.11.0.

## 0.10.1

- No changes of its own; released with the family version 0.10.1.

## 0.10.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.10.0.

## 0.9.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.9.0.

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

- The `isolates` endpoint (`IsolatesEndpoint`): every isolate of the application with its load (busy share, event-loop lag, requests in flight, the process's memory), asked from the application's first isolate, so whichever isolate of a pool takes the request answers them all.

## 0.7.3

- The `jsonschemas` endpoint (`JsonSchemasEndpoint`): the schemas of the context's `JsonSchemaRegistry` by location, and the schema of every `@Introspected` class made from its introspection with the `ObjectMapper`'s naming; `GET /actuator/jsonschemas/{name}` one by class name or location.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- First version: `@Endpoint`, `@ReadOperation`, `@Selector` and `@EndpointWebExtension` with the endpoint discoverer; the `health` endpoint (`HealthIndicator`, `Health`, `Status` aggregated in Spring Boot's order, the HTTP status mapping, groups, `show-details` / `show-components`, the `ping`, `diskSpace`, `livenessState` and `readinessState` indicators); the `info` endpoint (`InfoContributor`, `BuildProperties` from `build-info.properties`, `GitProperties` from `git.properties`, the `build`, `git`, `env`, `os` and `dart` contributors); the `mappings` endpoint over the `MappingDescriptions` beans; the typed `management.*` and `spring.info.*` properties.
