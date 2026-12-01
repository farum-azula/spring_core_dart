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
