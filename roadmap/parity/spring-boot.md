# Spring Boot

Part of the [Spring parity inventory](README.md); written by the tool, not edited by hand.

## Artifacts

| Artifact | Decision | Types found / in scope | Gaps | Untriaged | Members missing / compared | Properties present / in scope |
|---|---|---|---|---|---|---|
| `spring-boot` | in | 69 / 162 | 93 | 0 | 144 / 310 | 45 / 70 |
| `spring-boot-activemq` | out (integration), proposed: An integration with ActiveMQ, which the port has no client for. |  |  |  |  |  |
| `spring-boot-actuator` | in | 39 / 123 | 84 | 0 | 54 / 109 | 2 / 28 |
| `spring-boot-actuator-autoconfigure` | in | 7 / 27 | 20 | 0 | 2 / 17 | 14 / 58 |
| `spring-boot-amqp` | out (integration), proposed: An integration with AMQP brokers, which the port has no client for. |  |  |  |  |  |
| `spring-boot-amqp-rabbitmq` | out (integration), proposed: An integration with AMQP brokers, which the port has no client for. |  |  |  |  |  |
| `spring-boot-artemis` | out (integration), proposed: An integration with Artemis, which the port has no client for. |  |  |  |  |  |
| `spring-boot-autoconfigure` | in | 22 / 51 | 29 | 0 | 47 / 114 | 31 / 43 |
| `spring-boot-autoconfigure-classic` | out (fact), decided (a fact): Boot 4's bundle of the classic auto-configurations, dependencies only. |  |  |  |  |  |
| `spring-boot-autoconfigure-classic-modules` | out (fact), decided (a fact): Boot 4's bundle of the classic auto-configurations, dependencies only. |  |  |  |  |  |
| `spring-boot-autoconfigure-processor` | out (generator), proposed: A javac annotation processor; the generator does its work. |  |  |  |  |  |
| `spring-boot-batch` | out (integration), proposed: Spring Batch, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-batch-data-mongodb` | out (integration), proposed: Spring Batch, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-batch-jdbc` | out (integration), proposed: Spring Batch, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-buildpack-platform` | out (jvm), proposed: Cloud Native Buildpacks images of the Maven and Gradle plugins. |  |  |  |  |  |
| `spring-boot-cache` | in | 2 / 11 | 9 | 0 | 6 / 11 | 2 / 9 |
| `spring-boot-cache-test` | in | 0 / 1 | 1 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-cassandra` | out (integration), proposed: An integration with Cassandra, which the port has no client for. |  |  |  |  |  |
| `spring-boot-cloudfoundry` | out (integration), proposed: Cloud Foundry's actuator. |  |  |  |  |  |
| `spring-boot-configuration-metadata` | out (generator), proposed: Build tooling of the JVM; the generator writes the metadata. |  |  |  |  |  |
| `spring-boot-configuration-processor` | out (generator), proposed: A javac annotation processor; the generator does its work. |  |  |  |  |  |
| `spring-boot-couchbase` | out (integration), proposed: An integration with Couchbase, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-cassandra` | out (integration), proposed: An integration with Cassandra, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-cassandra-test` | out (integration), proposed: An integration with Cassandra, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-commons` | in | 3 / 3 | 0 | 0 | 18 / 20 | 8 / 8 |
| `spring-boot-data-couchbase` | out (integration), proposed: An integration with Couchbase, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-couchbase-test` | out (integration), proposed: An integration with Couchbase, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-elasticsearch` | out (integration), proposed: An integration with Elasticsearch, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-elasticsearch-test` | out (integration), proposed: An integration with Elasticsearch, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-jdbc` | in | 1 / 1 | 0 | 0 | 2 / 2 | 0 / 0 |
| `spring-boot-data-jdbc-test` | in | 1 / 1 | 0 | 0 | 4 / 5 | 0 / 0 |
| `spring-boot-data-jpa` | out (jvm), proposed: Spring Data JPA. |  |  |  |  |  |
| `spring-boot-data-jpa-test` | out (jvm), proposed: Spring Data JPA. |  |  |  |  |  |
| `spring-boot-data-ldap` | out (integration), proposed: LDAP; no LDAP client in Dart. |  |  |  |  |  |
| `spring-boot-data-ldap-test` | out (integration), proposed: LDAP; no LDAP client in Dart. |  |  |  |  |  |
| `spring-boot-data-mongodb` | out (integration), proposed: An integration with MongoDB, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-mongodb-test` | out (integration), proposed: An integration with MongoDB, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-neo4j` | out (integration), proposed: An integration with Neo4j, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-neo4j-test` | out (integration), proposed: An integration with Neo4j, which the port has no client for. |  |  |  |  |  |
| `spring-boot-data-r2dbc` | out (differs), proposed: Reactive database access. |  |  |  |  |  |
| `spring-boot-data-r2dbc-test` | out (differs), proposed: Reactive database access. |  |  |  |  |  |
| `spring-boot-data-redis` | in | 0 / 26 | 26 | 0 | 0 / 0 | 0 / 45 |
| `spring-boot-data-redis-test` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-data-rest` | out (integration), proposed: Spring Data REST. |  |  |  |  |  |
| `spring-boot-devtools` | out (differs), proposed: Restarts and live reload of the JVM; Dart has hot reload. |  |  |  |  |  |
| `spring-boot-docker-compose` | out (integration), proposed: Starts Docker Compose services in development. |  |  |  |  |  |
| `spring-boot-elasticsearch` | out (integration), proposed: An integration with Elasticsearch, which the port has no client for. |  |  |  |  |  |
| `spring-boot-flyway` | in | 2 / 9 | 7 | 0 | 83 / 118 | 17 / 48 |
| `spring-boot-freemarker` | out (jvm), proposed: FreeMarker, a Java template engine. |  |  |  |  |  |
| `spring-boot-graphql` | out (integration), proposed: Spring for GraphQL, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-graphql-test` | out (integration), proposed: Spring for GraphQL, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-groovy-templates` | out (jvm), proposed: Groovy templates. |  |  |  |  |  |
| `spring-boot-grpc-client` | out (integration), proposed: Spring gRPC, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-grpc-server` | out (integration), proposed: Spring gRPC, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-grpc-test` | out (integration), proposed: Spring gRPC, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-gson` | out (jvm), proposed: Gson, another Java JSON library. |  |  |  |  |  |
| `spring-boot-h2console` | out (jvm), proposed: The console of H2, a Java database. |  |  |  |  |  |
| `spring-boot-hateoas` | out (integration), proposed: Spring HATEOAS, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-hazelcast` | out (integration), proposed: An integration with Hazelcast, which the port has no client for. |  |  |  |  |  |
| `spring-boot-health` | in | 30 / 33 | 3 | 0 | 20 / 93 | 18 / 21 |
| `spring-boot-hibernate` | out (jvm), proposed: Hibernate, a Java ORM. |  |  |  |  |  |
| `spring-boot-http-client` | in | 8 / 11 | 3 | 0 | 16 / 37 | 4 / 6 |
| `spring-boot-http-codec` | out (differs), proposed: The reactive stack's codecs. |  |  |  |  |  |
| `spring-boot-http-converter` | in | 0 / 1 | 1 | 0 | 0 / 0 | 0 / 1 |
| `spring-boot-integration` | out (integration), proposed: Spring Integration, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-jackson` | in | 1 / 5 | 4 | 0 | 0 / 1 | 14 / 23 |
| `spring-boot-jackson2` | out (differs), proposed: Jackson 2, which Boot 4 keeps beside Jackson 3 for a while. |  |  |  |  |  |
| `spring-boot-jarmode-tools` | out (jvm), proposed: Jar layers for containers. |  |  |  |  |  |
| `spring-boot-jdbc` | in | 5 / 5 | 0 | 0 | 37 / 53 | 6 / 11 |
| `spring-boot-jdbc-test` | in | 1 / 3 | 2 | 0 | 2 / 2 | 0 / 0 |
| `spring-boot-jersey` | out (jvm), proposed: JAX-RS (Jersey), a Java API. |  |  |  |  |  |
| `spring-boot-jetty` | out (jvm), proposed: An embedded server of the JVM; the port serves with dart:io. |  |  |  |  |  |
| `spring-boot-jms` | out (jvm), proposed: JMS, a Java API. |  |  |  |  |  |
| `spring-boot-jooq` | out (jvm), proposed: jOOQ, a Java library. |  |  |  |  |  |
| `spring-boot-jooq-test` | out (jvm), proposed: jOOQ, a Java library. |  |  |  |  |  |
| `spring-boot-jpa` | out (jvm), proposed: JPA, a Java API. |  |  |  |  |  |
| `spring-boot-jpa-test` | out (jvm), proposed: JPA, a Java API. |  |  |  |  |  |
| `spring-boot-jsonb` | out (jvm), proposed: JSON-B, another Java JSON API. |  |  |  |  |  |
| `spring-boot-kafka` | out (integration), proposed: An integration with Kafka, which the port has no client for. |  |  |  |  |  |
| `spring-boot-kotlinx-serialization-json` | out (jvm), proposed: Kotlin's serialization. |  |  |  |  |  |
| `spring-boot-ldap` | out (integration), proposed: LDAP; no LDAP client in Dart. |  |  |  |  |  |
| `spring-boot-liquibase` | out (integration), proposed: Liquibase; the data starter's migrations follow Flyway's conventions. |  |  |  |  |  |
| `spring-boot-loader` | out (jvm), proposed: The executable jar's launcher; Dart compiles to an executable. |  |  |  |  |  |
| `spring-boot-mail` | in | 0 / 3 | 3 | 0 | 0 / 0 | 0 / 13 |
| `spring-boot-micrometer-metrics` | in | 0 / 30 | 30 | 0 | 0 / 0 | 0 / 19 |
| `spring-boot-micrometer-metrics-test` | in | 0 / 1 | 1 | 0 | 0 / 0 | 0 / 1 |
| `spring-boot-micrometer-observation` | in | 0 / 10 | 10 | 0 | 0 / 0 | 1 / 6 |
| `spring-boot-micrometer-tracing` | out (integration), proposed: Micrometer tracing, a Java library. |  |  |  |  |  |
| `spring-boot-micrometer-tracing-brave` | out (integration), proposed: Micrometer tracing, a Java library. |  |  |  |  |  |
| `spring-boot-micrometer-tracing-opentelemetry` | out (integration), proposed: Micrometer tracing, a Java library. |  |  |  |  |  |
| `spring-boot-micrometer-tracing-test` | out (integration), proposed: Micrometer tracing, a Java library. |  |  |  |  |  |
| `spring-boot-mongodb` | out (integration), proposed: An integration with MongoDB, which the port has no client for. |  |  |  |  |  |
| `spring-boot-mustache` | out (jvm), proposed: Mustache (JMustache) views. |  |  |  |  |  |
| `spring-boot-neo4j` | out (integration), proposed: An integration with Neo4j, which the port has no client for. |  |  |  |  |  |
| `spring-boot-netty` | out (jvm), proposed: An embedded server of the JVM; the port serves with dart:io. |  |  |  |  |  |
| `spring-boot-opentelemetry` | out (integration), proposed: OpenTelemetry's Java SDK. |  |  |  |  |  |
| `spring-boot-persistence` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-properties-migrator` | out (differs), proposed: Reports renamed keys at startup and maps them; the port's RenamedPropertiesEnvironmentPostProcessor stops the start on a renamed key instead (spring_boot_dart README). |  |  |  |  |  |
| `spring-boot-pulsar` | out (integration), proposed: An integration with Pulsar, which the port has no client for. |  |  |  |  |  |
| `spring-boot-quartz` | out (integration), proposed: Quartz, a Java scheduler; the scheduling starter is Spring's own scheduling. |  |  |  |  |  |
| `spring-boot-r2dbc` | out (differs), proposed: Reactive database access. |  |  |  |  |  |
| `spring-boot-rabbitmq` | out (integration), proposed: An integration with RabbitMQ, which the port has no client for. |  |  |  |  |  |
| `spring-boot-reactor` | out (differs), proposed: Project Reactor and Reactor Netty, the reactive stack. |  |  |  |  |  |
| `spring-boot-reactor-netty` | out (differs), proposed: Project Reactor and Reactor Netty, the reactive stack. |  |  |  |  |  |
| `spring-boot-restclient` | in | 2 / 4 | 2 | 0 | 0 / 2 | 0 / 0 |
| `spring-boot-restclient-test` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-restdocs` | out (integration), proposed: Spring REST Docs, a project the port does not follow. |  |  |  |  |  |
| `spring-boot-resttestclient` | out (differs), proposed: TestRestTemplate and RestTestClient over a running server; MockMvc and the real-port tests stand for them. |  |  |  |  |  |
| `spring-boot-rsocket` | out (integration), proposed: RSocket, a protocol the port has no client or server for. |  |  |  |  |  |
| `spring-boot-rsocket-test` | out (integration), proposed: RSocket, a protocol the port has no client or server for. |  |  |  |  |  |
| `spring-boot-security` | in | 7 / 11 | 4 | 0 | 15 / 28 | 4 / 4 |
| `spring-boot-security-oauth2-authorization-server` | out (differs), decided (docs/security-spring-comparison.md): An authorization server; use an identity provider (Keycloak, Auth0, ...). |  |  |  |  |  |
| `spring-boot-security-oauth2-client` | in | 4 / 4 | 0 | 0 | 1 / 35 | 2 / 2 |
| `spring-boot-security-oauth2-resource-server` | in | 1 / 6 | 5 | 0 | 21 / 21 | 9 / 13 |
| `spring-boot-security-saml2` | out (differs), decided (docs/security-spring-comparison.md): SAML 2.0. |  |  |  |  |  |
| `spring-boot-security-test` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-sendgrid` | out (integration), proposed: An integration with SendGrid. |  |  |  |  |  |
| `spring-boot-servlet` | out (jvm), proposed: The servlet API; the port's web server is not a servlet container. |  |  |  |  |  |
| `spring-boot-session` | in | 0 / 8 | 8 | 0 | 0 / 0 | 0 / 3 |
| `spring-boot-session-data-redis` | in | 0 / 3 | 3 | 0 | 0 / 0 | 0 / 6 |
| `spring-boot-session-jdbc` | in | 0 / 2 | 2 | 0 | 0 / 0 | 0 / 8 |
| `spring-boot-sql` | in | 4 / 4 | 0 | 0 | 9 / 38 | 7 / 9 |
| `spring-boot-starter` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-activemq` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-activemq-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-actuator` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-actuator-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-amqp` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-amqp-rabbitmq` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-amqp-rabbitmq-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-amqp-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-artemis` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-artemis-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-aspectj` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-aspectj-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch-data-mongodb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch-data-mongodb-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch-jdbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-batch-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cache` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cache-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cassandra` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cassandra-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-classic` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cloudfoundry` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-cloudfoundry-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-couchbase` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-couchbase-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-cassandra` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-cassandra-reactive` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-cassandra-reactive-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-cassandra-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-couchbase` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-couchbase-reactive` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-couchbase-reactive-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-couchbase-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-elasticsearch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-elasticsearch-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-jdbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-jpa` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-jpa-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-ldap` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-ldap-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-mongodb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-mongodb-reactive` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-mongodb-reactive-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-mongodb-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-neo4j` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-neo4j-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-r2dbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-r2dbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-redis` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-redis-reactive` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-redis-reactive-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-redis-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-rest` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-data-rest-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-elasticsearch` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-elasticsearch-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-flyway` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-flyway-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-freemarker` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-freemarker-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-graphql` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-graphql-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-groovy-templates` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-groovy-templates-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-grpc-client` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-grpc-client-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-grpc-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-grpc-server-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-gson` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-gson-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-hateoas` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-hateoas-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-hazelcast` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-hazelcast-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-integration` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-integration-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jackson` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jackson-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jdbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jersey` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jersey-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jetty` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jetty-runtime` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jms` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jms-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jooq` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jooq-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-json` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jsonb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-jsonb-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-kafka` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-kafka-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-kotlinx-serialization-json` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-kotlinx-serialization-json-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-ldap` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-ldap-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-liquibase` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-liquibase-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-log4j2` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-logback` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-logging` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mail` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mail-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-micrometer-metrics` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-micrometer-metrics-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mongodb` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mongodb-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mustache` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-mustache-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-neo4j` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-neo4j-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-oauth2-authorization-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-oauth2-client` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-oauth2-resource-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-opentelemetry` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-opentelemetry-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-pulsar` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-pulsar-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-quartz` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-quartz-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-r2dbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-r2dbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-rabbitmq` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-rabbitmq-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-reactor-netty` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-restclient` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-restclient-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-restdocs` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-rsocket` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-rsocket-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-authorization-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-authorization-server-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-client` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-client-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-resource-server` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-oauth2-resource-server-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-saml2` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-saml2-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-security-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-sendgrid` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-sendgrid-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-session-data-redis` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-session-data-redis-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-session-jdbc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-session-jdbc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-test-classic` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-thymeleaf` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-thymeleaf-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-tomcat` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-tomcat-runtime` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-validation` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-validation-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-web` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-web-server-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-web-services` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webclient` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webclient-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webflux` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webflux-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webmvc` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webmvc-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webservices` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-webservices-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-websocket` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-websocket-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-zipkin` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-starter-zipkin-test` | out (fact), decided (a fact): A starter, its dependencies only. |  |  |  |  |  |
| `spring-boot-test` | in | 7 / 20 | 13 | 0 | 17 / 24 | 0 / 0 |
| `spring-boot-test-autoconfigure` | in | 0 / 5 | 5 | 0 | 0 / 0 | 0 / 2 |
| `spring-boot-test-classic-modules` | out (fact), decided (a fact): Boot 4's bundle of the classic test modules, dependencies only. |  |  |  |  |  |
| `spring-boot-testcontainers` | in | 1 / 9 | 8 | 0 | 3 / 3 | 0 / 2 |
| `spring-boot-thymeleaf` | out (jvm), proposed: Thymeleaf, a Java template engine. |  |  |  |  |  |
| `spring-boot-tomcat` | out (jvm), proposed: An embedded server of the JVM; the port serves with dart:io. |  |  |  |  |  |
| `spring-boot-transaction` | in | 0 / 3 | 3 | 0 | 0 / 0 | 0 / 1 |
| `spring-boot-validation` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 1 |
| `spring-boot-web-server` | in | 19 / 23 | 4 | 0 | 72 / 141 | 23 / 45 |
| `spring-boot-web-server-test` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-webclient` | out (differs), proposed: WebClient, the reactive HTTP client; RestClient is the port's. |  |  |  |  |  |
| `spring-boot-webclient-test` | out (differs), proposed: WebClient, the reactive HTTP client; RestClient is the port's. |  |  |  |  |  |
| `spring-boot-webflux` | out (differs), proposed: The reactive web stack. |  |  |  |  |  |
| `spring-boot-webflux-test` | out (differs), proposed: The reactive web stack. |  |  |  |  |  |
| `spring-boot-webmvc` | in | 4 / 10 | 6 | 0 | 17 / 42 | 11 / 25 |
| `spring-boot-webmvc-test` | in | 1 / 4 | 3 | 0 | 4 / 4 | 0 / 2 |
| `spring-boot-webservices` | out (jvm), proposed: SOAP web services. |  |  |  |  |  |
| `spring-boot-webservices-test` | out (jvm), proposed: SOAP web services. |  |  |  |  |  |
| `spring-boot-websocket` | in | 0 / 0 | 0 | 0 | 0 / 0 | 0 / 0 |
| `spring-boot-webtestclient` | out (differs), proposed: WebTestClient, of the reactive stack. |  |  |  |  |  |
| `spring-boot-zipkin` | out (integration), proposed: Zipkin reporting. |  |  |  |  |  |

## spring-boot

### Gap `org.springframework.boot.SpringApplication$Augmented`, planned in unplanned: SpringApplication.from(main).with(...), running the main with extra configurations (development-time services). (1)

- `org.springframework.boot`: `SpringApplication.Augmented`

### Gap `org.springframework.boot.SpringApplication$Running`, planned in unplanned: SpringApplication.from(main).with(...), running the main with extra configurations (development-time services). (1)

- `org.springframework.boot`: `SpringApplication.Running`

### Gap `org.springframework.boot.SpringApplicationShutdownHandlers`, planned in unplanned: Shutdown handlers added to the application (SpringApplication.getShutdownHandlers()). (1)

- `org.springframework.boot`: `SpringApplicationShutdownHandlers`

### Gap `org.springframework.boot.bootstrap`, planned in unplanned: The bootstrap context (BootstrapRegistry, BootstrapRegistryInitializer), objects shared before the context exists; SpringFactories covers what starters add. (8)

- `org.springframework.boot.bootstrap`: `BootstrapContext`, `BootstrapContextClosedEvent`, `BootstrapRegistry`, `BootstrapRegistry.InstanceSupplier`, `BootstrapRegistry.Scope`, `BootstrapRegistryInitializer`, `ConfigurableBootstrapContext`, `DefaultBootstrapContext`

### Gap `org.springframework.boot.builder`, planned in unplanned: SpringApplicationBuilder and parent/child application contexts; SpringApplication's named parameters configure one application. (5)

- `org.springframework.boot.builder`: `ParentContextApplicationContextInitializer`, `ParentContextApplicationContextInitializer.ParentContextAvailableEvent`, `ParentContextCloserApplicationListener`, `ParentContextCloserApplicationListener.ContextCloserListener`, `SpringApplicationBuilder`

### Gap `org.springframework.boot.context.ApplicationPidFileWriter`, planned in unplanned: The PID file (spring.pid.*). (1)

- `org.springframework.boot.context`: `ApplicationPidFileWriter`

### Gap `org.springframework.boot.context.config.*`, planned in unplanned: Config data locations of one's own (ConfigDataLocationResolver, ConfigDataLoader and their contexts); the port knows resources:, file: and configtree:. (11)

- `org.springframework.boot.context.config`: `ConfigData`, `ConfigData.Option`, `ConfigData.Options`, `ConfigData.PropertySourceOptions`, `ConfigDataEnvironmentUpdateListener`, `ConfigDataLoader`, `ConfigDataLoaderContext`, `ConfigDataLocation`, `ConfigDataLocationResolver`, `ConfigDataLocationResolverContext`, `ConfigDataResource`

### Gap `org.springframework.boot.context.metrics.buffering.StartupTimeline*`, planned in roadmap/spring_boot_actuator.md: The startup timeline, read by the startup endpoint. (2)

- `org.springframework.boot.context.metrics.buffering`: `StartupTimeline`, `StartupTimeline.TimelineEvent`

### Gap `org.springframework.boot.context.properties.ConfigurationPropertiesBindHandlerAdvisor`, planned in unplanned: Wrapping the BindHandler of @ConfigurationProperties binding. (1)

- `org.springframework.boot.context.properties`: `ConfigurationPropertiesBindHandlerAdvisor`

### Gap `org.springframework.boot.context.properties.ConfigurationPropertiesBinding`, planned in unplanned: A qualifier for converters used only in property binding. (1)

- `org.springframework.boot.context.properties`: `ConfigurationPropertiesBinding`

### Gap `org.springframework.boot.context.properties.bind.ConstructorBinding`, planned in unplanned: Choosing one of several constructors for binding; spring_boot_dart's README says "Not implemented yet". (1)

- `org.springframework.boot.context.properties.bind`: `ConstructorBinding`

### Gap `org.springframework.boot.convert.Delimiter`, planned in unplanned: @Delimiter, the separator of a list property. (1)

- `org.springframework.boot.convert`: `Delimiter`

### Gap `org.springframework.boot.convert.DurationFormat`, planned in unplanned: @DurationFormat, a duration property's style. (1)

- `org.springframework.boot.convert`: `DurationFormat`

### Gap `org.springframework.boot.env.OriginTrackedMapPropertySource`, planned in roadmap/spring_boot_actuator.md: Properties with their origins, planned with the env endpoint. (1)

- `org.springframework.boot.env`: `OriginTrackedMapPropertySource`

### Gap `org.springframework.boot.info.ProcessInfo*`, planned in unplanned: The process info (management.info.process.enabled); the actuator starter's README lists it as absent. (5)

- `org.springframework.boot.info`: `ProcessInfo`, `ProcessInfo.MemoryInfo`, `ProcessInfo.MemoryInfo.GarbageCollectorInfo`, `ProcessInfo.MemoryInfo.MemoryUsageInfo`, `ProcessInfo.VirtualThreadsInfo`

### Gap `org.springframework.boot.info.SslInfo*`, planned in unplanned: The ssl info of SSL bundles (management.info.ssl.enabled). (6)

- `org.springframework.boot.info`: `SslInfo`, `SslInfo.BundleInfo`, `SslInfo.CertificateChainInfo`, `SslInfo.CertificateInfo`, `SslInfo.CertificateValidityInfo`, `SslInfo.CertificateValidityInfo.Status`

### Gap `org.springframework.boot.logging.LoggerConfiguration*`, planned in roadmap/spring_boot_actuator.md: Logger levels as the loggers endpoint reads and changes them. (3)

- `org.springframework.boot.logging`: `LoggerConfiguration`, `LoggerConfiguration.ConfigurationScope`, `LoggerConfiguration.LevelConfiguration`

### Gap `org.springframework.boot.logging.*StackTracePrinter`, planned in unplanned: Stack trace printers of structured logging (logging.structured.json.stacktrace.*). (2)

- `org.springframework.boot.logging`: `StackTracePrinter`, `StandardStackTracePrinter`

### Gap `org.springframework.boot.logging.structured`, planned in unplanned: Structured logging (ECS, GELF, Logstash JSON); the logging starter's README lists it as not supported. (15)

- `org.springframework.boot.logging.structured`: `CommonStructuredLogFormat`, `ContextPairs`, `ContextPairs.Joiner`, `ContextPairs.Pairs`, `ElasticCommonSchemaProperties`, `ElasticCommonSchemaProperties.Service`, `GraylogExtendedLogFormatProperties`, `GraylogExtendedLogFormatProperties.Service`, `JsonWriterStructuredLogFormatter`, `StructuredLogFormatter`, `StructuredLogFormatterFactory`, `StructuredLogFormatterFactory.CommonFormatterFactory`, `StructuredLogFormatterFactory.CommonFormatters`, `StructuredLoggingJsonMembersCustomizer`, `StructuredLoggingJsonMembersCustomizer.Builder`

### Gap `org.springframework.boot.origin`, planned in roadmap/spring_boot_actuator.md: Origins of property values (file and line), planned with the env endpoint ("each property with its origin"). (10)

- `org.springframework.boot.origin`: `Origin`, `OriginLookup`, `OriginProvider`, `OriginTrackedResource`, `OriginTrackedResource.OriginTrackedWritableResource`, `OriginTrackedValue`, `PropertySourceOrigin`, `SystemEnvironmentOrigin`, `TextResourceOrigin`, `TextResourceOrigin.Location`

### Gap `org.springframework.boot.ssl`, planned in roadmap/spring_boot_starter_web.md: SSL bundles (spring.ssl.bundle.*), with key stores; the server takes PEM file paths only. (15)

- `org.springframework.boot.ssl`: `DefaultSslBundleRegistry`, `NoSuchSslBundleException`, `SslBundle`, `SslBundleKey`, `SslBundleRegistry`, `SslBundles`, `SslManagerBundle`, `SslOptions`, `SslStoreBundle`
- `org.springframework.boot.ssl.jks`: `JksSslStoreBundle`, `JksSslStoreDetails`
- `org.springframework.boot.ssl.pem`: `PemContent`, `PemSslStore`, `PemSslStoreBundle`, `PemSslStoreDetails`

### Gap `org.springframework.boot.system.ApplicationPid`, planned in unplanned: The process id, for the PID file (spring.pid.*). (1)

- `org.springframework.boot.system`: `ApplicationPid`

### Found types with members missing (29)

- `org.springframework.boot.ResourceBanner`, 3 of 4: `getApplicationTitle`, `getBootVersion`, `getPropertyResolvers`
- `org.springframework.boot.SpringApplication`, 46 of 63: `BANNER_LOCATION_PROPERTY`, `BANNER_LOCATION_PROPERTY_VALUE`, `addBootstrapRegistryInitializer`, `addInitializers`, `addPrimarySources`, `afterRefresh`, `applyInitializers`, `bindToSpringApplication`, `configureEnvironment`, `configureProfiles`, `configurePropertySources`, `createApplicationContext`, `createBeanDefinitionLoader`, `from`, `getAllSources`, `getApplicationLog`, `getClassLoader`, `getEnvironmentPrefix`, `getMainApplicationClass`, `getShutdownHandlers`, `getSources`, `getWebApplicationType`, `isKeepAlive`, `load`, `logStartupInfo`, `logStartupProfileInfo`, `main`, `postProcessApplicationContext`, `refresh`, `registerLoggedException`, `setAddCommandLineProperties`, `setAddConversionService`, `setAllowBeanDefinitionOverriding`, `setAllowCircularReferences`, `setApplicationContextFactory`, `setBeanNameGenerator`, `setEnvironment`, `setEnvironmentPrefix`, `setHeadless`, `setKeepAlive`, `setLazyInitialization`, `setLogStartupInfo`, `setMainApplicationClass`, `setSources`, `setWebApplicationType`, `withHook`
- `org.springframework.boot.availability.AvailabilityChangeEvent`, 1 of 3: `getResolvableType`
- `org.springframework.boot.cloud.CloudPlatform`, 2 of 13: `AWS_ECS`, `isUsingForwardHeaders`
- `org.springframework.boot.context.config.ConfigDataLocationNotFoundException`, 2 of 3: `getOrigin`, `getReferenceDescription`
- `org.springframework.boot.context.config.ConfigDataResourceNotFoundException`, 4 of 5: `getOrigin`, `getReferenceDescription`, `getResource`, `throwIfDoesNotExist`
- `org.springframework.boot.context.config.InvalidConfigDataPropertyException`, 2 of 3: `getLocation`, `getReplacement`
- `org.springframework.boot.context.config.Profiles`, 6 of 6: `INCLUDE_PROFILES_PROPERTY_NAME`, `getAccepted`, `getActive`, `getDefault`, `isAccepted`, `iterator`
- `org.springframework.boot.context.event.ApplicationEnvironmentPreparedEvent`, 1 of 2: `getBootstrapContext`
- `org.springframework.boot.context.event.ApplicationStartingEvent`, 1 of 1: `getBootstrapContext`
- `org.springframework.boot.context.metrics.buffering.BufferingApplicationStartup`, 4 of 5: `addFilter`, `drainBufferedTimeline`, `getBufferedTimeline`, `startRecording`
- `org.springframework.boot.context.properties.ConfigurationProperties`, 1 of 4: `value`
- `org.springframework.boot.context.properties.ConfigurationPropertiesBean` (Dart `ConstructorBound`), 6 of 6: `asBindTarget`, `get`, `getAll`, `getAnnotation`, `getInstance`, `getName`
- `org.springframework.boot.context.properties.ConfigurationPropertiesBindException`, 2 of 2: `getAnnotation`, `getBeanType`
- `org.springframework.boot.context.properties.ConfigurationPropertiesBindingPostProcessor` (Dart `ConfigurationPropertiesBinder`), 5 of 6: `BEAN_NAME`, `afterPropertiesSet`, `getOrder`, `register`, `setApplicationContext`
- `org.springframework.boot.context.properties.bind.BindException` (Dart `ConfigurationPropertiesBindException`), 4 of 4: `getName`, `getOrigin`, `getProperty`, `getTarget`
- `org.springframework.boot.context.properties.bind.BindHandler`, 2 of 6: `DEFAULT`, `onCreate`
- `org.springframework.boot.context.properties.bind.Binder`, 1 of 3: `bindOrCreate`
- `org.springframework.boot.context.properties.bind.validation.BindValidationException` (Dart `ConfigurationPropertiesBindException`), 1 of 1: `getValidationErrors`
- `org.springframework.boot.context.properties.source.ConfigurationPropertyName`, 4 of 19: `compareTo`, `getLastElement`, `hasIndexedElement`, `subName`
- `org.springframework.boot.context.properties.source.ConfigurationPropertySources`, 4 of 5: `createPropertyResolver`, `from`, `get`, `isAttachedConfigurationPropertySource`
- `org.springframework.boot.context.properties.source.InvalidConfigurationPropertyNameException`, 1 of 3: `throwIfHasInvalidChars`
- `org.springframework.boot.convert.DurationStyle`, 7 of 8: `ISO8601`, `SIMPLE`, `detect`, `detectAndParse`, `matcher`, `matches`, `print`
- `org.springframework.boot.info.InfoProperties`, 1 of 4: `toPropertySource`
- `org.springframework.boot.logging.DeferredLog` (Dart `SpringLogHold`), 15 of 15: `debug`, `error`, `fatal`, `info`, `isDebugEnabled`, `isErrorEnabled`, `isFatalEnabled`, `isInfoEnabled`, `isTraceEnabled`, `isWarnEnabled`, `replay`, `replayTo`, `switchTo`, `trace`, `warn`
- `org.springframework.boot.logging.DeferredLogs`, 2 of 2: `getLog`, `switchOverAll`
- `org.springframework.boot.logging.LogLevel` (Dart `SpringLogLevel`), 3 of 8: `FATAL`, `WARN`, `log`
- `org.springframework.boot.logging.LoggingSystem`, 12 of 14: `EXPECT_CORRELATION_ID_PROPERTY`, `NONE`, `SYSTEM_PROPERTY`, `beforeInitialize`, `cleanUp`, `get`, `getLoggerConfiguration`, `getLoggerConfigurations`, `getShutdownHandler`, `getSupportedLogLevels`, `getSystemProperties`, `initialize`
- `org.springframework.boot.support.SpringApplicationJsonEnvironmentPostProcessor`, 1 of 6: `DEFAULT_ORDER`

### Property gaps (25)

- `logging.structured.ecs.service.environment` (String), planned in unplanned
- `logging.structured.ecs.service.name` (String), planned in unplanned
- `logging.structured.ecs.service.node-name` (String), planned in unplanned
- `logging.structured.ecs.service.version` (String), planned in unplanned
- `logging.structured.format.console` (String), planned in unplanned
- `logging.structured.format.file` (String), planned in unplanned
- `logging.structured.gelf.host` (String), planned in unplanned
- `logging.structured.gelf.service.version` (String), planned in unplanned
- `logging.structured.json.add` (Map<String,String>), planned in unplanned
- `logging.structured.json.context.include` (Boolean), planned in unplanned
- `logging.structured.json.context.prefix` (String), planned in unplanned
- `logging.structured.json.customizer` (Set<Class<? extends StructuredLoggingJsonMembersCustomizer<?>>>), planned in unplanned
- `logging.structured.json.exclude` (Set<String>), planned in unplanned
- `logging.structured.json.include` (Set<String>), planned in unplanned
- `logging.structured.json.rename` (Map<String,String>), planned in unplanned
- `logging.structured.json.stacktrace.include-common-frames` (Boolean), planned in unplanned
- `logging.structured.json.stacktrace.include-hashes` (Boolean), planned in unplanned
- `logging.structured.json.stacktrace.max-length` (Integer), planned in unplanned
- `logging.structured.json.stacktrace.max-throwable-depth` (Integer), planned in unplanned
- `logging.structured.json.stacktrace.printer` (String), planned in unplanned
- `logging.structured.json.stacktrace.root` (Root), planned in unplanned
- `spring.application.version` (String), planned in unplanned
- `spring.banner.charset` (java.nio.charset.Charset, default `UTF-8`), planned in unplanned
- `spring.pid.fail-on-write-error` (Boolean), planned in unplanned
- `spring.pid.file` (String), planned in unplanned

### Properties the port names otherwise (4)

- `logging.logback.rollingpolicy.clean-history-on-start`: `logging.logback.rollingpolicy` is `logging.file.rolling-policy` (decided (docs/configuration.md)): A neutral name; the port has no Logback.
- `logging.logback.rollingpolicy.max-file-size`: `logging.logback.rollingpolicy` is `logging.file.rolling-policy` (decided (docs/configuration.md)): A neutral name; the port has no Logback.
- `logging.logback.rollingpolicy.max-history`: `logging.logback.rollingpolicy` is `logging.file.rolling-policy` (decided (docs/configuration.md)): A neutral name; the port has no Logback.
- `logging.logback.rollingpolicy.total-size-cap`: `logging.logback.rollingpolicy` is `logging.file.rolling-policy` (decided (docs/configuration.md)): A neutral name; the port has no Logback.

### Defaults that differ (2)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.banner.location` | `classpath:banner.txt` | `resources:banner.txt` | There is no classpath:; locations are resources:, so the banner's default is resources:banner.txt. (decided (docs/configuration.md)) |
| `spring.main.register-shutdown-hook` | `true` | `false` | Off by default, because listening for signals keeps a Dart program alive. (decided (framework/core/spring_boot_dart/README.md)) |

### Left out

- **generator** (20)
  - `org.springframework.boot.AotInitializerNotFoundException` (1, proposed): Ahead-of-time processing on the JVM; the generator is the port's AOT.
  - `org.springframework.boot.ApplicationContextFactory` (1, proposed): Chooses the context class by web application type; the generated runApplication creates the context.
  - `org.springframework.boot.SpringApplication$AbandonedRunException` (1, proposed): Stops a run during ahead-of-time processing; the generator builds the application.
  - `org.springframework.boot.SpringApplicationAotProcessor` (1, proposed): Ahead-of-time processing on the JVM; the generator is the port's AOT.
  - `org.springframework.boot.SpringApplicationHook` (1, proposed): Captures a run for ahead-of-time processing and test tooling; the generator builds the application.
  - `org.springframework.boot.SpringBootConfiguration` (1, proposed): The application's configuration class; @SpringBootApplication marks main and the generator finds the application.
  - `org.springframework.boot.context.ConfigurationWarningsApplicationContextInitializer*` (4, proposed): Warns about a component scan of the default package; the generator checks the scan at build time.
  - `org.springframework.boot.context.TypeExcludeFilter` (1, proposed): Excludes types from component scanning at run time; the generator scans at build time and each test slice names its beans.
  - `org.springframework.boot.context.annotation.ImportCandidates` (1, proposed): Reads AutoConfiguration.imports from the class path; the generator finds the starters' modules at build time.
  - `org.springframework.boot.context.properties.ConfigurationPropertiesScan` (1, decided (docs/configuration.md)): Not needed; @ConfigurationProperties makes the class a bean, found by the generator.
  - `org.springframework.boot.context.properties.ConfigurationPropertiesSource` (1, proposed): A hint for the configuration processor; the generator writes the metadata.
  - `org.springframework.boot.context.properties.EnableConfigurationProperties` (1, decided (docs/configuration.md)): Not needed; @ConfigurationProperties makes the class a bean, found by the generator.
  - `org.springframework.boot.context.properties.NestedConfigurationProperty` (1, proposed): A hint for the configuration processor; the generator writes the metadata.
  - `org.springframework.boot.context.properties.bind.BindConstructorProvider` (1, proposed): Chooses the constructor to bind; the generator writes the constructor binding.
  - `org.springframework.boot.validation.beanvalidation.*` (2, proposed): Method validation post-processing and its exclude filters; the generator writes method validation into the proxies of @Validated beans.
  - `spring.main.sources` (1, proposed): The application's sources are the generated modules.
- **jvm** (75)
  - `org.springframework.boot.BeanDefinitionLoader$GroovyBeanDefinitionSource` (1, proposed): Groovy bean definitions.
  - `org.springframework.boot.SpringApplicationExtensionsKt` (1, proposed): Kotlin extensions.
  - `org.springframework.boot.admin` (2, proposed): The SpringApplication admin MBean, JMX.
  - `org.springframework.boot.context.FileEncodingApplicationListener` (1, proposed): Checks the JVM's file.encoding (spring.mandatory-file-encoding).
  - `org.springframework.boot.diagnostics.analyzer.NoSuchMethodFailureAnalyzer*` (2, proposed): Class path conflicts of the JVM.
  - `org.springframework.boot.logging.LoggingSystemPropert*` (2, proposed): System properties for Logback and Log4j 2 configuration files.
  - `org.springframework.boot.logging.java` (3, proposed): java.util.logging as a logging backend; the logging starter is its own backend.
  - `org.springframework.boot.logging.log4j2` (14, proposed): Log4j 2 as a logging backend; the logging starter is its own backend.
  - `org.springframework.boot.logging.logback` (11, proposed): Logback as a logging backend; the logging starter is its own backend.
  - `org.springframework.boot.system.*` (4, proposed): The jar's home, the JVM's temporary directory, Java versions and system properties.
  - `org.springframework.boot.thread.Threading` (1, proposed): Platform or virtual threads.
  - `org.springframework.boot.validation.MessageInterpolatorFactory` (1, proposed): Bean Validation's message interpolator (Hibernate Validator).
  - `org.springframework.boot.web.context.servlet` (3, proposed): Servlet application contexts; the port's server is not a servlet container.
  - `org.springframework.boot.web.servlet` (13, proposed): Servlet, filter and listener registration of a servlet container.
  - `org.springframework.boot.web.servlet.support` (3, proposed): War deployment and the servlet container's error page filter.
  - `logging.log4j2` (8, proposed): Log4j 2's own settings; the logging starter is its own backend.
  - `logging.register-shutdown-hook` (1, proposed): Flushes the logging backend when the JVM exits; Dart has no exit hooks.
  - `spring.beaninfo.ignore` (1, proposed): JavaBeans' BeanInfo classes.
  - `spring.jpa` (1, proposed): JPA, a Java API.
  - `spring.main.keep-alive` (1, proposed): Keeps the JVM alive when only virtual threads run.
  - `spring.mandatory-file-encoding` (1, proposed): The JVM's file.encoding.
- **differs** (71)
  - `org.springframework.boot.SpringApplicationRunListener` (1, proposed): A run listener SPI of spring.factories; the application's listeners of the SpringApplicationEvents (SpringApplication.addListeners) take its place.
  - `org.springframework.boot.SpringBootVersion` (1, proposed): The version is the top-level constant springBootVersion.
  - `org.springframework.boot.WebApplicationType*` (2, decided (docs/configuration.md)): One web stack; spring.main.web-application-type is a string that knows only none (no server).
  - `org.springframework.boot.ansi.*` (7, proposed): Boot's ANSI output API; the logging starter colours the console itself (%clr, spring.output.ansi.enabled).
  - `org.springframework.boot.ansi.AnsiPropertySource` (1, decided (framework/core/spring_boot_dart/README.md)): The ${AnsiColor.*} properties of banner.txt; Dart has no ANSI property source.
  - `org.springframework.boot.context.annotation.*Configurations` (2, proposed): Configuration classes for ApplicationContextRunner; it takes bean modules (withUserConfiguration, withAutoConfiguration).
  - `org.springframework.boot.context.config.InactiveConfigDataAccessException` (1, decided (docs/configuration.md)): A property read from an inactive document fails Boot's start; the port ignores documents that are not active.
  - `org.springframework.boot.context.properties.DeprecatedConfigurationProperty` (1, decided (framework/core/spring_boot_dart/README.md)): Deprecated properties; there are no deprecations before 1.0, an old key stops the start.
  - `org.springframework.boot.context.properties.bind.Bindable*` (3, proposed): Binder.bind takes the type as a type argument.
  - `org.springframework.boot.convert.ApplicationConversionService` (1, proposed): The port's DefaultConversionService holds Boot's converters (durations, data sizes).
  - `org.springframework.boot.convert.Period*` (3, decided (framework/core/spring_boot_dart/README.md)): java.time.Period; Dart's Duration has no calendar units.
  - `org.springframework.boot.diagnostics.AbstractFailureAnalyzer` (1, proposed): A base class typed by the cause; a FailureAnalyzer tests the error's type itself.
  - `org.springframework.boot.info.JavaInfo*` (4, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): The java info is dart (DartInfoContributor).
  - `org.springframework.boot.info.OsInfo` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): The os info holds Dart's values (OsInfoContributor).
  - `org.springframework.boot.json` (16, proposed): Boot's own JSON parser and writer; dart:convert and the ObjectMapper parse and write JSON.
  - `org.springframework.boot.support.EnvironmentPostProcessorsFactory` (1, decided (framework/core/spring_boot_dart/README.md)): Finds the environment post-processors in spring.factories; they are given to SpringApplication(environmentPostProcessors).
  - `org.springframework.boot.task.*` (8, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): Builders of thread pools; Dart has no threads.
  - `org.springframework.boot.web.context.reactive` (6, proposed): Reactive application contexts; the port has one web stack, in the style of Web MVC.
  - `org.springframework.boot.web.error` (7, decided (framework/starters/web/spring_boot_starter_web/README.md)): Error attributes and servlet error pages; errors are ProblemDetail, with no /error endpoint and no ErrorController.
  - `logging.config` (1, decided (framework/starters/core/spring_boot_starter_logging/README.md)): The logging starter is configured by the logging.* properties; no backend configuration file.
  - `logging.logback.rollingpolicy.file-name-pattern` (1, decided (framework/starters/core/spring_boot_starter_logging/README.md)): Rolling is by size only, into numbered files; the pattern (dates, %i, .gz) is ignored with a warning.
  - `spring.main.allow-circular-references` (1, decided (framework/core/spring_boot_dart/README.md)): A cycle is always an error (mark an injection point @Lazy or inject an ObjectProvider).
  - `spring.reactor` (1, proposed): Project Reactor, the reactive stack.
- **internal** (87)
  - `org.springframework.boot.SpringBootExceptionReporter` (1, proposed): Reports a failed start; SpringApplication reports it with its FailureAnalyzer beans.
  - `org.springframework.boot.context.ContextIdApplicationContextInitializer` (1, proposed): Sets the context id from spring.application.name; SpringApplication does it itself.
  - `org.springframework.boot.context.annotation.DeterminableImports` (1, proposed): Import caching of the test context framework.
  - `org.springframework.boot.context.config.ConfigDataEnvironmentPostProcessor` (1, proposed): Boot's loading of the config files; the port's ConfigDataEnvironment does it.
  - `org.springframework.boot.context.config.ConfigDataException` (1, proposed): The base of Boot's config data errors; the port reports ConfigDataLoadException and its not-found exceptions.
  - `org.springframework.boot.context.config.ConfigDataNotFoundAction` (1, proposed): spring.config.on-not-found is read by the port's ConfigDataEnvironment as text.
  - `org.springframework.boot.context.config.ConfigDataNotFoundException` (1, proposed): The base of Boot's not-found errors; the port has ConfigDataLocationNotFoundException and ConfigDataResourceNotFoundException.
  - `org.springframework.boot.context.config.ConfigTree*` (3, proposed): Boot's resolver and loader of configtree: locations; the port's ConfigDataEnvironment reads them.
  - `org.springframework.boot.context.config.Standard*` (3, proposed): Boot's resolver and loader of file locations; the port's ConfigDataEnvironment reads them.
  - `org.springframework.boot.context.config.UnsupportedConfigDataLocationException` (1, proposed): A location no resolver supports; the port's ConfigDataEnvironment fails the start with ConfigDataLoadException.
  - `org.springframework.boot.context.logging.LoggingApplicationListener` (1, proposed): Sets up the logging system; the logging starter's LoggingSystemInitializer does it.
  - `org.springframework.boot.context.properties.BoundConfigurationProperties` (1, proposed): Records what was bound, for the configprops endpoint.
  - `org.springframework.boot.context.properties.IncompatibleConfigurationException` (1, proposed): Boot's check of incompatible keys; the port's binder reports its own errors.
  - `org.springframework.boot.context.properties.PropertyMapper*` (8, proposed): Boot's helper that maps properties onto builders in its auto-configurations.
  - `org.springframework.boot.context.properties.bind.AggregateBinder*` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.BindContext` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.BindMethod` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.BoundPropertiesTrackingBindHandler` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.DataObjectPropertyName` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.IndexedElementsBinder*` (1, proposed): The binder's plumbing; the port's Binder does it.
  - `org.springframework.boot.context.properties.bind.*PlaceholdersResolver` (2, proposed): Placeholders resolved while binding; the port's environment resolves them.
  - `org.springframework.boot.context.properties.bind.UnboundConfigurationPropertiesException` (1, proposed): Keys left unbound; the port's binder reports them in ConfigurationPropertiesBindException.
  - `org.springframework.boot.context.properties.bind.handler.*` (3, proposed): Bind handlers that ignore errors or refuse unbound keys; @ConfigurationProperties(ignoreInvalidFields, ignoreUnknownFields) choose the port's.
  - `org.springframework.boot.context.properties.bind.validation.Validation*` (2, proposed): Validation while binding; the port's binder checks @Validated properties and reports in ConfigurationPropertiesBindException.
  - `org.springframework.boot.context.properties.source.ConfigurationProperty` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.ConfigurationPropertyCaching*` (2, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.ConfigurationPropertyNameAliases` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.ConfigurationPropertySource` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.ConfigurationPropertyState` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.InvalidConfigurationPropertyValueException` (1, proposed): Boot's errors of invalid and mutually exclusive values; the port's binder reports its own.
  - `org.springframework.boot.context.properties.source.IterableConfigurationPropertySource` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.MapConfigurationPropertySource` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.context.properties.source.MutuallyExclusiveConfigurationPropertiesException` (1, proposed): Boot's errors of invalid and mutually exclusive values; the port's binder reports its own.
  - `org.springframework.boot.context.properties.source.UnboundElementsSourceFilter` (1, proposed): The plumbing of relaxed binding; the port's ConfigurationPropertySources does it.
  - `org.springframework.boot.diagnostics.FailureAnalysisReporter` (1, proposed): Reports the analysis; SpringApplication logs it.
  - `org.springframework.boot.diagnostics.FailureAnalyzedException` (1, proposed): Marks an error already analyzed; SpringApplication keeps the reported errors itself.
  - `org.springframework.boot.diagnostics.LoggingFailureAnalysisReporter` (1, proposed): Reports the analysis; SpringApplication logs it.
  - `org.springframework.boot.diagnostics.analyzer.*` (2, proposed): Boot's built-in failure analyzers; the port has its own.
  - `org.springframework.boot.env.ConfigTreePropertySource*` (3, proposed): Config trees; the port's ConfigDataEnvironment reads configtree: locations.
  - `org.springframework.boot.env.DefaultPropertiesPropertySource` (1, proposed): The default properties' source; SpringApplication.setDefaultProperties adds them.
  - `org.springframework.boot.env.PropertySourceInfo` (1, proposed): Hints about a property source to the binder.
  - `org.springframework.boot.info.InfoProperties$Entry` (1, proposed): An entry of InfoProperties' iteration.
  - `org.springframework.boot.io.ApplicationResourceLoader*` (2, proposed): Boot's resource loader; the port's ResourceLoader reads resources: and file:.
  - `org.springframework.boot.logging.AbstractLoggingSystem*` (2, proposed): The base of Boot's logging backends; the logging starter's LoggingSystem is the one backend.
  - `org.springframework.boot.logging.CorrelationIdFormatter` (1, proposed): Formats the correlation id; the logging starter's pattern does it (logging.pattern.correlation).
  - `org.springframework.boot.logging.DeferredLogFactory` (1, proposed): Hands out deferred logs; the port's DeferredLogs and SpringLogHold do it.
  - `org.springframework.boot.logging.LogFile` (1, proposed): The log file of logging.file.*; the logging starter's file appender reads the keys.
  - `org.springframework.boot.logging.LoggerGroup*` (2, proposed): Logger groups; SpringApplication applies logging.group.* itself.
  - `org.springframework.boot.logging.LoggingInitializationContext` (1, proposed): The context of the logging backend's start.
  - `org.springframework.boot.logging.LoggingSystemFactory` (1, proposed): Chooses a logging backend; the logging starter's LoggingSystem is the one backend.
  - `org.springframework.boot.retry.RetryPolicySettings` (1, proposed): Boot's holder of retry settings for its properties; the port builds a RetryPolicy with RetryPolicyBuilder.
  - `org.springframework.boot.support.AnsiOutputApplicationListener` (1, proposed): Applies spring.output.ansi.enabled; the logging starter reads it.
  - `org.springframework.boot.support.EnvironmentPostProcessorApplicationListener` (1, proposed): Runs the environment post-processors; SpringApplication runs them itself.
  - `org.springframework.boot.support.RandomValuePropertySourceEnvironmentPostProcessor` (1, proposed): Adds random.*; the port adds its RandomValuePropertySource itself.
  - `org.springframework.boot.support.SystemEnvironmentPropertySourceEnvironmentPostProcessor*` (2, proposed): Replaces the system environment's property source; the port's environment reads the variables itself.
  - `org.springframework.boot.util` (9, proposed): Boot's reflection helpers (Instantiator, LambdaSafe); the generator writes typed calls.
- **integration** (1)
  - `org.springframework.boot.cloud.CloudFoundryVcapEnvironmentPostProcessor` (1, proposed): Cloud Foundry's VCAP_* variables as properties.

## spring-boot-actuator

### Gap `org.springframework.boot.actuate.audit`, planned in unplanned: Audit events and the auditevents endpoint. (8)

- `org.springframework.boot.actuate.audit`: `AuditEvent`, `AuditEventRepository`, `AuditEventsEndpoint`, `AuditEventsEndpoint.AuditEventsDescriptor`, `InMemoryAuditEventRepository`
- `org.springframework.boot.actuate.audit.listener`: `AbstractAuditListener`, `AuditApplicationEvent`, `AuditListener`

### Gap `org.springframework.boot.actuate.beans`, planned in roadmap/spring_boot_actuator.md: The beans endpoint. (4)

- `org.springframework.boot.actuate.beans`: `BeansEndpoint`, `BeansEndpoint.BeanDescriptor`, `BeansEndpoint.BeansDescriptor`, `BeansEndpoint.ContextBeansDescriptor`

### Gap `org.springframework.boot.actuate.context`, planned in unplanned: The shutdown endpoint (a write operation). (2)

- `org.springframework.boot.actuate.context`: `ShutdownEndpoint`, `ShutdownEndpoint.ShutdownDescriptor`

### Gap `org.springframework.boot.actuate.context.properties`, planned in unplanned: The configprops endpoint. (7)

- `org.springframework.boot.actuate.context.properties`: `ConfigurationPropertiesReportEndpoint`, `ConfigurationPropertiesReportEndpoint.ConfigurationPropertiesBeanDescriptor`, `ConfigurationPropertiesReportEndpoint.ConfigurationPropertiesDescriptor`, `ConfigurationPropertiesReportEndpoint.ContextConfigurationPropertiesDescriptor`, `ConfigurationPropertiesReportEndpointWebExtension`, `Jackson2BeanSerializer.GenericSerializerModifier`, `JacksonBeanSerializer.GenericSerializerModifier`

### Gap `org.springframework.boot.actuate.endpoint.EndpointFilter`, planned in unplanned: Endpoint filters of one's own (EndpointFilter, @FilteredEndpoint); exposure is include/exclude only. (1)

- `org.springframework.boot.actuate.endpoint`: `EndpointFilter`

### Gap `org.springframework.boot.actuate.endpoint.Producible`, planned in unplanned: Operations that produce several media types, chosen by the Accept header. (1)

- `org.springframework.boot.actuate.endpoint`: `Producible`

### Gap `org.springframework.boot.actuate.endpoint.annotation.DeleteOperation`, planned in unplanned: Write and delete operations; the endpoints have read operations only. (1)

- `org.springframework.boot.actuate.endpoint.annotation`: `DeleteOperation`

### Gap `org.springframework.boot.actuate.endpoint.annotation.EndpointConverter`, planned in unplanned: A qualifier for converters of operation parameters. (1)

- `org.springframework.boot.actuate.endpoint.annotation`: `EndpointConverter`

### Gap `org.springframework.boot.actuate.endpoint.annotation.FilteredEndpoint`, planned in unplanned: Endpoint filters of one's own (EndpointFilter, @FilteredEndpoint); exposure is include/exclude only. (1)

- `org.springframework.boot.actuate.endpoint.annotation`: `FilteredEndpoint`

### Gap `org.springframework.boot.actuate.endpoint.annotation.WriteOperation`, planned in unplanned: Write and delete operations; the endpoints have read operations only. (1)

- `org.springframework.boot.actuate.endpoint.annotation`: `WriteOperation`

### Gap `org.springframework.boot.actuate.endpoint.invoker.cache`, planned in unplanned: Caching of read operations' responses (management.endpoint.<id>.cache.time-to-live). (2)

- `org.springframework.boot.actuate.endpoint.invoker.cache`: `CachingOperationInvoker`, `CachingOperationInvokerAdvisor`

### Gap `org.springframework.boot.actuate.endpoint.web.WebServerNamespace`, planned in roadmap/spring_boot_actuator.md: The server or management namespace of a request, with a management port of its own. (1)

- `org.springframework.boot.actuate.endpoint.web`: `WebServerNamespace`

### Gap `org.springframework.boot.actuate.endpoint.web.annotation.WebEndpoint`, planned in unplanned: @WebEndpoint, an endpoint exposed over the web only. (1)

- `org.springframework.boot.actuate.endpoint.web.annotation`: `WebEndpoint`

### Gap `org.springframework.boot.actuate.env`, planned in roadmap/spring_boot_actuator.md: The env endpoint. (8)

- `org.springframework.boot.actuate.env`: `EnvironmentEndpoint`, `EnvironmentEndpoint.EnvironmentDescriptor`, `EnvironmentEndpoint.EnvironmentEntryDescriptor`, `EnvironmentEndpoint.PropertySourceDescriptor`, `EnvironmentEndpoint.PropertySourceEntryDescriptor`, `EnvironmentEndpoint.PropertySummaryDescriptor`, `EnvironmentEndpoint.PropertyValueDescriptor`, `EnvironmentEndpointWebExtension`

### Gap `org.springframework.boot.actuate.info.*InfoContributor`, planned in unplanned: Ready-made contributors of fixed values (MapInfoContributor, SimpleInfoContributor). (2)

- `org.springframework.boot.actuate.info`: `MapInfoContributor`, `SimpleInfoContributor`

### Gap `org.springframework.boot.actuate.info.ProcessInfoContributor`, planned in unplanned: The process info contributor. (1)

- `org.springframework.boot.actuate.info`: `ProcessInfoContributor`

### Gap `org.springframework.boot.actuate.info.SslInfoContributor`, planned in unplanned: The ssl info contributor, of SSL bundles. (1)

- `org.springframework.boot.actuate.info`: `SslInfoContributor`

### Gap `org.springframework.boot.actuate.logging`, planned in roadmap/spring_boot_actuator.md: The loggers and logfile endpoints. (6)

- `org.springframework.boot.actuate.logging`: `LogFileWebEndpoint`, `LoggersEndpoint`, `LoggersEndpoint.GroupLoggerLevelsDescriptor`, `LoggersEndpoint.LoggerLevelsDescriptor`, `LoggersEndpoint.LoggersDescriptor`, `LoggersEndpoint.SingleLoggerLevelsDescriptor`

### Gap `org.springframework.boot.actuate.sbom`, planned in unplanned: The sbom endpoint. (4)

- `org.springframework.boot.actuate.sbom`: `SbomEndpoint`, `SbomEndpointWebExtension`, `SbomProperties`, `SbomProperties.Sbom`

### Gap `org.springframework.boot.actuate.scheduling`, planned in unplanned: The scheduledtasks endpoint. (12)

- `org.springframework.boot.actuate.scheduling`: `ScheduledTasksEndpoint`, `ScheduledTasksEndpoint.CronTaskDescriptor`, `ScheduledTasksEndpoint.CustomTriggerTaskDescriptor`, `ScheduledTasksEndpoint.ExceptionInfo`, `ScheduledTasksEndpoint.FixedDelayTaskDescriptor`, `ScheduledTasksEndpoint.FixedRateTaskDescriptor`, `ScheduledTasksEndpoint.IntervalTaskDescriptor`, `ScheduledTasksEndpoint.LastExecution`, `ScheduledTasksEndpoint.NextExecution`, `ScheduledTasksEndpoint.RunnableDescriptor`, `ScheduledTasksEndpoint.ScheduledTasksDescriptor`, `ScheduledTasksEndpoint.TaskDescriptor`

### Gap `org.springframework.boot.actuate.security`, planned in unplanned: The audit listeners of authentication and authorization events. (4)

- `org.springframework.boot.actuate.security`: `AbstractAuthenticationAuditListener`, `AbstractAuthorizationAuditListener`, `AuthenticationAuditListener`, `AuthorizationAuditListener`

### Gap `org.springframework.boot.actuate.startup`, planned in roadmap/spring_boot_actuator.md: The startup endpoint. (2)

- `org.springframework.boot.actuate.startup`: `StartupEndpoint`, `StartupEndpoint.StartupDescriptor`

### Gap `org.springframework.boot.actuate.web.exchanges`, planned in unplanned: HTTP exchange recording and the httpexchanges endpoint. (13)

- `org.springframework.boot.actuate.web.exchanges`: `HttpExchange`, `HttpExchange.Principal`, `HttpExchange.Request`, `HttpExchange.Response`, `HttpExchange.Session`, `HttpExchange.Started`, `HttpExchangeRepository`, `HttpExchangesEndpoint`, `HttpExchangesEndpoint.HttpExchangesDescriptor`, `InMemoryHttpExchangeRepository`, `Include`, `RecordableHttpRequest`, `RecordableHttpResponse`

### Found types with members missing (19)

- `org.springframework.boot.actuate.endpoint.ApiVersion`, 1 of 4: `getProducedMimeType`
- `org.springframework.boot.actuate.endpoint.EndpointId`, 1 of 3: `fromPropertyValue`
- `org.springframework.boot.actuate.endpoint.ExposableEndpoint`, 1 of 3: `getEndpointId`
- `org.springframework.boot.actuate.endpoint.InvocationContext`, 2 of 3: `canResolve`, `resolveArgument`
- `org.springframework.boot.actuate.endpoint.OperationResponseBody`, 1 of 1: `of`
- `org.springframework.boot.actuate.endpoint.OperationType`, 2 of 3: `DELETE`, `WRITE`
- `org.springframework.boot.actuate.endpoint.Sanitizer` (Dart `SecretNames`), 1 of 1: `sanitize`
- `org.springframework.boot.actuate.endpoint.SanitizingFunction` (Dart `SecretNames`), 18 of 18: `apply`, `applyUnlessFiltered`, `filter`, `ifKeyContains`, `ifKeyEndsWith`, `ifKeyEquals`, `ifKeyMatches`, `ifKeyMatchesIgnoringCase`, `ifLikelyCredential`, `ifLikelySensitive`, `ifLikelySensitiveProperty`, `ifLikelyUri`, `ifMatches`, `ifValueMatches`, `ifValueStringMatches`, `ifVcapServices`, `of`, `sanitizeValue`
- `org.springframework.boot.actuate.endpoint.annotation.EndpointDiscoverer`, 7 of 8: `createEndpoint`, `createOperation`, `createOperationKey`, `getEndpointType`, `isEndpointTypeExposed`, `isExtensionTypeExposed`, `isInvocable`
- `org.springframework.boot.actuate.endpoint.annotation.ReadOperation`, 1 of 2: `producesFrom`
- `org.springframework.boot.actuate.endpoint.invoke.MissingParametersException`, 1 of 1: `getMissingParameters`
- `org.springframework.boot.actuate.endpoint.invoke.OperationParameter`, 1 of 4: `getAnnotation`
- `org.springframework.boot.actuate.endpoint.web.EndpointLinksResolver` (Dart `WebEndpointHandlerMapping`), 1 of 1: `resolveLinks`
- `org.springframework.boot.actuate.endpoint.web.WebEndpointResponse`, 7 of 10: `STATUS_BAD_REQUEST`, `STATUS_INTERNAL_SERVER_ERROR`, `STATUS_NOT_FOUND`, `STATUS_NO_CONTENT`, `STATUS_OK`, `STATUS_SERVICE_UNAVAILABLE`, `STATUS_TOO_MANY_REQUESTS`
- `org.springframework.boot.actuate.endpoint.web.annotation.WebEndpointDiscoverer` (Dart `EndpointDiscoverer`), 3 of 3: `createEndpoint`, `createOperation`, `createOperationKey`
- `org.springframework.boot.actuate.info.BuildInfoContributor`, 2 of 3: `postProcessContent`, `toSimplePropertySource`
- `org.springframework.boot.actuate.info.GitInfoContributor`, 2 of 3: `postProcessContent`, `toSimplePropertySource`
- `org.springframework.boot.actuate.web.mappings.MappingDescriptionProvider` (Dart `MappingDescriptions`), 1 of 2: `getMappingName`
- `org.springframework.boot.actuate.web.mappings.MappingsEndpoint` (Dart `MappingDescriptions`), 1 of 1: `mappings`

### Property gaps (26)

- `management.endpoint.auditevents.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.auditevents.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.beans.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.beans.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.configprops.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.configprops.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.env.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.env.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.httpexchanges.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.httpexchanges.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.info.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.logfile.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.logfile.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.loggers.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.loggers.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.mappings.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.sbom.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.sbom.additional` (Map<String,SbomProperties$Sbom>), planned in unplanned
- `management.endpoint.sbom.application.location` (String), planned in unplanned
- `management.endpoint.sbom.application.media-type` (MimeType), planned in unplanned
- `management.endpoint.sbom.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.scheduledtasks.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.scheduledtasks.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.endpoint.shutdown.access` (Access, default `none`), planned in unplanned
- `management.endpoint.startup.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.startup.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md

### Left out

- **internal** (34)
  - `org.springframework.boot.actuate.endpoint.AbstractExposableEndpoint` (1, proposed): The plumbing of Boot's endpoint infrastructure; the port's EndpointDiscoverer and the actuator starter's web layer do it.
  - `org.springframework.boot.actuate.endpoint.EndpointAccessResolver` (1, proposed): The plumbing of Boot's endpoint infrastructure; the port's EndpointDiscoverer and the actuator starter's web layer do it.
  - `org.springframework.boot.actuate.endpoint.EndpointsSupplier` (1, proposed): The plumbing of Boot's endpoint infrastructure; the port's EndpointDiscoverer and the actuator starter's web layer do it.
  - `org.springframework.boot.actuate.endpoint.*OperationArgumentResolver` (2, proposed): The plumbing of Boot's endpoint infrastructure; the port's EndpointDiscoverer and the actuator starter's web layer do it.
  - `org.springframework.boot.actuate.endpoint.OperationFilter` (1, proposed): The plumbing of Boot's endpoint infrastructure; the port's EndpointDiscoverer and the actuator starter's web layer do it.
  - `org.springframework.boot.actuate.endpoint.annotation.*Discovered*` (4, proposed): The plumbing of Boot's endpoint discovery; the port's EndpointDiscoverer does it.
  - `org.springframework.boot.actuate.endpoint.annotation.DiscovererEndpointFilter` (1, proposed): The plumbing of Boot's endpoint discovery; the port's EndpointDiscoverer does it.
  - `org.springframework.boot.actuate.endpoint.annotation.EndpointDiscoverer$OperationKey` (1, proposed): The plumbing of Boot's endpoint discovery; the port's EndpointDiscoverer does it.
  - `org.springframework.boot.actuate.endpoint.annotation.EndpointExtension` (1, proposed): The meta-annotation of endpoint extensions; the port has @EndpointWebExtension.
  - `org.springframework.boot.actuate.endpoint.invoke.OperationInvoker*` (2, proposed): Operation invocation and parameter mapping; the port's EndpointDiscoverer and web layer invoke the operations.
  - `org.springframework.boot.actuate.endpoint.invoke.OperationParameters` (1, proposed): Operation invocation and parameter mapping; the port's EndpointDiscoverer and web layer invoke the operations.
  - `org.springframework.boot.actuate.endpoint.invoke.Parameter*` (2, proposed): Operation invocation and parameter mapping; the port's EndpointDiscoverer and web layer invoke the operations.
  - `org.springframework.boot.actuate.endpoint.invoke.convert` (2, proposed): Parameter conversion of operations; the port's web layer converts the parameters.
  - `org.springframework.boot.actuate.endpoint.web.AdditionalPathsMapper` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.EndpointMapping` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.EndpointMediaTypes` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.Link` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.PathMapp*` (3, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.WebEndpointHttpMethod` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.WebEndpointsSupplier` (1, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.endpoint.web.WebOperation*` (4, proposed): Paths, media types, links and request predicates of Boot's web endpoints; the actuator starter's web layer does it.
  - `org.springframework.boot.actuate.info.InfoPropertiesInfoContributor` (1, proposed): The base of the build and git contributors; the port's BuildInfoContributor and GitInfoContributor.
- **differs** (8)
  - `org.springframework.boot.actuate.endpoint.SanitizableData` (1, proposed): Values masked by name with the family's one rule (SecretNames); no sanitizing functions of one's own.
  - `org.springframework.boot.actuate.endpoint.jackson.EndpointJsonMapper` (1, proposed): A JSON mapper of the endpoints' own; the endpoints' descriptors write their JSON themselves.
  - `org.springframework.boot.actuate.management.ThreadDumpEndpoint*` (2, proposed): A thread dump; Dart has no threads, and the port's isolates endpoint (no Spring counterpart) shows the isolates.
  - `org.springframework.boot.actuate.web.mappings.HandlerMethodDescription` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): A handler's description in the mappings endpoint; the port describes a method by its Dart signature.
  - `management.endpoint.threaddump` (2, proposed): A thread dump; Dart has no threads, and the port's isolates endpoint shows the isolates.
  - `management.endpoints.migrate-legacy-ids` (1, proposed): No legacy endpoint ids to migrate; no deprecations before 1.0.
- **generator** (2)
  - `org.springframework.boot.actuate.endpoint.invoke.reflect` (2, proposed): Reflective operation invokers; the generator writes the calls.
- **jvm** (19)
  - `org.springframework.boot.actuate.endpoint.jmx` (13, proposed): Endpoints over JMX.
  - `org.springframework.boot.actuate.management.HeapDumpWebEndpoint*` (4, proposed): A heap dump of the JVM.
  - `management.endpoint.heapdump` (2, proposed): A heap dump of the JVM.

## spring-boot-actuator-autoconfigure

### Gap `org.springframework.boot.actuate.autoconfigure.condition`, planned in roadmap/spring_boot_actuator.md: The conditions endpoint. (5)

- `org.springframework.boot.actuate.autoconfigure.condition`: `ConditionsReportEndpoint`, `ConditionsReportEndpoint.ConditionsDescriptor`, `ConditionsReportEndpoint.ContextConditionsDescriptor`, `ConditionsReportEndpoint.MessageAndConditionDescriptor`, `ConditionsReportEndpoint.MessageAndConditionsDescriptor`

### Gap `org.springframework.boot.actuate.autoconfigure.context.properties`, planned in unplanned: The configprops endpoint. (1)

- `org.springframework.boot.actuate.autoconfigure.context.properties`: `ConfigurationPropertiesReportEndpointProperties`

### Gap `org.springframework.boot.actuate.autoconfigure.endpoint.condition.ConditionalOnAvailableEndpoint`, planned in unplanned: @ConditionalOnAvailableEndpoint: a bean only when its endpoint is enabled and exposed. (1)

- `org.springframework.boot.actuate.autoconfigure.endpoint.condition`: `ConditionalOnAvailableEndpoint`

### Gap `org.springframework.boot.actuate.autoconfigure.endpoint.web.CorsEndpointProperties`, planned in unplanned: CORS of the endpoints (management.endpoints.web.cors.*); the actuator starter's README says there are none. (1)

- `org.springframework.boot.actuate.autoconfigure.endpoint.web`: `CorsEndpointProperties`

### Gap `org.springframework.boot.actuate.autoconfigure.env`, planned in roadmap/spring_boot_actuator.md: The env endpoint. (1)

- `org.springframework.boot.actuate.autoconfigure.env`: `EnvironmentEndpointProperties`

### Gap `org.springframework.boot.actuate.autoconfigure.logging`, planned in roadmap/spring_boot_actuator.md: The logfile endpoint. (1)

- `org.springframework.boot.actuate.autoconfigure.logging`: `LogFileWebEndpointProperties`

### Gap `org.springframework.boot.actuate.autoconfigure.web`, planned in roadmap/spring_boot_actuator.md: A management context of its own ("management.server.port (a port of their own) later"). (2)

- `org.springframework.boot.actuate.autoconfigure.web`: `ManagementContextConfiguration`, `ManagementContextType`

### Gap `org.springframework.boot.actuate.autoconfigure.web.exchanges`, planned in unplanned: HTTP exchange recording and the httpexchanges endpoint. (2)

- `org.springframework.boot.actuate.autoconfigure.web.exchanges`: `HttpExchangesProperties`, `HttpExchangesProperties.Recording`

### Gap `org.springframework.boot.actuate.autoconfigure.web.server`, planned in roadmap/spring_boot_actuator.md: The management server on a port of its own (management.server.*). (6)

- `org.springframework.boot.actuate.autoconfigure.web.server`: `AccessLogCustomizer`, `ConditionalOnManagementPort`, `ManagementContextFactory`, `ManagementPortType`, `ManagementServerProperties`, `ManagementWebServerFactoryCustomizer`

### Found types with members missing (1)

- `org.springframework.boot.actuate.autoconfigure.info.ConditionalOnEnabledInfoContributor`, 2 of 2: `fallback`, `value`

### Property gaps (44)

- `management.auditevents.enabled` (Boolean, default `true`), planned in unplanned
- `management.endpoint.conditions.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.conditions.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.configprops.roles` (Set<String>), planned in unplanned
- `management.endpoint.configprops.show-values` (Show, default `never`), planned in unplanned
- `management.endpoint.env.roles` (Set<String>), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.env.show-values` (Show, default `never`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.logfile.external-file` (File), planned in roadmap/spring_boot_actuator.md
- `management.endpoints.web.cors.allow-credentials` (Boolean), planned in unplanned
- `management.endpoints.web.cors.allowed-headers` (List<String>), planned in unplanned
- `management.endpoints.web.cors.allowed-methods` (List<String>), planned in unplanned
- `management.endpoints.web.cors.allowed-origin-patterns` (List<String>), planned in unplanned
- `management.endpoints.web.cors.allowed-origins` (List<String>), planned in unplanned
- `management.endpoints.web.cors.exposed-headers` (List<String>), planned in unplanned
- `management.endpoints.web.cors.max-age` (Duration, default `1800s`), planned in unplanned
- `management.httpexchanges.recording.enabled` (Boolean, default `true`), planned in unplanned
- `management.httpexchanges.recording.include` (Set<Include>, default `[time-taken, request-headers, response-headers]`), planned in unplanned
- `management.info.process.enabled` (Boolean, default `false`), planned in unplanned
- `management.info.ssl.enabled` (Boolean, default `false`), planned in unplanned
- `management.server.add-application-context-header` (Boolean, default `false`), planned in roadmap/spring_boot_actuator.md
- `management.server.address` (InetAddress), planned in roadmap/spring_boot_actuator.md
- `management.server.base-path` (String, default ``), planned in roadmap/spring_boot_actuator.md
- `management.server.port` (Integer), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.bundle` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.certificate` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.certificate-private-key` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.ciphers` (String[]), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.client-auth` (Ssl$ClientAuth), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.enabled` (Boolean, default `true`), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.enabled-protocols` (String[]), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-alias` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-password` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-store` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-store-password` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-store-provider` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.key-store-type` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.protocol` (String, default `TLS`), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.server-name-bundles` (List<Ssl$ServerNameSslBundle>), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-certificate` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-certificate-private-key` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-store` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-store-password` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-store-provider` (String), planned in roadmap/spring_boot_actuator.md
- `management.server.ssl.trust-store-type` (String), planned in roadmap/spring_boot_actuator.md

### Properties the port names otherwise (1)

- `management.info.java.enabled`: `management.info.java` is `management.info.dart` (decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): The java info is dart.

### Defaults that differ (1)

| Property | Spring | Port | Why |
|---|---|---|---|
| `management.endpoints.web.exposure.include` | `[health]` | `[]` | **unexplained** |

### Auto-configurations (24), compared by their beans and properties

`AuditAutoConfiguration`, `AuditEventsEndpointAutoConfiguration`, `BeansEndpointAutoConfiguration`, `ConditionsReportEndpointAutoConfiguration`, `ShutdownEndpointAutoConfiguration`, `ConfigurationPropertiesReportEndpointAutoConfiguration`, `EndpointAutoConfiguration`, `Jackson2EndpointAutoConfiguration`, `JacksonEndpointAutoConfiguration`, `JmxEndpointAutoConfiguration`, `WebEndpointAutoConfiguration`, `EnvironmentEndpointAutoConfiguration`, `InfoContributorAutoConfiguration`, `InfoEndpointAutoConfiguration`, `LogFileWebEndpointAutoConfiguration`, `LoggersEndpointAutoConfiguration`, `HeapDumpWebEndpointAutoConfiguration`, `ThreadDumpEndpointAutoConfiguration`, `SbomEndpointAutoConfiguration`, `ScheduledTasksEndpointAutoConfiguration`, `StartupEndpointAutoConfiguration`, `HttpExchangesEndpointAutoConfiguration`, `MappingsEndpointAutoConfiguration`, `ManagementContextAutoConfiguration`

### Left out

- **internal** (5)
  - `org.springframework.boot.actuate.autoconfigure.OnEndpointElementCondition` (1, proposed): The base of the conditions on management.<group>.<id>.enabled; the port has ConditionalOnEnabledHealthIndicator and ConditionalOnEnabledInfoContributor.
  - `org.springframework.boot.actuate.autoconfigure.endpoint.PropertiesEndpointAccessResolver` (1, proposed): Resolves management.endpoint.<id>.access; the actuator starter reads the keys itself.
  - `org.springframework.boot.actuate.autoconfigure.endpoint.condition.EndpointExposureOutcomeContributor` (1, proposed): Contributes to the exposure outcome of @ConditionalOnAvailableEndpoint.
  - `org.springframework.boot.actuate.autoconfigure.endpoint.expose.EndpointExposure` (1, proposed): The technologies an endpoint is exposed over (web, JMX); the port exposes over the web only.
  - `org.springframework.boot.actuate.autoconfigure.info.InfoContributorFallback` (1, proposed): Boot's fallback of the info contributors' enablement; the port's InfoContributorDefaults.
- **jvm** (8)
  - `org.springframework.boot.actuate.autoconfigure.endpoint.jmx` (3, proposed): Endpoints over JMX.
  - `management.endpoints.jmx` (5, proposed): JMX, a Java platform API.
- **differs** (2)
  - `info` (1, proposed): The info.* properties are read from the environment by EnvironmentInfoContributor, not declared in the metadata.
  - `management.endpoints.jackson` (1, proposed): A JSON mapper of the endpoints' own; the endpoints' descriptors write their JSON themselves.
- **integration** (12)
  - `management.cloudfoundry` (2, proposed): Cloud Foundry's actuator.
  - `management.logging.export` (1, proposed): Log export through OpenTelemetry's Java SDK.
  - `management.*.metrics.export` (9, proposed): Exporting metrics to a monitoring system the port has no client for.

## spring-boot-autoconfigure

### Gap `org.springframework.boot.autoconfigure.condition.ConditionalOn*WebApplication*`, planned in roadmap/spring_boot_starter_web.md: @ConditionalOnWebApplication and @ConditionalOnNotWebApplication. (3)

- `org.springframework.boot.autoconfigure.condition`: `ConditionalOnNotWebApplication`, `ConditionalOnWebApplication`, `ConditionalOnWebApplication.Type`

### Gap `org.springframework.boot.autoconfigure.context.ResourceBasedMessageSourceConfigurer`, planned in unplanned: Customizing the auto-configured message source. (1)

- `org.springframework.boot.autoconfigure.context`: `ResourceBasedMessageSourceConfigurer`

### Gap `org.springframework.boot.autoconfigure.ssl`, planned in roadmap/spring_boot_starter_web.md: SSL bundles (spring.ssl.bundle.*), with key stores. (13)

- `org.springframework.boot.autoconfigure.ssl`: `JksSslBundleProperties`, `JksSslBundleProperties.Store`, `PemSslBundleProperties`, `PemSslBundleProperties.Store`, `PropertiesSslBundle`, `SslBundleProperties`, `SslBundleProperties.Key`, `SslBundleProperties.Options`, `SslBundleRegistrar`, `SslProperties`, `SslProperties.Bundles`, `SslProperties.Bundles.Watch`, `SslProperties.Bundles.Watch.File`

### Gap `org.springframework.boot.autoconfigure.template`, planned in roadmap/spring_boot_starter_web.md: View templates; the web roadmap leaves views "to investigate". (5)

- `org.springframework.boot.autoconfigure.template`: `PathBasedTemplateAvailabilityProvider`, `PathBasedTemplateAvailabilityProvider.TemplateAvailabilityProperties`, `TemplateAvailabilityProvider`, `TemplateAvailabilityProviders`, `TemplateLocation`

### Gap `org.springframework.boot.autoconfigure.web.ConditionalOnEnabledResourceChain`, planned in roadmap/spring_boot_starter_web.md: The resource chain beyond precompressed files. (1)

- `org.springframework.boot.autoconfigure.web`: `ConditionalOnEnabledResourceChain`

### Gap `org.springframework.boot.autoconfigure.web.WebProperties$LocaleResolver`, planned in unplanned: The locale of a request (spring.web.locale, spring.web.locale-resolver). (1)

- `org.springframework.boot.autoconfigure.web`: `WebProperties.LocaleResolver`

### Gap `org.springframework.boot.autoconfigure.web.WebProperties$Resources$Chain$Strategy*`, planned in roadmap/spring_boot_starter_web.md: The resource chain's version strategies. (3)

- `org.springframework.boot.autoconfigure.web`: `WebProperties.Resources.Chain.Strategy`, `WebProperties.Resources.Chain.Strategy.Content`, `WebProperties.Resources.Chain.Strategy.Fixed`

### Gap `org.springframework.boot.autoconfigure.web.format`, planned in unplanned: Date and time formats of web parameters (spring.mvc.format.*). (2)

- `org.springframework.boot.autoconfigure.web.format`: `DateTimeFormatters`, `WebConversionService`

### Found types with members missing (15)

- `org.springframework.boot.autoconfigure.SpringBootApplication`, 4 of 6: `nameGenerator`, `proxyBeanMethods`, `scanBasePackageClasses`, `scanBasePackages`
- `org.springframework.boot.autoconfigure.cache.CacheType`, 7 of 10: `CACHE2K`, `CAFFEINE`, `COUCHBASE`, `HAZELCAST`, `INFINISPAN`, `JCACHE`, `REDIS`
- `org.springframework.boot.autoconfigure.condition.ConditionEvaluationReport`, 10 of 10: `find`, `get`, `getConditionAndOutcomesBySource`, `getDelta`, `getExclusions`, `getParent`, `getUnconditionalClasses`, `recordConditionEvaluation`, `recordEvaluationCandidates`, `recordExclusions`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnBean`, 3 of 6: `annotation`, `parameterizedContainer`, `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnBooleanProperty`, 1 of 5: `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnCloudPlatform`, 1 of 1: `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnExpression`, 1 of 1: `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean`, 4 of 8: `annotation`, `ignoredType`, `parameterizedContainer`, `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnProperty`, 1 of 5: `value`
- `org.springframework.boot.autoconfigure.condition.ConditionalOnSingleCandidate`, 2 of 3: `search`, `value`
- `org.springframework.boot.autoconfigure.context.MessageSourceAutoConfiguration$ResourceBundleCondition` (Dart `MessagesBundleCondition`), 1 of 1: `getMatchOutcome`
- `org.springframework.boot.autoconfigure.web.WebProperties$Resources` (Dart `WebResourcesSettings`), 1 of 7: `hasBeenCustomized`
- `org.springframework.boot.autoconfigure.web.WebProperties$Resources$Cache` (Dart `Cache`), 5 of 5: `getCachecontrol`, `getPeriod`, `isUseLastModified`, `setPeriod`, `setUseLastModified`
- `org.springframework.boot.autoconfigure.web.WebProperties$Resources$Cache$Cachecontrol` (Dart `WebResourcesCacheControlSettings`), 1 of 23: `toHttpCacheControl`
- `org.springframework.boot.autoconfigure.web.WebProperties$Resources$Chain` (Dart `WebResourcesChainSettings`), 5 of 7: `getEnabled`, `getStrategy`, `isCache`, `setCache`, `setEnabled`

### Property gaps (12)

- `spring.ssl.bundle.jks` (Map<String,JksSslBundleProperties>), planned in roadmap/spring_boot_starter_web.md
- `spring.ssl.bundle.pem` (Map<String,PemSslBundleProperties>), planned in roadmap/spring_boot_starter_web.md
- `spring.ssl.bundle.watch.file.quiet-period` (Duration, default `10s`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.locale` (Locale), planned in unplanned
- `spring.web.locale-resolver` (WebProperties$LocaleResolver, default `accept-header`), planned in unplanned
- `spring.web.resources.chain.cache` (Boolean, default `true`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.enabled` (Boolean), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.strategy.content.enabled` (Boolean, default `false`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.strategy.content.paths` (String[], default `[/**]`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.strategy.fixed.enabled` (Boolean, default `false`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.strategy.fixed.paths` (String[], default `[/**]`), planned in roadmap/spring_boot_starter_web.md
- `spring.web.resources.chain.strategy.fixed.version` (String), planned in roadmap/spring_boot_starter_web.md

### Defaults that differ (3)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.info.build.location` | `classpath:META-INF/build-info.properties` | `resources:build-info.properties` | build-info.properties is read from resources:, which the build writes. (decided (framework/starters/ops/spring_boot_starter_actuator/README.md)) |
| `spring.info.git.location` | `classpath:git.properties` | `resources:git.properties` | git.properties is read from resources:, which the build writes. (decided (framework/starters/ops/spring_boot_starter_actuator/README.md)) |
| `spring.web.resources.static-locations` | `[classpath:/META-INF/resources/, classpath:/resources/, classpath:/static/, classpath:/public/]` | `[resources:static/, resources:public/]` | Locations are resources: (a folder, not the root of lib/resources/, which holds the configuration) and file:. (decided (framework/starters/web/spring_boot_starter_web/README.md)) |

### Auto-configurations (12), compared by their beans and properties

`SpringApplicationAdminJmxAutoConfiguration`, `AopAutoConfiguration`, `ApplicationAvailabilityAutoConfiguration`, `ConfigurationPropertiesAutoConfiguration`, `LifecycleAutoConfiguration`, `MessageSourceAutoConfiguration`, `PropertyPlaceholderAutoConfiguration`, `ProjectInfoAutoConfiguration`, `JmxAutoConfiguration`, `SslAutoConfiguration`, `TaskExecutionAutoConfiguration`, `TaskSchedulingAutoConfiguration`

### Left out

- **internal** (14)
  - `org.springframework.boot.autoconfigure.AbstractDependsOnBeanFactoryPostProcessor` (1, proposed): Adds depends-on to beans of a type in Boot's auto-configurations.
  - `org.springframework.boot.autoconfigure.condition.OnPropertyListCondition` (1, proposed): A base of Boot's list-property conditions.
  - `org.springframework.boot.autoconfigure.condition.ResourceCondition` (1, proposed): A base of Boot's resource conditions; the port has ConditionalOnResource.
  - `org.springframework.boot.autoconfigure.context.MessageSourceProperties` (1, proposed): spring.messages.* is bound by spring_boot_dart's own properties class; the keys are compared.
  - `org.springframework.boot.autoconfigure.logging.ConditionEvaluationReport*` (2, proposed): Logs the condition evaluation report; SpringApplication logs it in debug mode.
  - `org.springframework.boot.autoconfigure.service.connection.ConnectionDetailsFactor*` (3, proposed): Connection details factories of Docker Compose and Testcontainers; the test starter's @ServiceConnection containers give their properties directly.
  - `org.springframework.boot.autoconfigure.service.connection.ConnectionDetailsNotFoundException` (1, proposed): Connection details factories of Docker Compose and Testcontainers; the test starter's @ServiceConnection containers give their properties directly.
  - `org.springframework.boot.autoconfigure.task.DefaultTaskSchedulerConfiguration` (1, proposed): The default TaskScheduler bean; the scheduling starter declares its own.
  - `org.springframework.boot.autoconfigure.task.TaskSchedulingProperties` (1, proposed): spring.task.scheduling.* is bound by the scheduling starter's own properties class; the keys are compared.
  - `org.springframework.boot.autoconfigure.task.TaskSchedulingProperties$Shutdown` (1, proposed): The holder of spring.task.scheduling.shutdown.*; the keys are compared on their own.
  - `org.springframework.boot.autoconfigure.web.WebProperties` (1, proposed): spring.web.* is bound by the web starter's own settings classes; the keys are compared.
- **generator** (16)
  - `org.springframework.boot.autoconfigure.AutoConfigurationExcludeFilter` (1, proposed): Import, filtering and packages of auto-configuration classes; the generator discovers the starters' modules and the scanned packages at build time.
  - `org.springframework.boot.autoconfigure.AutoConfigurationImport*` (5, proposed): Import, filtering and packages of auto-configuration classes; the generator discovers the starters' modules and the scanned packages at build time.
  - `org.springframework.boot.autoconfigure.AutoConfigurationMetadata` (1, proposed): Import, filtering and packages of auto-configuration classes; the generator discovers the starters' modules and the scanned packages at build time.
  - `org.springframework.boot.autoconfigure.AutoConfigurationPackage*` (2, proposed): Import, filtering and packages of auto-configuration classes; the generator discovers the starters' modules and the scanned packages at build time.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnClass` (1, proposed): The class path; the generator knows the packages of the build, so a starter's module is in the build or not.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnMissingClass` (1, proposed): The class path; the generator knows the packages of the build, so a starter's module is in the build or not.
  - `org.springframework.boot.autoconfigure.condition.FilteringSpringBootCondition*` (1, proposed): Class path filtering of auto-configurations; the generator does it at build time.
  - `org.springframework.boot.autoconfigure.data.AbstractRepositoryConfigurationSourceSupport` (1, proposed): Repository scanning; the generator writes the repositories.
  - `org.springframework.boot.autoconfigure.web.WebResourcesRuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
  - `spring.aop` (2, decided (docs/configuration.md)): AspectJ auto-proxying and JDK or class proxies; the generator writes the proxies.
- **differs** (54)
  - `org.springframework.boot.autoconfigure.AutoConfigurations` (1, decided (framework/starters/core/spring_boot_starter_test/README.md)): Sorts auto-configuration classes for tests; ApplicationContextRunner.withAutoConfiguration sorts the modules the same way.
  - `org.springframework.boot.autoconfigure.AutoConfigureAfter` (1, decided (framework/core/spring_boot_dart/README.md)): before, after and order are fields of @AutoConfigurationModule; a module is the unit.
  - `org.springframework.boot.autoconfigure.AutoConfigureBefore` (1, decided (framework/core/spring_boot_dart/README.md)): before, after and order are fields of @AutoConfigurationModule; a module is the unit.
  - `org.springframework.boot.autoconfigure.AutoConfigureOrder` (1, decided (framework/core/spring_boot_dart/README.md)): before, after and order are fields of @AutoConfigurationModule; a module is the unit.
  - `org.springframework.boot.autoconfigure.condition.*Nested*` (5, proposed): Nested conditions combined by all, any or none; a Condition is a Dart object that combines others in its matches.
  - `org.springframework.boot.autoconfigure.condition.ConditionEvaluationReport$*` (2, decided (framework/core/spring_boot_dart/README.md)): The report names each condition and whether it matched, without Boot's messages.
  - `org.springframework.boot.autoconfigure.condition.ConditionMessage*` (4, decided (framework/core/spring_boot_dart/README.md)): Boot's condition messages; conditions are plain Dart objects and the report names each with its outcome.
  - `org.springframework.boot.autoconfigure.condition.ConditionOutcome` (1, decided (framework/core/spring_boot_dart/README.md)): Boot's condition outcomes; conditions are plain Dart objects and the report names each with its outcome.
  - `org.springframework.boot.autoconfigure.condition.SpringBootCondition` (1, decided (framework/core/spring_boot_dart/README.md)): Boot's base of conditions with messages; conditions are plain Dart objects.
  - `org.springframework.boot.autoconfigure.data.*RepositoryType` (2, proposed): Imperative or reactive repositories; the port has one model, asynchronous.
  - `org.springframework.boot.autoconfigure.task.TaskExecutionProperties*` (6, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): Thread pools of the task executor; Dart has no threads (the isolates are spring.task.execution.isolates.*).
  - `org.springframework.boot.autoconfigure.task.TaskSchedulingProperties$Pool` (1, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): The scheduler's thread pool; Dart has no threads.
  - `org.springframework.boot.autoconfigure.task.TaskSchedulingProperties$Simple` (1, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): The scheduler's thread limit; Dart has no threads.
  - `org.springframework.boot.autoconfigure.web.ErrorProperties*` (3, decided (framework/starters/web/spring_boot_starter_web/README.md)): The /error attributes and the whitelabel page; errors are ProblemDetail.
  - `spring.task.execution` (14, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): Thread pools of the task executor; Dart has no threads (the isolates are spring.task.execution.isolates.*).
  - `spring.task.scheduling.pool` (1, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): The scheduler's thread pool; Dart has no threads.
  - `spring.task.scheduling.simple` (1, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): The scheduler's thread limit; Dart has no threads.
  - `spring.task.scheduling.thread-name-prefix` (1, decided (framework/starters/core/spring_boot_starter_scheduling/README.md)): The scheduler's thread names; Dart has no threads.
  - `spring.web.error` (7, decided (framework/starters/web/spring_boot_starter_web/README.md)): The /error attributes and the whitelabel page; errors are ProblemDetail.
- **jvm** (23)
  - `org.springframework.boot.autoconfigure.condition.ConditionalOn*Properties` (2, proposed): Java's container of a repeatable annotation; a Dart annotation is repeated as it is.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnCheckpointRestore` (1, proposed): CRaC checkpoint and restore of the JVM.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnJava*` (2, proposed): The Java version.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnJndi` (1, proposed): JNDI.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnMissingFilterBean` (1, proposed): Servlet Filter beans and their registration beans.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOn*WarDeployment` (2, proposed): War deployment in a servlet container.
  - `org.springframework.boot.autoconfigure.condition.ConditionalOnThreading` (1, proposed): Platform or virtual threads.
  - `org.springframework.boot.autoconfigure.condition.OnJndiCondition*` (1, proposed): JNDI.
  - `org.springframework.boot.autoconfigure.jmx` (3, proposed): JMX.
  - `org.springframework.boot.autoconfigure.preinitialize.BackgroundPreinitializer` (1, proposed): Warms up JVM classes in a background thread.
  - `spring.application.admin` (2, proposed): The SpringApplication admin MBean, JMX.
  - `spring.jmx` (5, proposed): JMX.
  - `spring.threads.virtual` (1, proposed): Virtual threads.
- **integration** (1)
  - `org.springframework.boot.autoconfigure.container.ContainerImageMetadata` (1, proposed): Image metadata of Docker Compose and Testcontainers services.

## spring-boot-cache

### Gap `org.springframework.boot.cache.actuate.endpoint`, planned in unplanned: The caches endpoint. (7)

- `org.springframework.boot.cache.actuate.endpoint`: `CachesEndpoint`, `CachesEndpoint.CacheDescriptor`, `CachesEndpoint.CacheEntryDescriptor`, `CachesEndpoint.CacheManagerDescriptor`, `CachesEndpoint.CachesDescriptor`, `CachesEndpointWebExtension`, `NonUniqueCacheException`

### Gap `org.springframework.boot.cache.autoconfigure.*Redis*`, planned in roadmap/spring_boot_starter_data.md: The Redis cache manager, with Redis, postponed indefinitely. (2)

- `org.springframework.boot.cache.autoconfigure`: `CacheProperties.Redis`, `RedisCacheManagerBuilderCustomizer`

### Found types with members missing (1)

- `org.springframework.boot.cache.autoconfigure.CacheProperties`, 6 of 10: `getCaffeine`, `getCouchbase`, `getInfinispan`, `getJcache`, `getRedis`, `resolveConfigLocation`

### Property gaps (7)

- `management.endpoint.caches.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.caches.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `spring.cache.redis.cache-null-values` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.cache.redis.enable-statistics` (Boolean, default `false`), planned in roadmap/spring_boot_starter_data.md
- `spring.cache.redis.key-prefix` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.cache.redis.time-to-live` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.cache.redis.use-key-prefix` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md

### Auto-configurations (3), compared by their beans and properties

`CacheAutoConfiguration`, `CachesEndpointAutoConfiguration`, `CacheMetricsAutoConfiguration`

### Left out

- **jvm** (13)
  - `org.springframework.boot.cache.autoconfigure.Cache2k*` (1, proposed): Cache2k, a Java cache library.
  - `org.springframework.boot.cache.autoconfigure.CacheProperties$Caffeine*` (2, proposed): Caffeine, a Java cache library.
  - `org.springframework.boot.cache.autoconfigure.CacheProperties$Infinispan` (1, proposed): Infinispan, a Java cache library.
  - `org.springframework.boot.cache.autoconfigure.CacheProperties$JCache` (1, proposed): JCache, a Java API.
  - `org.springframework.boot.cache.autoconfigure.Infinispan*` (1, proposed): Infinispan, a Java cache library.
  - `org.springframework.boot.cache.autoconfigure.JCache*` (2, proposed): JCache, a Java API.
  - `spring.cache.caffeine` (2, proposed): Caffeine, a Java cache library.
  - `spring.cache.infinispan` (1, proposed): Infinispan, a Java cache library.
  - `spring.cache.jcache` (2, proposed): JCache, a Java API.
- **internal** (1)
  - `org.springframework.boot.cache.autoconfigure.CacheManagerCustomizers` (1, proposed): Applies the CacheManagerCustomizer beans; the cache starter applies them itself.
- **integration** (11)
  - `org.springframework.boot.cache.autoconfigure.CacheProperties$Couchbase` (1, proposed): An integration with Couchbase, which the port has no client for.
  - `org.springframework.boot.cache.autoconfigure.Couchbase*` (1, proposed): An integration with Couchbase, which the port has no client for.
  - `org.springframework.boot.cache.metrics` (8, proposed): Cache metrics of Micrometer, a Java library.
  - `spring.cache.couchbase` (1, proposed): An integration with Couchbase, which the port has no client for.

## spring-boot-cache-test

### Gap `org.springframework.boot.cache.test.autoconfigure`, planned in unplanned: The test slices' cache settings (@AutoConfigureCache); the only slice is @DataTest. (1)

- `org.springframework.boot.cache.test.autoconfigure`: `AutoConfigureCache`

## spring-boot-data-commons

### Found types with members missing (2)

- `org.springframework.boot.data.autoconfigure.web.DataWebProperties$Pageable` (Dart `Pageable`), 16 of 16: `getDefaultPageSize`, `getMaxPageSize`, `getPageParameter`, `getPrefix`, `getQualifierDelimiter`, `getSerializationMode`, `getSizeParameter`, `isOneIndexedParameters`, `setDefaultPageSize`, `setMaxPageSize`, `setOneIndexedParameters`, `setPageParameter`, `setPrefix`, `setQualifierDelimiter`, `setSerializationMode`, `setSizeParameter`
- `org.springframework.boot.data.autoconfigure.web.DataWebProperties$Sort` (Dart `Sort`), 2 of 2: `getSortParameter`, `setSortParameter`

### Auto-configurations (2), compared by their beans and properties

`DataRepositoryMetricsAutoConfiguration`, `DataWebAutoConfiguration`

### Left out

- **integration** (14)
  - `org.springframework.boot.data.autoconfigure.metrics` (5, proposed): Repository metrics of Micrometer, a Java library.
  - `org.springframework.boot.data.metrics` (5, proposed): Repository metrics of Micrometer, a Java library.
  - `management.metrics` (4, proposed): Micrometer metrics, a Java library.
- **differs** (1)
  - `spring.data.web.pageable.serialization-mode` (1, proposed): A Page is always written in Spring Data's stable shape ({"content", "page"}).

## spring-boot-data-jdbc

### Found types with members missing (1)

- `org.springframework.boot.data.jdbc.autoconfigure.DataJdbcProperties`, 2 of 2: `getDialect`, `setDialect`

### Auto-configurations (1), compared by their beans and properties

`DataJdbcRepositoriesAutoConfiguration`

### Left out

- **differs** (2)
  - `org.springframework.boot.data.jdbc.autoconfigure.DataJdbcDatabaseDialect` (1, proposed): The dialect follows the driver of the data source (spring.datasource.url's scheme).
  - `spring.data.jdbc.dialect` (1, proposed): The dialect follows the driver of the data source (spring.datasource.url's scheme).
- **generator** (1)
  - `spring.data.jdbc.repositories` (1, proposed): The generator writes the repositories of every DataRepository; no switch.

## spring-boot-data-jdbc-test

### Found types with members missing (1)

- `org.springframework.boot.data.jdbc.test.autoconfigure.DataJdbcTest` (Dart `DataTest`), 4 of 5: `excludeAutoConfiguration`, `excludeFilters`, `includeFilters`, `useDefaultFilters`

### Left out

- **differs** (1)
  - `org.springframework.boot.data.jdbc.test.autoconfigure.AutoConfigureDataJdbc` (1, proposed): The slice's auto-configuration; @DataTest brings it.

## spring-boot-data-redis

### Gap `org.springframework.boot.data.redis`, planned in roadmap/spring_boot_starter_data.md: Redis, postponed indefinitely in the data starter's roadmap. (26)

- `org.springframework.boot.data.redis.autoconfigure`: `ClientResourcesBuilderCustomizer`, `DataRedisConnectionDetails`, `DataRedisConnectionDetails.Cluster`, `DataRedisConnectionDetails.MasterReplica`, `DataRedisConnectionDetails.Node`, `DataRedisConnectionDetails.Sentinel`, `DataRedisConnectionDetails.Standalone`, `DataRedisProperties`, `DataRedisProperties.ClientType`, `DataRedisProperties.Cluster`, `DataRedisProperties.Jedis`, `DataRedisProperties.Lettuce`, `DataRedisProperties.Lettuce.Cluster`, `DataRedisProperties.Lettuce.Cluster.Refresh`, `DataRedisProperties.Listener`, `DataRedisProperties.Masterreplica`, `DataRedisProperties.Pool`, `DataRedisProperties.Recovery`, `DataRedisProperties.Sentinel`, `DataRedisProperties.Ssl`, `JedisClientConfigurationBuilderCustomizer`, `LettuceClientConfigurationBuilderCustomizer`, `LettuceClientOptionsBuilderCustomizer`, `RedisMessageListenerContainerConfigurer`
- `org.springframework.boot.data.redis.health`: `DataRedisHealthIndicator`, `DataRedisReactiveHealthIndicator`

### Property gaps (45)

- `management.health.redis.enabled` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.client-name` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.client-type` (DataRedisProperties$ClientType), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.cluster.max-redirects` (Integer), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.cluster.nodes` (List<String>), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.connect-timeout` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.database` (Integer, default `0`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.host` (String, default `localhost`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.enabled` (Boolean), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.max-active` (Integer, default `8`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.max-idle` (Integer, default `8`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.max-wait` (Duration, default `-1ms`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.min-idle` (Integer, default `0`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.jedis.pool.time-between-eviction-runs` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.cluster.refresh.dynamic-refresh-sources` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.cluster.refresh.period` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.enabled` (Boolean), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.max-active` (Integer, default `8`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.max-idle` (Integer, default `8`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.max-wait` (Duration, default `-1ms`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.min-idle` (Integer, default `0`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.pool.time-between-eviction-runs` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.read-from` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.lettuce.shutdown-timeout` (Duration, default `100ms`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.auto-startup` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.recovery.delay` (Duration, default `5s`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.recovery.jitter` (Duration, default `0`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.recovery.max-delay` (Duration, default `30s`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.recovery.max-retries` (Long), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.recovery.multiplier` (Double, default `1`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.listener.subscription-registration-timeout` (Duration, default `2s`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.masterreplica.nodes` (List<String>), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.password` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.port` (Integer, default `6379`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.repositories.enabled` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.sentinel.master` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.sentinel.nodes` (List<String>), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.sentinel.password` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.sentinel.username` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.ssl.bundle` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.ssl.enabled` (Boolean), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.ssl.verify-hostname` (Boolean, default `true`), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.timeout` (Duration), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.url` (String), planned in roadmap/spring_boot_starter_data.md
- `spring.data.redis.username` (String), planned in roadmap/spring_boot_starter_data.md

### Auto-configurations (6), compared by their beans and properties

`DataRedisAutoConfiguration`, `DataRedisReactiveAutoConfiguration`, `DataRedisRepositoriesAutoConfiguration`, `DataRedisHealthContributorAutoConfiguration`, `DataRedisReactiveHealthContributorAutoConfiguration`, `LettuceObservationAutoConfiguration`

## spring-boot-data-redis-test

### Gap `org.springframework.boot.data.redis`, planned in roadmap/spring_boot_starter_data.md: Redis, postponed indefinitely in the data starter's roadmap. (2)

- `org.springframework.boot.data.redis.test.autoconfigure`: `AutoConfigureDataRedis`, `DataRedisTest`

## spring-boot-flyway

### Gap `org.springframework.boot.flyway.actuate.endpoint`, planned in unplanned: The flyway endpoint. (5)

- `org.springframework.boot.flyway.actuate.endpoint`: `FlywayEndpoint`, `FlywayEndpoint.ContextFlywayBeansDescriptor`, `FlywayEndpoint.FlywayBeansDescriptor`, `FlywayEndpoint.FlywayDescriptor`, `FlywayEndpoint.FlywayMigrationDescriptor`

### Gap `org.springframework.boot.flyway.autoconfigure.FlywayConfigurationCustomizer`, planned in unplanned: Customizing the migrations' configuration in code. (1)

- `org.springframework.boot.flyway.autoconfigure`: `FlywayConfigurationCustomizer`

### Gap `org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy`, planned in unplanned: Replacing how the migrations run at startup. (1)

- `org.springframework.boot.flyway.autoconfigure`: `FlywayMigrationStrategy`

### Found types with members missing (2)

- `org.springframework.boot.flyway.autoconfigure.FlywayMigrationInitializer` (Dart `DataSourceInitialization`), 2 of 3: `getOrder`, `setOrder`
- `org.springframework.boot.flyway.autoconfigure.FlywayProperties` (Dart `MigrationSettings`), 81 of 115: `getBatch`, `getCallbackLocations`, `getCommunityDbSupportEnabled`, `getDefaultSchema`, `getDetectEncoding`, `getDriverClassName`, `getDryRunOutput`, `getEncoding`, `getErrorOverrides`, `getInitSqls`, `getInstalledBy`, `getJdbcProperties`, `getKerberosConfigFile`, `getLockRetryCount`, `getLoggers`, `getOracle`, `getOutputQueryResults`, `getPassword`, `getPlaceholderSeparator`, `getPostgresql`, `getPowershellExecutable`, `getRepeatableSqlMigrationPrefix`, `getSchemas`, `getScriptPlaceholderPrefix`, `getScriptPlaceholderSuffix`, `getSkipExecutingMigrations`, `getSqlMigrationPrefix`, `getSqlMigrationSeparator`, `getSqlMigrationSuffixes`, `getSqlserver`, `getStream`, `getTablespace`, `getUrl`, `getUser`, `isCleanDisabled`, `isCreateSchemas`, `isExecuteInTransaction`, `isFailOnMissingLocations`, `isMixed`, `isSkipDefaultCallbacks`, `isSkipDefaultResolvers`, `isValidateMigrationNaming`, `setBatch`, `setCallbackLocations`, `setCleanDisabled`, `setCommunityDbSupportEnabled`, `setCreateSchemas`, `setDefaultSchema`, `setDetectEncoding`, `setDriverClassName`, `setDryRunOutput`, `setEncoding`, `setErrorOverrides`, `setExecuteInTransaction`, `setFailOnMissingLocations`, `setInitSqls`, `setInstalledBy`, `setJdbcProperties`, `setKerberosConfigFile`, `setLockRetryCount`, `setLoggers`, `setMixed`, `setOutputQueryResults`, `setPassword`, `setPlaceholderSeparator`, `setPowershellExecutable`, `setRepeatableSqlMigrationPrefix`, `setSchemas`, `setScriptPlaceholderPrefix`, `setScriptPlaceholderSuffix`, `setSkipDefaultCallbacks`, `setSkipDefaultResolvers`, `setSkipExecutingMigrations`, `setSqlMigrationPrefix`, `setSqlMigrationSeparator`, `setSqlMigrationSuffixes`, `setStream`, `setTablespace`, `setUrl`, `setUser`, `setValidateMigrationNaming`

### Property gaps (31)

- `management.endpoint.flyway.access` (Access, default `unrestricted`), planned in unplanned
- `management.endpoint.flyway.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `spring.flyway.callback-locations` (List<String>), planned in unplanned
- `spring.flyway.clean-disabled` (Boolean, default `true`), planned in unplanned
- `spring.flyway.create-schemas` (Boolean, default `true`), planned in unplanned
- `spring.flyway.default-schema` (String), planned in unplanned
- `spring.flyway.detect-encoding` (Boolean), planned in unplanned
- `spring.flyway.encoding` (java.nio.charset.Charset, default `UTF-8`), planned in unplanned
- `spring.flyway.execute-in-transaction` (Boolean, default `true`), planned in unplanned
- `spring.flyway.fail-on-missing-locations` (Boolean, default `false`), planned in unplanned
- `spring.flyway.init-sqls` (List<String>), planned in unplanned
- `spring.flyway.installed-by` (String), planned in unplanned
- `spring.flyway.lock-retry-count` (Integer, default `50`), planned in unplanned
- `spring.flyway.mixed` (Boolean, default `false`), planned in unplanned
- `spring.flyway.password` (String), planned in unplanned
- `spring.flyway.placeholder-separator` (String, default `:`), planned in unplanned
- `spring.flyway.postgresql.transactional-lock` (Boolean), planned in unplanned
- `spring.flyway.repeatable-sql-migration-prefix` (String, default `R`), planned in unplanned
- `spring.flyway.schemas` (List<String>), planned in unplanned
- `spring.flyway.script-placeholder-prefix` (String, default `FP__`), planned in unplanned
- `spring.flyway.script-placeholder-suffix` (String, default `__`), planned in unplanned
- `spring.flyway.skip-default-callbacks` (Boolean, default `false`), planned in unplanned
- `spring.flyway.skip-default-resolvers` (Boolean, default `false`), planned in unplanned
- `spring.flyway.skip-executing-migrations` (Boolean), planned in unplanned
- `spring.flyway.sql-migration-prefix` (String, default `V`), planned in unplanned
- `spring.flyway.sql-migration-separator` (String, default `__`), planned in unplanned
- `spring.flyway.sql-migration-suffixes` (List<String>), planned in unplanned
- `spring.flyway.tablespace` (String), planned in unplanned
- `spring.flyway.url` (String), planned in unplanned
- `spring.flyway.user` (String), planned in unplanned
- `spring.flyway.validate-migration-naming` (Boolean, default `false`), planned in unplanned

### Properties the port names otherwise (17)

- `spring.flyway.baseline-description`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.baseline-on-migrate`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.baseline-version`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.connect-retries`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.connect-retries-interval`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.enabled`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.group`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.ignore-migration-patterns`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.locations`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.out-of-order`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.placeholder-prefix`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.placeholder-replacement`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.placeholder-suffix`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.placeholders`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.table`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.target`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.
- `spring.flyway.validate-on-migrate`: `spring.flyway` is `spring.sql.migration` (decided (docs/configuration.md)): Flyway means nothing in Dart; the migrations keep its names.

### Defaults that differ (3)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.flyway.baseline-description` | `<< Flyway Baseline >>` | `<< Baseline >>` | A neutral name, << Baseline >>. (decided (docs/configuration.md)) |
| `spring.flyway.connect-retries-interval` | `120s` | `10s` | The same wait between attempts each time (10 s); Flyway's is the longest of doubling waits. (decided (docs/configuration.md)) |
| `spring.flyway.table` | `flyway_schema_history` | `schema_history` | A neutral name, schema_history, with Flyway's columns and checksums. (decided (docs/configuration.md)) |

### Auto-configurations (2), compared by their beans and properties

`FlywayAutoConfiguration`, `FlywayEndpointAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.boot.flyway.autoconfigure.FlywayConnectionDetails` (1, proposed): Connection details of Docker Compose and Testcontainers.
- **differs** (1)
  - `org.springframework.boot.flyway.autoconfigure.FlywayDataSource` (1, proposed): A data source of its own for the migrations; each data source has its migrations (spring.datasources.<name>.sql.migration.*).
- **integration** (15)
  - `org.springframework.boot.flyway.autoconfigure.FlywayProperties$*` (3, proposed): Flyway's options for Oracle, PostgreSQL and SQL Server.
  - `spring.flyway.batch` (1, proposed): A Flyway Teams feature.
  - `spring.flyway.community-db-support-enabled` (1, proposed): Flyway's community database plugins.
  - `spring.flyway.dry-run-output` (1, proposed): A Flyway Teams feature.
  - `spring.flyway.error-overrides` (1, proposed): A Flyway Teams feature.
  - `spring.flyway.oracle` (4, proposed): Flyway's options for Oracle.
  - `spring.flyway.output-query-results` (1, proposed): A Flyway Teams feature.
  - `spring.flyway.powershell-executable` (1, proposed): Flyway's PowerShell migrations.
  - `spring.flyway.sqlserver` (1, proposed): Flyway's options for SQL Server.
  - `spring.flyway.stream` (1, proposed): A Flyway Teams feature.
- **jvm** (4)
  - `spring.flyway.driver-class-name` (1, proposed): A JDBC driver class.
  - `spring.flyway.jdbc-properties` (1, proposed): Properties of a JDBC connection.
  - `spring.flyway.kerberos-config-file` (1, proposed): Kerberos (GSS-API), a Java platform API.
  - `spring.flyway.loggers` (1, proposed): The Java logging libraries Flyway logs to.

## spring-boot-health

### Gap `org.springframework.boot.health.actuate.endpoint.HealthEndpointGroupsPostProcessor`, planned in unplanned: Post-processing the health groups. (1)

- `org.springframework.boot.health.actuate.endpoint`: `HealthEndpointGroupsPostProcessor`

### Gap `org.springframework.boot.health.application.SslHealthIndicator`, planned in unplanned: The SSL certificates' health, of SSL bundles (management.health.ssl.*). (1)

- `org.springframework.boot.health.application`: `SslHealthIndicator`

### Gap `org.springframework.boot.health.autoconfigure.application.SslHealthIndicatorProperties`, planned in unplanned: The SSL certificates' health, of SSL bundles (management.health.ssl.*). (1)

- `org.springframework.boot.health.autoconfigure.application`: `SslHealthIndicatorProperties`

### Found types with members missing (15)

- `org.springframework.boot.health.actuate.endpoint.CompositeHealthDescriptor`, 1 of 3: `getDetails`
- `org.springframework.boot.health.actuate.endpoint.HealthEndpoint`, 2 of 4: `ID`, `aggregateDescriptors`
- `org.springframework.boot.health.actuate.endpoint.HealthEndpointGroups`, 1 of 5: `getAllWithAdditionalPath`
- `org.springframework.boot.health.actuate.endpoint.HealthEndpointWebExtension`, 1 of 2: `aggregateDescriptors`
- `org.springframework.boot.health.actuate.endpoint.HttpCodeStatusMapper`, 2 of 3: `getDefault`, `of`
- `org.springframework.boot.health.actuate.endpoint.StatusAggregator`, 2 of 3: `getDefault`, `of`
- `org.springframework.boot.health.application.AvailabilityStateHealthIndicator`, 2 of 2: `doHealthCheck`, `getState`
- `org.springframework.boot.health.application.LivenessStateHealthIndicator`, 1 of 1: `getState`
- `org.springframework.boot.health.application.ReadinessStateHealthIndicator`, 1 of 1: `getState`
- `org.springframework.boot.health.autoconfigure.actuate.endpoint.HealthEndpointProperties$Group` (Dart `HealthGroupProperties`), 2 of 10: `MANAGEMENT_PREFIX`, `SERVER_PREFIX`
- `org.springframework.boot.health.autoconfigure.contributor.ConditionalOnEnabledHealthIndicator`, 1 of 1: `value`
- `org.springframework.boot.health.contributor.PingHealthIndicator`, 1 of 1: `doHealthCheck`
- `org.springframework.boot.health.contributor.ReactiveHealthIndicator` (Dart `HealthIndicator`), 1 of 2: `asHealthContributor`
- `org.springframework.boot.health.contributor.Status`, 1 of 7: `DEFAULT_ORDER`
- `org.springframework.boot.health.registry.DefaultHealthContributorRegistry`, 1 of 4: `stream`

### Property gaps (3)

- `management.endpoint.health.cache.time-to-live` (Duration, default `0ms`), planned in unplanned
- `management.health.ssl.certificate-validity-warning-threshold` (Duration, default `14d`), planned in unplanned
- `management.health.ssl.enabled` (Boolean, default `true`), planned in unplanned

### Defaults that differ (1)

| Property | Spring | Port | Why |
|---|---|---|---|
| `management.endpoint.health.status.order` | `[DOWN, OUT_OF_SERVICE, UP, UNKNOWN]` | `[]` | **unexplained** |

### Auto-configurations (7), compared by their beans and properties

`AvailabilityProbesAutoConfiguration`, `HealthEndpointAutoConfiguration`, `AvailabilityHealthContributorAutoConfiguration`, `DiskSpaceHealthContributorAutoConfiguration`, `SslHealthContributorAutoConfiguration`, `HealthContributorAutoConfiguration`, `HealthContributorRegistryAutoConfiguration`

### Left out

- **internal** (16)
  - `org.springframework.boot.health.actuate.endpoint.AdditionalHealthEndpointPath` (1, proposed): An additional path of a health group; the actuator starter reads additional-path itself.
  - `org.springframework.boot.health.actuate.endpoint.Contributor$*` (3, proposed): Contributor adapters of Boot's health endpoint; the port's HealthEndpoint does it.
  - `org.springframework.boot.health.actuate.endpoint.IndicatedHealthDescriptor` (1, proposed): A descriptor of Boot's health endpoint; the port's HealthDescriptor.
  - `org.springframework.boot.health.application.AvailabilityStateHealthIndicator$StatusMappings` (1, proposed): The status mappings of AvailabilityStateHealthIndicator, given to its constructor.
  - `org.springframework.boot.health.autoconfigure.actuate.endpoint.HealthProperties` (1, proposed): The base of the health properties classes; the port's HealthEndpointProperties and HealthGroupProperties.
  - `org.springframework.boot.health.autoconfigure.contributor.Composite*` (2, proposed): Bases of composite contributors of Boot's auto-configurations; the actuator starter builds them.
  - `org.springframework.boot.health.autoconfigure.contributor.HealthContributorMembership*` (3, proposed): The check of group members; the actuator starter does it (management.endpoint.health.validate-group-membership).
  - `org.springframework.boot.health.autoconfigure.registry.HealthContributorNameGenerator` (1, proposed): Names the contributors after their beans; the actuator starter does it.
  - `org.springframework.boot.health.contributor.HealthContributors*` (2, proposed): The iteration of a composite's contributors; the port's CompositeHealthContributor.
  - `org.springframework.boot.health.registry.HealthContributorNameValidator` (1, proposed): Checks the contributors' names; the registry checks them itself.
- **differs** (8)
  - `org.springframework.boot.health.actuate.endpoint.ReactiveHealthEndpointWebExtension` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): One HealthIndicator for both of Boot's (its health() may return a Future).
  - `org.springframework.boot.health.contributor.AbstractReactiveHealthIndicator` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): One HealthIndicator for both of Boot's (its health() may return a Future).
  - `org.springframework.boot.health.contributor.CompositeReactiveHealthContributor` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): One HealthIndicator for both of Boot's (its health() may return a Future).
  - `org.springframework.boot.health.contributor.ReactiveHealthContributor*` (3, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): One HealthIndicator for both of Boot's (its health() may return a Future).
  - `org.springframework.boot.health.registry.*Reactive*` (2, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): One HealthIndicator for both of Boot's (its health() may return a Future).

## spring-boot-http-client

### Gap `org.springframework.boot.http.client.HttpClientSettings`, planned in unplanned: One value of an HTTP client's timeouts, redirects and SSL bundle, given to ClientHttpRequestFactoryBuilder. (1)

- `org.springframework.boot.http.client`: `HttpClientSettings`

### Gap `org.springframework.boot.http.client.HttpCookieHandling`, planned in unplanned: Cookie handling of the HTTP clients; the RestClient starter's README says "not yet". (1)

- `org.springframework.boot.http.client`: `HttpCookieHandling`

### Gap `org.springframework.boot.http.client.autoconfigure.HttpClientSettingsProperties$Ssl`, planned in unplanned: SSL bundles of the HTTP clients; the RestClient starter's README says "not yet". (1)

- `org.springframework.boot.http.client.autoconfigure`: `HttpClientSettingsProperties.Ssl`

### Found types with members missing (3)

- `org.springframework.boot.http.client.FilteredHostException`, 1 of 2: `getFilter`
- `org.springframework.boot.http.client.InetAddressFilter` (Dart `AllowedAddresses`), 14 of 15: `adapt`, `all`, `and`, `andNot`, `externalAddresses`, `internalAddresses`, `matches`, `multicast`, `negate`, `not`, `of`, `or`, `routable`, `specialPurpose`
- `org.springframework.boot.http.client.autoconfigure.service.HttpServiceClientProperties`, 1 of 1: `get`

### Property gaps (2)

- `spring.http.clients.cookie-handling` (HttpCookieHandling), planned in unplanned
- `spring.http.clients.ssl.bundle` (String), planned in unplanned

### Auto-configurations (5), compared by their beans and properties

`HttpClientAutoConfiguration`, `ImperativeHttpClientAutoConfiguration`, `HttpClientMetricsAutoConfiguration`, `ReactiveHttpClientAutoConfiguration`, `HttpServiceClientPropertiesAutoConfiguration`

### Left out

- **differs** (12)
  - `org.springframework.boot.http.client.ClientHttpRequestFactoryBuilder` (1, decided (framework/starters/web/spring_boot_starter_restclient/README.md)): The request factory is the httpTransport bean, shared with the family's other clients.
  - `org.springframework.boot.http.client.autoconfigure.ClientHttpRequestFactoryBuilderCustomizer` (1, decided (framework/starters/web/spring_boot_starter_restclient/README.md)): The request factory is the httpTransport bean, shared with the family's other clients.
  - `org.springframework.boot.http.client.autoconfigure.reactive.*` (4, proposed): Connectors of the reactive stack.
  - `org.springframework.boot.http.client.reactive.*` (5, proposed): Connectors of the reactive stack.
  - `spring.http.clients.reactive` (1, proposed): Connectors of the reactive stack.
- **jvm** (15)
  - `org.springframework.boot.http.client.*ClientHttpRequestFactoryBuilder` (5, proposed): Builders of Java HTTP client libraries (JDK, Apache HttpComponents, Jetty, Reactor Netty).
  - `org.springframework.boot.http.client.HttpComponentsHttpAsyncClientBuilder` (1, proposed): Builders of Java HTTP client libraries (JDK, Apache HttpComponents, Jetty, Reactor Netty).
  - `org.springframework.boot.http.client.*HttpClientBuilder*` (5, proposed): Builders of Java HTTP client libraries (JDK, Apache HttpComponents, Jetty, Reactor Netty).
  - `org.springframework.boot.http.client.autoconfigure.imperative.*` (3, proposed): Choosing a Java HTTP client library (spring.http.clients.imperative.factory).
  - `spring.http.clients.imperative` (1, proposed): Choosing a Java HTTP client library.
- **internal** (3)
  - `org.springframework.boot.http.client.autoconfigure.HttpClientSettingsPropert*` (2, proposed): The base of the clients' properties classes and their mapping; the RestClient starter binds and applies the keys.
  - `org.springframework.boot.http.client.autoconfigure.PropertiesApiVersionInserter` (1, proposed): The API version inserter of the properties; the RestClient starter applies apiversion.insert.* itself.

## spring-boot-http-converter

### Gap `org.springframework.boot.http.converter.autoconfigure.ServerHttpMessageConvertersCustomizer`, planned in unplanned: Customizing the web server's message converters. (1)

- `org.springframework.boot.http.converter.autoconfigure`: `ServerHttpMessageConvertersCustomizer`

### Property gaps (1)

- `spring.http.converters.string-encoding-charset` (java.nio.charset.Charset, default `UTF-8`), planned in unplanned

### Auto-configurations (1), compared by their beans and properties

`HttpMessageConvertersAutoConfiguration`

### Left out

- **differs** (1)
  - `org.springframework.boot.http.converter.autoconfigure.ClientHttpMessageConvertersCustomizer` (1, proposed): A RestClientCustomizer changes the converters through RestClientBuilder.messageConverters.
- **internal** (3)
  - `org.springframework.boot.http.converter.autoconfigure.*` (3, proposed): Boot's converter configurations and properties; the web starter and RestClient choose their converters.
- **jvm** (3)
  - `org.springframework.boot.http.converter.autoconfigure.*Xml*` (2, proposed): XML through Jackson's XML module.
  - `spring.http.converters.preferred-json-mapper` (1, proposed): Choosing a Java JSON library (Jackson, Gson, JSON-B).

## spring-boot-jackson

### Gap `org.springframework.boot.jackson.JacksonMixin*`, planned in unplanned: Jackson mix-ins (@JacksonMixin). (4)

- `org.springframework.boot.jackson`: `JacksonMixin`, `JacksonMixinModule`, `JacksonMixinModuleEntries`, `JacksonMixinModuleEntries.Builder`

### Property gaps (9)

- `spring.jackson.datatype.enum` (Map<tools.jackson.databind.cfg.EnumFeature,Boolean>), planned in unplanned
- `spring.jackson.datatype.json-node` (Map<tools.jackson.databind.cfg.JsonNodeFeature,Boolean>), planned in unplanned
- `spring.jackson.date-format` (String), planned in unplanned
- `spring.jackson.default-leniency` (Boolean), planned in unplanned
- `spring.jackson.json.read` (Map<tools.jackson.core.json.JsonReadFeature,Boolean>), planned in unplanned
- `spring.jackson.json.write` (Map<tools.jackson.core.json.JsonWriteFeature,Boolean>), planned in unplanned
- `spring.jackson.locale` (Locale), planned in unplanned
- `spring.jackson.read` (Map<tools.jackson.core.StreamReadFeature,Boolean>), planned in unplanned
- `spring.jackson.write` (Map<tools.jackson.core.StreamWriteFeature,Boolean>), planned in unplanned

### Properties the port names otherwise (14)

- `spring.jackson.datatype.datetime`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.default-property-inclusion`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.deserialization`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-document-length`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-name-length`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-nesting-depth`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-number-length`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-string-length`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.read.max-token-count`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.factory.constraints.write.max-nesting-depth`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.mapper`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.property-naming-strategy`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.serialization`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.
- `spring.jackson.time-zone`: `spring.jackson` is `spring.json` (decided (docs/configuration.md)): Jackson means nothing in Dart; the ObjectMapper keeps its names.

### Auto-configurations (1), compared by their beans and properties

`JacksonAutoConfiguration`

### Left out

- **differs** (16)
  - `org.springframework.boot.jackson.JacksonComponent*` (3, proposed): JsonSerializer and JsonDeserializer beans are added to the ObjectMapper; no annotation.
  - `org.springframework.boot.jackson.ObjectValue*` (2, proposed): Base classes of Jackson serializers; a serializer implements the port's JsonSerializer or JsonDeserializer.
  - `org.springframework.boot.jackson.autoconfigure.*Cbor*` (3, proposed): Jackson's CBOR format; the ObjectMapper reads and writes JSON only.
  - `org.springframework.boot.jackson.autoconfigure.*Xml*` (3, proposed): Jackson's XML format; the ObjectMapper reads and writes JSON only.
  - `org.springframework.boot.jackson.autoconfigure.JsonFactoryBuilderCustomizer` (1, proposed): Jackson's streaming factory; JsonMapperBuilderCustomizer adjusts the port's builder.
  - `spring.jackson.cbor` (2, proposed): Jackson's CBOR format; the ObjectMapper reads and writes JSON only.
  - `spring.jackson.xml` (2, proposed): Jackson's XML format; the ObjectMapper reads and writes JSON only.
- **internal** (7)
  - `org.springframework.boot.jackson.autoconfigure.JacksonProperties*` (7, proposed): spring.json.* is bound by spring_boot_dart's own properties class; the keys are compared.
- **generator** (3)
  - `org.springframework.boot.jackson.autoconfigure.JacksonProperties$ConstructorDetectorStrategy` (1, proposed): How Jackson detects creator constructors; the generator writes how each class is created.
  - `spring.jackson.constructor-detector` (1, proposed): How Jackson detects creator constructors; the generator writes how each class is created.
  - `spring.jackson.visibility` (1, proposed): The visibility of fields and accessors to Jackson; the generator writes what each @Introspected class exposes.
- **jvm** (2)
  - `spring.jackson.find-and-add-modules` (1, proposed): Jackson modules found by Java's ServiceLoader; JsonModule beans are added.
  - `spring.jackson.use-jackson2-defaults` (1, proposed): Jackson 2's defaults, kept beside Jackson 3.

## spring-boot-jdbc

### Found types with members missing (4)

- `org.springframework.boot.jdbc.autoconfigure.DataSourceProperties`, 21 of 29: `afterPropertiesSet`, `determineDatabaseName`, `determineDriverClassName`, `determinePassword`, `determineUrl`, `determineUsername`, `getClassLoader`, `getDriverClassName`, `getEmbeddedDatabaseConnection`, `getJndiName`, `getType`, `getXa`, `initializeDataSourceBuilder`, `isGenerateUniqueName`, `setBeanClassLoader`, `setDriverClassName`, `setEmbeddedDatabaseConnection`, `setGenerateUniqueName`, `setJndiName`, `setType`, `setXa`
- `org.springframework.boot.jdbc.autoconfigure.JdbcProperties$Template` (Dart `JdbcTemplateProperties`), 12 of 14: `getFetchSize`, `getMaxRows`, `isIgnoreWarnings`, `isResultsMapCaseInsensitive`, `isSkipResultsProcessing`, `isSkipUndeclaredResults`, `setFetchSize`, `setIgnoreWarnings`, `setMaxRows`, `setResultsMapCaseInsensitive`, `setSkipResultsProcessing`, `setSkipUndeclaredResults`
- `org.springframework.boot.jdbc.health.DataSourceHealthIndicator`, 1 of 5: `afterPropertiesSet`
- `org.springframework.boot.jdbc.init.DataSourceScriptDatabaseInitializer` (Dart `ScriptDatabaseInitializer`), 3 of 4: `customize`, `isEmbeddedDatabase`, `runScripts`

### Property gaps (5)

- `management.health.db.ignore-routing-data-sources` (Boolean, default `false`), planned in unplanned
- `spring.datasource.connection-fetch` (String, default `eager`), planned in unplanned
- `spring.jdbc.template.fetch-size` (Integer, default `-1`), planned in unplanned
- `spring.jdbc.template.max-rows` (Integer, default `-1`), planned in unplanned
- `spring.jdbc.template.results-map-case-insensitive` (Boolean, default `false`), planned in unplanned

### Properties the port names otherwise (1)

- `spring.datasource.driver-class-name`: `spring.datasource.driver-class-name` is `spring.datasource.driver` (proposed): The driver's Dart name (sqlite3, postgres) when two handle the URL's scheme, not a JDBC class.

### Auto-configurations (9), compared by their beans and properties

`DataSourceAutoConfiguration`, `DataSourceInitializationAutoConfiguration`, `DataSourceTransactionManagerAutoConfiguration`, `JdbcClientAutoConfiguration`, `JdbcTemplateAutoConfiguration`, `JndiDataSourceAutoConfiguration`, `XADataSourceAutoConfiguration`, `DataSourceHealthContributorAutoConfiguration`, `DataSourcePoolMetricsAutoConfiguration`

### Left out

- **differs** (1)
  - `org.springframework.boot.jdbc.DataSourceBuilder` (1, proposed): A DataSource is built from DataSourceProperties or a driver's own constructor.
- **jvm** (212)
  - `org.springframework.boot.jdbc.DataSourceUnwrapper` (1, proposed): Unwraps JDBC wrappers and proxies.
  - `org.springframework.boot.jdbc.DatabaseDriver` (1, proposed): JDBC driver class names by database.
  - `org.springframework.boot.jdbc.EmbeddedDatabaseConnection` (1, proposed): The embedded Java databases (H2, HSQLDB, Derby); the tests use in-memory SQLite.
  - `org.springframework.boot.jdbc.HikariCheckpointRestoreLifecycle` (1, proposed): HikariCP under CRaC checkpoint and restore.
  - `org.springframework.boot.jdbc.XADataSourceWrapper` (1, proposed): XA data sources of JTA, a Java API.
  - `org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration$EmbeddedDatabaseConfiguration` (1, proposed): The embedded Java databases.
  - `org.springframework.boot.jdbc.autoconfigure.DataSourcePoolMetadataProvidersConfiguration` (1, proposed): Metadata of Java connection pools for metrics.
  - `org.springframework.boot.jdbc.autoconfigure.DataSourceProperties$Xa` (1, proposed): XA data sources of JTA, a Java API.
  - `org.springframework.boot.jdbc.autoconfigure.EmbeddedDataSourceConfiguration` (1, proposed): The embedded Java databases.
  - `org.springframework.boot.jdbc.metadata` (8, proposed): Metadata of Java connection pools (HikariCP, DBCP 2, Tomcat, Oracle UCP) for metrics.
  - `spring.datasource.dbcp2` (50, proposed): Commons DBCP 2's own settings, a Java connection pool.
  - `spring.datasource.embedded-database-connection` (1, proposed): The embedded Java databases (H2, HSQLDB, Derby).
  - `spring.datasource.generate-unique-name` (1, proposed): The name of an embedded Java database.
  - `spring.datasource.hikari` (31, proposed): HikariCP's own settings, a Java connection pool.
  - `spring.datasource.jndi-name` (1, proposed): JNDI.
  - `spring.datasource.name` (1, proposed): The name of an embedded Java database.
  - `spring.datasource.oracleucp` (54, proposed): Oracle UCP's own settings, a Java connection pool.
  - `spring.datasource.tomcat` (50, proposed): Tomcat JDBC's own settings, a Java connection pool.
  - `spring.datasource.type` (1, proposed): The Java DataSource class.
  - `spring.datasource.xa` (2, proposed): XA data sources of JTA, a Java API.
  - `spring.jdbc.template.ignore-warnings` (1, proposed): JDBC's SQLWarning.
  - `spring.jdbc.template.skip-results-processing` (1, proposed): Results of JDBC's CallableStatement.
  - `spring.jdbc.template.skip-undeclared-results` (1, proposed): Results of JDBC's CallableStatement.
- **internal** (10)
  - `org.springframework.boot.jdbc.SchemaManagement*` (2, proposed): Whether a database's schema is managed; the port's SchemaMode.
  - `org.springframework.boot.jdbc.UnsupportedDataSourcePropertyException` (1, proposed): DataSourceBuilder's error.
  - `org.springframework.boot.jdbc.autoconfigure.ApplicationDataSourceScriptDatabaseInitializer` (1, proposed): Boot's script initializer of the data source; the data starter's ScriptDatabaseInitializer.
  - `org.springframework.boot.jdbc.autoconfigure.DataSourceAutoConfiguration$PooledDataSourceConfiguration` (1, proposed): Boot's pooled data source configuration; the data starter's PooledDataSource.
  - `org.springframework.boot.jdbc.autoconfigure.JdbcConnectionDetails` (1, proposed): Connection details of Docker Compose and Testcontainers; the test starter's @ServiceConnection containers give the properties.
  - `org.springframework.boot.jdbc.autoconfigure.health.DataSourceHealthIndicatorProperties` (1, proposed): spring.datasource health settings bound by the actuator starter; the keys are compared.
  - `org.springframework.boot.jdbc.init.DatabaseInitializationProperties` (1, proposed): The base of the script initializers' properties; the data starter's SqlInitSettings.
  - `org.springframework.boot.jdbc.init.PlatformPlaceholderDatabaseDriverResolver` (1, proposed): Resolves @@platform@@ in script locations; the data starter reads spring.sql.init.platform itself.
  - `org.springframework.boot.jdbc.init.PropertiesBasedDataSourceScriptDatabaseInitializer` (1, proposed): Boot's properties-based script initializer; the data starter's ScriptDatabaseInitializer.
- **integration** (1)
  - `org.springframework.boot.jdbc.metrics` (1, proposed): Connection pool metrics of Micrometer, a Java library.

## spring-boot-jdbc-test

### Gap `org.springframework.boot.jdbc.test.autoconfigure.*`, planned in unplanned: The JDBC test slice (@JdbcTest) without repositories; the only slice is @DataTest. (2)

- `org.springframework.boot.jdbc.test.autoconfigure`: `AutoConfigureJdbc`, `JdbcTest`

### Found types with members missing (1)

- `org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase` (Dart `TestDatabase`), 2 of 2: `connection`, `replace`

### Left out

- **differs** (2)
  - `org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase$Replace` (1, decided (framework/starters/data/spring_boot_starter_data/README.md)): @DataTest(replaceDatabase:) is a bool: the in-memory SQLite database, or false to keep yours.
  - `spring.test.database.replace` (1, decided (framework/starters/data/spring_boot_starter_data/README.md)): @DataTest(replaceDatabase:) is a bool: the in-memory SQLite database, or false to keep yours.

## spring-boot-mail

### Gap `org.springframework.boot.mail`, planned in unplanned: The mail sender (spring.mail.*) and its health indicator. (3)

- `org.springframework.boot.mail.autoconfigure`: `MailProperties`, `MailProperties.Ssl`
- `org.springframework.boot.mail.health`: `MailHealthIndicator`

### Property gaps (13)

- `management.health.mail.enabled` (Boolean, default `true`), planned in unplanned
- `spring.mail.default-encoding` (java.nio.charset.Charset, default `UTF-8`), planned in unplanned
- `spring.mail.host` (String), planned in unplanned
- `spring.mail.jndi-name` (String), planned in unplanned
- `spring.mail.password` (String), planned in unplanned
- `spring.mail.port` (Integer), planned in unplanned
- `spring.mail.properties` (Map<String,String>), planned in unplanned
- `spring.mail.protocol` (String, default `smtp`), planned in unplanned
- `spring.mail.ssl.bundle` (String), planned in unplanned
- `spring.mail.ssl.enabled` (Boolean, default `false`), planned in unplanned
- `spring.mail.ssl.verify-hostname` (Boolean, default `true`), planned in unplanned
- `spring.mail.test-connection` (Boolean, default `false`), planned in unplanned
- `spring.mail.username` (String), planned in unplanned

### Auto-configurations (3), compared by their beans and properties

`MailHealthContributorAutoConfiguration`, `MailSenderAutoConfiguration`, `MailSenderValidatorAutoConfiguration`

## spring-boot-micrometer-metrics

### Gap `org.springframework.boot.micrometer.metrics`, planned in roadmap/spring_boot_actuator.md: Metrics (Micrometer's MeterRegistry, meter filters and customizers) and the metrics endpoint. (22)

- `org.springframework.boot.micrometer.metrics`: `MaximumAllowableTagsMeterFilter`
- `org.springframework.boot.micrometer.metrics.actuate.endpoint`: `MetricsEndpoint`, `MetricsEndpoint.AvailableTag`, `MetricsEndpoint.MetricDescriptor`, `MetricsEndpoint.MetricNamesDescriptor`, `MetricsEndpoint.Sample`
- `org.springframework.boot.micrometer.metrics.autoconfigure`: `MeterRegistryCustomizer`, `MeterValue`, `MetricsProperties`, `MetricsProperties.Distribution`, `MetricsProperties.Observations`, `MetricsProperties.System`, `MetricsProperties.System.Diskspace`, `MetricsProperties.Web`, `MetricsProperties.Web.Client`, `MetricsProperties.Web.Server`, `PropertiesMeterFilter`, `ServiceLevelObjectiveBoundary`
- `org.springframework.boot.micrometer.metrics.export.prometheus`: `PrometheusPushGatewayManager`, `PrometheusPushGatewayManager.ShutdownOperation`
- `org.springframework.boot.micrometer.metrics.startup`: `StartupTimeMetricsListener`
- `org.springframework.boot.micrometer.metrics.system`: `DiskSpaceMetricsBinder`

### Gap `org.springframework.boot.micrometer.metrics.autoconfigure.export.prometheus`, planned in roadmap/spring_boot_actuator.md: The Prometheus endpoint and export. (6)

- `org.springframework.boot.micrometer.metrics.autoconfigure.export.prometheus`: `PrometheusOutputFormat`, `PrometheusProperties`, `PrometheusProperties.Pushgateway`, `PrometheusProperties.Pushgateway.Format`, `PrometheusProperties.Pushgateway.Scheme`, `PrometheusScrapeEndpoint`

### Gap `org.springframework.boot.micrometer.metrics.autoconfigure.export.simple`, planned in roadmap/spring_boot_actuator.md: The in-memory registry of the metrics endpoint. (2)

- `org.springframework.boot.micrometer.metrics.autoconfigure.export.simple`: `SimpleProperties`, `SimplePropertiesConfigAdapter`

### Property gaps (19)

- `management.defaults.metrics.export.enabled` (Boolean, default `true`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.metrics.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.metrics.cache.time-to-live` (Duration, default `0ms`), planned in roadmap/spring_boot_actuator.md
- `management.endpoint.prometheus.access` (Access, default `unrestricted`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.descriptions` (Boolean, default `true`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.enabled` (Boolean, default `true`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.properties` (Map<String,String>), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.address` (String, default `localhost:9091`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.enabled` (Boolean, default `false`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.format` (PrometheusProperties$Pushgateway$Format, default `protobuf`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.grouping-key` (Map<String,String>), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.job` (String), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.password` (String), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.push-rate` (Duration, default `1m`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.scheme` (PrometheusProperties$Pushgateway$Scheme, default `http`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.shutdown-operation` (PrometheusPushGatewayManager$ShutdownOperation, default `none`), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.token` (String), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.pushgateway.username` (String), planned in roadmap/spring_boot_actuator.md
- `management.prometheus.metrics.export.step` (Duration, default `1m`), planned in roadmap/spring_boot_actuator.md

### Auto-configurations (28), compared by their beans and properties

`CompositeMeterRegistryAutoConfiguration`, `MetricsAspectsAutoConfiguration`, `MetricsAutoConfiguration`, `MetricsEndpointAutoConfiguration`, `AppOpticsMetricsExportAutoConfiguration`, `AtlasMetricsExportAutoConfiguration`, `DatadogMetricsExportAutoConfiguration`, `DynatraceMetricsExportAutoConfiguration`, `ElasticMetricsExportAutoConfiguration`, `GangliaMetricsExportAutoConfiguration`, `GraphiteMetricsExportAutoConfiguration`, `HumioMetricsExportAutoConfiguration`, `InfluxMetricsExportAutoConfiguration`, `JmxMetricsExportAutoConfiguration`, `KairosMetricsExportAutoConfiguration`, `NewRelicMetricsExportAutoConfiguration`, `OtlpMetricsExportAutoConfiguration`, `PrometheusMetricsExportAutoConfiguration`, `SimpleMetricsExportAutoConfiguration`, `StackdriverMetricsExportAutoConfiguration`, `StatsdMetricsExportAutoConfiguration`, `JvmMetricsAutoConfiguration`, `Log4J2MetricsAutoConfiguration`, `LogbackMetricsAutoConfiguration`, `SslMetricsAutoConfiguration`, `StartupTimeMetricsListenerAutoConfiguration`, `SystemMetricsAutoConfiguration`, `TaskExecutorMetricsAutoConfiguration`

### Left out

- **integration** (435)
  - `org.springframework.boot.micrometer.metrics.autoconfigure.export` (47, proposed): Exporting metrics to a monitoring system the port has no client for.
  - `management.*.metrics.export` (172, proposed): Exporting metrics to a monitoring system the port has no client for.
  - `management.metrics` (216, proposed): Micrometer metrics, a Java library.

## spring-boot-micrometer-metrics-test

### Gap `org.springframework.boot.micrometer.metrics.test`, planned in roadmap/spring_boot_actuator.md: @AutoConfigureMetrics of tests. (1)

- `org.springframework.boot.micrometer.metrics.test.autoconfigure`: `AutoConfigureMetrics`

### Property gaps (1)

- `spring.test.metrics.export` (Boolean, default `false`), planned in roadmap/spring_boot_actuator.md

## spring-boot-micrometer-observation

### Gap `org.springframework.boot.micrometer.observation`, planned in unplanned: Boot's observation settings (management.observations.*), ObservationRegistryCustomizer and handler groups; the port has the registry and @Observed only. (10)

- `org.springframework.boot.micrometer.observation.autoconfigure`: `ObservationHandlerGroup`, `ObservationProperties`, `ObservationProperties.Http`, `ObservationProperties.Http.Client`, `ObservationProperties.Http.Client.ClientRequests`, `ObservationProperties.Http.Server`, `ObservationProperties.Http.Server.ServerRequests`, `ObservationRegistryCustomizer`
- `org.springframework.boot.micrometer.observation.autoconfigure.condition`: `ConditionalOnSemanticConventions`, `SemanticConventions`

### Property gaps (5)

- `management.observations.conventions` (SemanticConventions, default `micrometer`), planned in unplanned
- `management.observations.enable` (Map<String,Boolean>), planned in unplanned
- `management.observations.http.client.requests.name` (String, default `http.client.requests`), planned in unplanned
- `management.observations.http.server.requests.name` (String, default `http.server.requests`), planned in unplanned
- `management.observations.key-values` (Map<String,String>), planned in unplanned

### Properties the port names otherwise (1)

- `management.observations.annotations.enabled`: `management.observations.annotations` is `spring.observations.annotations` (proposed): The switch of @Observed, read by the generator.

### Auto-configurations (2), compared by their beans and properties

`ObservationAutoConfiguration`, `ScheduledTasksObservationAutoConfiguration`

## spring-boot-persistence

### Auto-configurations (1), compared by their beans and properties

`PersistenceExceptionTranslationAutoConfiguration`

### Left out

- **generator** (4)
  - `org.springframework.boot.persistence.autoconfigure` (4, proposed): Entity scanning; the generator finds the entities at build time.
- **differs** (1)
  - `spring.persistence.exceptiontranslation` (1, proposed): The stores' dialects translate their errors to DataAccessException themselves; no translating proxy.

## spring-boot-restclient

### Gap `org.springframework.boot.restclient.autoconfigure.RestClientSsl`, planned in unplanned: SSL bundles of RestClient; the RestClient starter's README says "not yet". (1)

- `org.springframework.boot.restclient.autoconfigure`: `RestClientSsl`

### Gap `org.springframework.boot.restclient.observation.ObservationRestClientCustomizer`, planned in unplanned: Observations of RestClient calls. (1)

- `org.springframework.boot.restclient.observation`: `ObservationRestClientCustomizer`

### Auto-configurations (5), compared by their beans and properties

`RestClientAutoConfiguration`, `RestClientObservationAutoConfiguration`, `RestTemplateAutoConfiguration`, `RestTemplateObservationAutoConfiguration`, `HttpServiceClientAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.boot.restclient.autoconfigure.HttpMessageConvertersRestClientCustomizer` (1, proposed): Sets the converters on the builder; RestClientBuilder.messageConverters.

## spring-boot-restclient-test

### Gap `org.springframework.boot.restclient.test.autoconfigure.*`, planned in unplanned: The RestClient test slice (@RestClientTest). (2)

- `org.springframework.boot.restclient.test.autoconfigure`: `AutoConfigureRestClient`, `RestClientTest`

### Left out

- **differs** (3)
  - `org.springframework.boot.restclient.test.MockServerRestClientCustomizer` (1, proposed): MockHttpTransport stands in for the httpTransport bean, as Spring's MockRestServiceServer.
  - `org.springframework.boot.restclient.test.autoconfigure.AutoConfigureMockRestServiceServer` (1, proposed): MockHttpTransport stands in for the httpTransport bean, as Spring's MockRestServiceServer.
  - `spring.test.restclient` (1, proposed): MockHttpTransport stands in for the httpTransport bean, as Spring's MockRestServiceServer.

## spring-boot-security

### Gap `org.springframework.boot.security.autoconfigure.web.StaticResourceLocation`, planned in roadmap/spring_boot_starter_security.md: The static resource locations of Boot's PathRequest. (1)

- `org.springframework.boot.security.autoconfigure.web`: `StaticResourceLocation`

### Gap `org.springframework.boot.security.autoconfigure.web.servlet.*`, planned in roadmap/spring_boot_starter_security.md: Boot's PathRequest and StaticResourceRequest matchers. (3)

- `org.springframework.boot.security.autoconfigure.web.servlet`: `PathRequest`, `StaticResourceRequest`, `StaticResourceRequest.StaticResourceRequestMatcher`

### Found types with members missing (6)

- `org.springframework.boot.security.autoconfigure.SecurityProperties$User` (Dart `User`), 5 of 7: `getName`, `getRoles`, `isPasswordGenerated`, `setName`, `setRoles`
- `org.springframework.boot.security.autoconfigure.actuate.web.reactive.EndpointRequest`, 1 of 4: `toAdditionalPaths`
- `org.springframework.boot.security.autoconfigure.actuate.web.servlet.EndpointRequest`, 1 of 4: `toAdditionalPaths`
- `org.springframework.boot.security.autoconfigure.actuate.web.servlet.EndpointRequest$EndpointRequestMatcher` (Dart `EndpointRequestMatcher`), 1 of 3: `withHttpMethod`
- `org.springframework.boot.security.autoconfigure.web.PathPattern`, 3 of 3: `of`, `withTrailingSlash`, `withoutTrailingSlash`
- `org.springframework.boot.security.autoconfigure.web.servlet.SecurityFilterProperties`, 4 of 6: `BASIC_AUTH_ORDER`, `DEFAULT_FILTER_ORDER`, `getDispatcherTypes`, `setDispatcherTypes`

### Auto-configurations (9), compared by their beans and properties

`ReactiveUserDetailsServiceAutoConfiguration`, `SecurityAutoConfiguration`, `UserDetailsServiceAutoConfiguration`, `ReactiveManagementWebSecurityAutoConfiguration`, `ManagementWebSecurityAutoConfiguration`, `RSocketSecurityAutoConfiguration`, `ReactiveWebSecurityAutoConfiguration`, `SecurityFilterAutoConfiguration`, `ServletWebSecurityAutoConfiguration`

### Left out

- **differs** (15)
  - `org.springframework.boot.security.autoconfigure.actuate.web.reactive.EndpointRequest$*` (3, proposed): Endpoint matchers of the reactive stack.
  - `org.springframework.boot.security.autoconfigure.actuate.web.servlet.EndpointRequest$*PathsEndpointRequestMatcher` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): Path matchers of the endpoints; EndpointRequest matches the requests the actuator's web layer recorded.
  - `org.springframework.boot.security.autoconfigure.actuate.web.servlet.EndpointRequest$LinksRequestMatcher` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): Path matchers of the endpoints; EndpointRequest matches the requests the actuator's web layer recorded.
  - `org.springframework.boot.security.autoconfigure.actuate.web.servlet.RequestMatcherProvider` (1, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): Path matchers of the endpoints; EndpointRequest matches the requests the actuator's web layer recorded.
  - `org.springframework.boot.security.autoconfigure.actuate.web.servlet.SecurityRequestMatchersManagementContextConfiguration*` (3, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): Path matchers of the endpoints; EndpointRequest matches the requests the actuator's web layer recorded.
  - `org.springframework.boot.security.autoconfigure.web.reactive` (5, proposed): Security matchers of the reactive stack.
  - `org.springframework.boot.security.web.reactive` (1, proposed): Matchers of the reactive stack.
- **internal** (2)
  - `org.springframework.boot.security.autoconfigure.web.servlet.ConditionalOnDefaultServletWebSecurity` (1, proposed): Backs off the default filter chain; the security starter's own condition.
  - `org.springframework.boot.security.web.servlet.ApplicationContextRequestMatcher` (1, proposed): A base of matchers that read the context lazily.
- **jvm** (2)
  - `org.springframework.boot.security.autoconfigure.web.servlet.PathRequest$H2ConsoleRequestMatcher` (1, proposed): The console of H2, a Java database.
  - `spring.security.filter.dispatcher-types` (1, proposed): The servlet dispatch types the filter chain runs for.

## spring-boot-security-oauth2-client

### Found types with members missing (1)

- `org.springframework.boot.security.oauth2.client.autoconfigure.OAuth2ClientProperties`, 1 of 4: `afterPropertiesSet`

### Auto-configurations (4), compared by their beans and properties

`OAuth2ClientAutoConfiguration`, `ReactiveOAuth2ClientAutoConfiguration`, `ReactiveOAuth2ClientWebSecurityAutoConfiguration`, `OAuth2ClientWebSecurityAutoConfiguration`

### Left out

- **internal** (1)
  - `org.springframework.boot.security.oauth2.client.autoconfigure.ConditionalOnOAuth2ClientRegistrationProperties` (1, proposed): The condition of the client's auto-configuration.

## spring-boot-security-oauth2-resource-server

### Gap `org.springframework.boot.security.oauth2.server.resource.autoconfigure.ConditionalOnPublicKeyJwtDecoder`, planned in roadmap/spring_boot_starter_security.md: A JWT decoder from a public key file (public-key-location). (1)

- `org.springframework.boot.security.oauth2.server.resource.autoconfigure`: `ConditionalOnPublicKeyJwtDecoder`

### Gap `org.springframework.boot.security.oauth2.server.resource.autoconfigure.JwkSetUriJwtDecoderBuilderCustomizer`, planned in unplanned: Customizing the JWT decoder's builder. (1)

- `org.springframework.boot.security.oauth2.server.resource.autoconfigure`: `JwkSetUriJwtDecoderBuilderCustomizer`

### Gap `org.springframework.boot.security.oauth2.server.resource.autoconfigure.*Opaque*`, planned in roadmap/spring_boot_starter_security.md: Opaque token introspection. (3)

- `org.springframework.boot.security.oauth2.server.resource.autoconfigure`: `OAuth2ResourceServerProperties.Opaquetoken`, `SpringOpaqueTokenIntrospectorBuilderCustomizer`
- `org.springframework.boot.security.oauth2.server.resource.autoconfigure.reactive`: `SpringReactiveOpaqueTokenIntrospectorBuilderCustomizer`

### Found types with members missing (1)

- `org.springframework.boot.security.oauth2.server.resource.autoconfigure.OAuth2ResourceServerProperties$Jwt` (Dart `Jwt`), 21 of 21: `getAudiences`, `getAuthoritiesClaimDelimiter`, `getAuthoritiesClaimExpressions`, `getAuthoritiesClaimName`, `getAuthorityPrefix`, `getIssuerUri`, `getJwkSetUri`, `getJwsAlgorithms`, `getPrincipalClaimName`, `getPublicKeyLocation`, `readPublicKey`, `setAudiences`, `setAuthoritiesClaimDelimiter`, `setAuthoritiesClaimExpressions`, `setAuthoritiesClaimName`, `setAuthorityPrefix`, `setIssuerUri`, `setJwkSetUri`, `setJwsAlgorithms`, `setPrincipalClaimName`, `setPublicKeyLocation`

### Property gaps (4)

- `spring.security.oauth2.resourceserver.jwt.public-key-location` (Resource), planned in roadmap/spring_boot_starter_security.md
- `spring.security.oauth2.resourceserver.opaquetoken.client-id` (String), planned in roadmap/spring_boot_starter_security.md
- `spring.security.oauth2.resourceserver.opaquetoken.client-secret` (String), planned in roadmap/spring_boot_starter_security.md
- `spring.security.oauth2.resourceserver.opaquetoken.introspection-uri` (String), planned in roadmap/spring_boot_starter_security.md

### Defaults that differ (1)

| Property | Spring | Port | Why |
|---|---|---|---|
| `spring.security.oauth2.resourceserver.jwt.jws-algorithms` | `RS256` | `[]` | **unexplained** |

### Auto-configurations (4), compared by their beans and properties

`OAuth2ResourceServerAutoConfiguration`, `ReactiveOAuth2ResourceServerAutoConfiguration`, `OAuth2ResourceServerWebSecurityAutoConfiguration`, `ReactiveOAuth2ResourceServerWebSecurityAutoConfiguration`

### Left out

- **internal** (3)
  - `org.springframework.boot.security.oauth2.server.resource.autoconfigure.ConditionalOn*` (2, proposed): The conditions of the resource server's auto-configuration.
  - `org.springframework.boot.security.oauth2.server.resource.autoconfigure.OAuth2ResourceServerProperties` (1, proposed): The holder of spring.security.oauth2.resourceserver.*; the keys are compared on their own.
- **differs** (2)
  - `org.springframework.boot.security.oauth2.server.resource.autoconfigure.reactive` (2, proposed): Resource server customizers of the reactive stack.

## spring-boot-security-test

## spring-boot-session

### Gap `org.springframework.boot.session`, planned in roadmap/spring_boot_starter_web.md: Spring Session, a shared session store ("a shared store is left"); the sessions live in one process. (8)

- `org.springframework.boot.session.actuate.endpoint`: `ReactiveSessionsEndpoint`, `SessionsDescriptor`, `SessionsDescriptor.SessionDescriptor`, `SessionsEndpoint`
- `org.springframework.boot.session.autoconfigure`: `DefaultCookieSerializerCustomizer`, `SessionProperties`, `SessionProperties.Servlet`, `SessionTimeout`

### Property gaps (3)

- `management.endpoint.sessions.access` (Access, default `unrestricted`), planned in unplanned
- `spring.session.servlet.filter-order` (Integer), planned in roadmap/spring_boot_starter_web.md
- `spring.session.timeout` (Duration), planned in roadmap/spring_boot_starter_web.md

### Auto-configurations (2), compared by their beans and properties

`SessionAutoConfiguration`, `SessionsEndpointAutoConfiguration`

### Left out

- **jvm** (1)
  - `spring.session.servlet.filter-dispatcher-types` (1, proposed): The servlet dispatch types of the session filter.

## spring-boot-session-data-redis

### Gap `org.springframework.boot.session.data.redis`, planned in roadmap/spring_boot_starter_data.md: Sessions in Redis, with Redis, postponed indefinitely. (3)

- `org.springframework.boot.session.data.redis.autoconfigure`: `SessionDataRedisProperties`, `SessionDataRedisProperties.ConfigureAction`, `SessionDataRedisProperties.RepositoryType`

### Property gaps (6)

- `spring.session.data.redis.cleanup-cron` (String, default `0 * * * * *`), planned in roadmap/spring_boot_starter_data.md
- `spring.session.data.redis.configure-action` (SessionDataRedisProperties$ConfigureAction, default `notify-keyspace-events`), planned in roadmap/spring_boot_starter_data.md
- `spring.session.data.redis.flush-mode` (FlushMode, default `on-save`), planned in roadmap/spring_boot_starter_data.md
- `spring.session.data.redis.namespace` (String, default `spring:session`), planned in roadmap/spring_boot_starter_data.md
- `spring.session.data.redis.repository-type` (SessionDataRedisProperties$RepositoryType, default `default`), planned in roadmap/spring_boot_starter_data.md
- `spring.session.data.redis.save-mode` (SaveMode, default `on-set-attribute`), planned in roadmap/spring_boot_starter_data.md

### Auto-configurations (1), compared by their beans and properties

`SessionDataRedisAutoConfiguration`

## spring-boot-session-jdbc

### Gap `org.springframework.boot.session`, planned in roadmap/spring_boot_starter_web.md: Spring Session, a shared session store ("a shared store is left"); the sessions live in one process. (2)

- `org.springframework.boot.session.jdbc.autoconfigure`: `JdbcSessionDataSourceScriptDatabaseInitializer`, `JdbcSessionProperties`

### Property gaps (8)

- `spring.session.jdbc.cleanup-cron` (String, default `0 * * * * *`), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.continue-on-error` (Boolean, default `true`), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.flush-mode` (FlushMode, default `on-save`), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.initialize-schema` (DatabaseInitializationMode, default `embedded`), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.platform` (String), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.save-mode` (SaveMode, default `on-set-attribute`), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.schema` (String), planned in roadmap/spring_boot_starter_web.md
- `spring.session.jdbc.table-name` (String, default `SPRING_SESSION`), planned in roadmap/spring_boot_starter_web.md

### Auto-configurations (1), compared by their beans and properties

`JdbcSessionAutoConfiguration`

## spring-boot-sql

### Found types with members missing (2)

- `org.springframework.boot.sql.autoconfigure.init.SqlInitializationProperties` (Dart `SqlInitSettings`), 4 of 18: `getPassword`, `getUsername`, `setPassword`, `setUsername`
- `org.springframework.boot.sql.init.AbstractScriptDatabaseInitializer` (Dart `ScriptDatabaseInitializer`), 5 of 5: `afterPropertiesSet`, `initializeDatabase`, `isEmbeddedDatabase`, `runScripts`, `setResourceLoader`

### Property gaps (2)

- `spring.sql.init.password` (String), planned in unplanned
- `spring.sql.init.username` (String), planned in unplanned

### Left out

- **internal** (9)
  - `org.springframework.boot.sql.autoconfigure.init.ApplicationScriptDatabaseInitializer` (1, proposed): The script initializer's auto-configuration and conditions; the data starter's own.
  - `org.springframework.boot.sql.autoconfigure.init.ConditionalOnSqlInitialization` (1, proposed): The script initializer's auto-configuration and conditions; the data starter's own.
  - `org.springframework.boot.sql.autoconfigure.init.*DatabaseInitializationCondition` (1, proposed): The script initializer's auto-configuration and conditions; the data starter's own.
  - `org.springframework.boot.sql.init.AbstractScriptDatabaseInitializer$Scripts` (1, proposed): The scripts of an initializer.
  - `org.springframework.boot.sql.init.dependency.AbstractBeansOfType*` (2, proposed): Detection of database initializers and of beans that depend on them; the port's InitializingDataSource orders the initialization.
  - `org.springframework.boot.sql.init.dependency.Database*` (2, proposed): Detection of database initializers and of beans that depend on them; the port's InitializingDataSource orders the initialization.
  - `org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitializationDetector` (1, proposed): Detection of database initializers and of beans that depend on them; the port's InitializingDataSource orders the initialization.
- **differs** (1)
  - `org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitialization` (1, proposed): Orders beans after the schema's initialization; the port's InitializingDataSource waits for it instead, as the schema work is asynchronous.

## spring-boot-test

### Gap `org.springframework.boot.test.context.PropertyMapping*`, planned in unplanned: Properties of test slice annotations (@PropertyMapping), for slices of one's own. (2)

- `org.springframework.boot.test.context`: `PropertyMapping`, `PropertyMapping.Skip`

### Gap `org.springframework.boot.test.context.assertj.AssertableWebApplicationContext`, planned in unplanned: Web application context runners (WebApplicationContextRunner). (1)

- `org.springframework.boot.test.context.assertj`: `AssertableWebApplicationContext`

### Gap `org.springframework.boot.test.context.runner.WebApplicationContextRunner`, planned in unplanned: Web application context runners (WebApplicationContextRunner). (1)

- `org.springframework.boot.test.context.runner`: `WebApplicationContextRunner`

### Gap `org.springframework.boot.test.json`, planned in unplanned: JSON testers (JacksonTester, BasicJsonTester, JsonContent assertions) and their slice. (8)

- `org.springframework.boot.test.json`: `AbstractJsonMarshalTester`, `AbstractJsonMarshalTester.FieldInitializer`, `BasicJsonTester`, `JacksonTester`, `JsonContent`, `JsonContentAssert`, `ObjectContent`, `ObjectContentAssert`

### Gap `org.springframework.boot.test.web.server.LocalManagementPort`, planned in roadmap/spring_boot_actuator.md: The management port, with a management server of its own. (1)

- `org.springframework.boot.test.web.server`: `LocalManagementPort`

### Found types with members missing (5)

- `org.springframework.boot.test.context.SpringBootTest`, 3 of 6: `classes`, `useMainMethod`, `value`
- `org.springframework.boot.test.context.SpringBootTest$WebEnvironment` (Dart `WebEnvironment`), 1 of 5: `isEmbedded`
- `org.springframework.boot.test.context.assertj.AssertableApplicationContext`, 1 of 1: `get`
- `org.springframework.boot.test.system.CapturedOutput`, 6 of 6: `charAt`, `getAll`, `getErr`, `getOut`, `length`, `subSequence`
- `org.springframework.boot.test.system.OutputCaptureExtension` (Dart `CapturedOutput`), 6 of 6: `afterAll`, `afterEach`, `beforeAll`, `beforeEach`, `resolveParameter`, `supportsParameter`

### Left out

- **generator** (6)
  - `org.springframework.boot.test.context.AnnotatedClassFinder` (1, proposed): Finds the @SpringBootConfiguration class; springBootTest takes the generated application.
  - `org.springframework.boot.test.context.SpringBootTestAotProcessor` (1, proposed): Ahead-of-time processing of tests; the generator writes the tests' code.
  - `org.springframework.boot.test.context.filter.annotation` (4, proposed): The type filters of test slices; the generator writes a slice's beans (DataTestSlice).
- **internal** (7)
  - `org.springframework.boot.test.context.ConfigDataApplicationContextInitializer` (1, proposed): Reads the config files into a plain test context; springBootTest and ApplicationContextRunner read them.
  - `org.springframework.boot.test.context.SpringBootContextLoader` (1, proposed): The JUnit test context plumbing; springBootTest and the generated @SpringBootTest classes start the context.
  - `org.springframework.boot.test.context.SpringBootTestContextBootstrapper` (1, proposed): The JUnit test context plumbing; springBootTest and the generated @SpringBootTest classes start the context.
  - `org.springframework.boot.test.context.runner.AbstractApplicationContextRunner*` (3, proposed): The base of Boot's runners; the port has ApplicationContextRunner.
  - `org.springframework.boot.test.util.ApplicationContextTestUtils` (1, proposed): Closes a context and its parents in tests.
- **jvm** (9)
  - `org.springframework.boot.test.context.FilteredClassLoader*` (4, proposed): Hides classes from a context runner (class path conditions).
  - `org.springframework.boot.test.json.GsonTester` (1, proposed): Gson, another Java JSON library.
  - `org.springframework.boot.test.json.JsonbTester` (1, proposed): JSON-B, another Java JSON API.
  - `org.springframework.boot.test.mock.web` (1, proposed): A mock servlet context.
  - `org.springframework.boot.test.web.htmlunit` (2, proposed): HtmlUnit, a Java headless browser.
- **differs** (17)
  - `org.springframework.boot.test.context.ReactiveWebMergedContextConfiguration` (1, proposed): Reactive web tests.
  - `org.springframework.boot.test.context.SpringBootTest$UseMainMethod` (1, proposed): springBootTest always takes the generated springApplication, which is what main runs.
  - `org.springframework.boot.test.context.TestComponent` (1, proposed): Test components left out of the scan, as @TestConfiguration; extra modules are passed to the SpringApplication.
  - `org.springframework.boot.test.context.TestConfiguration` (1, decided (framework/starters/core/spring_boot_starter_test/README.md)): No @TestConfiguration: extra modules are passed to the SpringApplication, or ApplicationContextRunner takes a part of the configuration.
  - `org.springframework.boot.test.context.assertj.ApplicationContextAssert*` (3, proposed): AssertJ assertions; the test starter has package:test matchers of beans.
  - `org.springframework.boot.test.context.assertj.AssertableReactiveWebApplicationContext` (1, proposed): Reactive web tests.
  - `org.springframework.boot.test.context.runner.ContextConsumer` (1, proposed): The runner takes a function of the context.
  - `org.springframework.boot.test.context.runner.ReactiveWebApplicationContextRunner` (1, proposed): Reactive web tests.
  - `org.springframework.boot.test.http.server.LocalTestWebServer*` (4, proposed): The local test server's base URI; springBootTest gives localServerPort.
  - `org.springframework.boot.test.util.TestPropertyValues*` (3, proposed): ApplicationContextRunner.withPropertyValues and springBootTest(properties) set the test's properties.

## spring-boot-test-autoconfigure

### Gap `org.springframework.boot.test.autoconfigure.json`, planned in unplanned: The JSON test slice (@JsonTest). (5)

- `org.springframework.boot.test.autoconfigure.json`: `AutoConfigureJson`, `AutoConfigureJsonTesters`, `ConditionalOnJsonTesters`, `JsonTest`, `JsonTesterFactoryBean`

### Property gaps (2)

- `spring.test.jsontesters.enabled` (Boolean, default `true`), planned in unplanned
- `spring.test.print-condition-evaluation-report` (Boolean, default `true`), planned in unplanned

### Left out

- **generator** (2)
  - `org.springframework.boot.test.autoconfigure.TestSliceTestContextBootstrapper` (1, proposed): The JUnit plumbing of test slices; the generator writes the slice (@DataTest).
  - `org.springframework.boot.test.autoconfigure.json.JsonMarshalTesterRuntimeHints` (1, proposed): Native image hints; the generator is the port's AOT.
- **internal** (1)
  - `org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureDataSourceInitialization` (1, proposed): The data source initialization of a slice; @DataTest runs the scripts and migrations.

## spring-boot-testcontainers

### Gap `org.springframework.boot.testcontainers.context.ImportTestcontainers`, planned in unplanned: @ImportTestcontainers: the containers of another class as beans. (1)

- `org.springframework.boot.testcontainers.context`: `ImportTestcontainers`

### Gap `org.springframework.boot.testcontainers.lifecycle.TestcontainersStartup`, planned in unplanned: Starting the containers one after another or in parallel (spring.testcontainers.beans.startup). (1)

- `org.springframework.boot.testcontainers.lifecycle`: `TestcontainersStartup`

### Gap `org.springframework.boot.testcontainers.service.connection.*`, planned in unplanned: The SPI of new kinds of service connections, and the SSL of a container's connection (PEM stores). (6)

- `org.springframework.boot.testcontainers.service.connection`: `ContainerConnectionDetailsFactory`, `ContainerConnectionDetailsFactory.ContainerConnectionDetails`, `ContainerConnectionSource`, `PemKeyStore`, `PemTrustStore`, `Ssl`

### Found types with members missing (1)

- `org.springframework.boot.testcontainers.service.connection.ServiceConnection`, 3 of 3: `name`, `type`, `value`

### Property gaps (2)

- `spring.testcontainers.beans.startup` (TestcontainersStartup, default `sequential`), planned in unplanned
- `spring.testcontainers.dynamic-property-registry-injection` (, default `fail`), planned in unplanned

### Auto-configurations (2), compared by their beans and properties

`TestcontainersPropertySourceAutoConfiguration`, `ServiceConnectionAutoConfiguration`

### Left out

- **internal** (2)
  - `org.springframework.boot.testcontainers.beans.TestcontainerBeanDefinition` (1, proposed): Marks a bean definition as a container's; the port's containers are fields of the test.
  - `org.springframework.boot.testcontainers.lifecycle.TestcontainersLifecycleApplicationContextInitializer` (1, proposed): Starts the container beans with the context; the port's containers start with the test (@Testcontainers).
- **jvm** (2)
  - `org.springframework.boot.testcontainers.service.connection.Jks*` (2, proposed): Java key stores (JKS) for a container's connection.

## spring-boot-transaction

### Gap `org.springframework.boot.transaction.autoconfigure.TransactionManagerCustomizer*`, planned in unplanned: Customizing the auto-configured transaction managers. (2)

- `org.springframework.boot.transaction.autoconfigure`: `TransactionManagerCustomizer`, `TransactionManagerCustomizers`

### Gap `org.springframework.boot.transaction.autoconfigure.TransactionProperties`, planned in unplanned: The transaction managers' settings (spring.transaction.*). (1)

- `org.springframework.boot.transaction.autoconfigure`: `TransactionProperties`

### Property gaps (1)

- `spring.transaction.default-timeout` (Duration), planned in unplanned

### Auto-configurations (3), compared by their beans and properties

`TransactionAutoConfiguration`, `TransactionManagerCustomizationAutoConfiguration`, `JtaAutoConfiguration`

### Left out

- **jvm** (1)
  - `spring.jta` (1, proposed): JTA, a Java API.
- **differs** (1)
  - `spring.transaction.rollback-on-commit-failure` (1, proposed): Not offered; Spring's default applies (AbstractPlatformTransactionManager's documentation).

## spring-boot-validation

### Property gaps (1)

- `spring.validation.method.adapt-constraint-violations` (Boolean, default `false`), planned in unplanned

### Auto-configurations (1), compared by their beans and properties

`ValidationAutoConfiguration`

### Left out

- **jvm** (1)
  - `org.springframework.boot.validation.autoconfigure.ValidationConfigurationCustomizer` (1, proposed): Bean Validation's Configuration (Jakarta Validation).
- **internal** (1)
  - `org.springframework.boot.validation.autoconfigure.ValidatorAdapter` (1, proposed): Adapts a Bean Validation validator to Spring's; the port's validator is its own.

## spring-boot-web-server

### Gap `org.springframework.boot.web.server.Http2`, planned in roadmap/spring_boot_starter_web.md: HTTP/2 (another server). (1)

- `org.springframework.boot.web.server`: `Http2`

### Gap `org.springframework.boot.web.server.Ssl$ServerNameSslBundle`, planned in roadmap/spring_boot_starter_web.md: SSL bundles by server name (SNI), with key stores and SSL bundles. (1)

- `org.springframework.boot.web.server`: `Ssl.ServerNameSslBundle`

### Gap `org.springframework.boot.web.server.WebServerSslBundle`, planned in roadmap/spring_boot_starter_web.md: The server's SSL bundle, with key stores and SSL bundles. (1)

- `org.springframework.boot.web.server`: `WebServerSslBundle`

### Gap `org.springframework.boot.web.server.context.WebServerPortFileWriter`, planned in unplanned: The port file, as the PID file. (1)

- `org.springframework.boot.web.server.context`: `WebServerPortFileWriter`

### Found types with members missing (10)

- `org.springframework.boot.web.server.Compression` (Dart `ServerCompressionSettings`), 5 of 11: `getAdditionalMimeTypes`, `getAllMimeTypes`, `getExcludedUserAgents`, `setAdditionalMimeTypes`, `setExcludedUserAgents`
- `org.springframework.boot.web.server.ConfigurableWebServerFactory`, 10 of 10: `setAddress`, `setCompression`, `setErrorPages`, `setForwardedRequestHeaders`, `setHttp2`, `setPort`, `setServerHeader`, `setShutdown`, `setSsl`, `setSslBundles`
- `org.springframework.boot.web.server.Cookie` (Dart `ServerSessionCookieSettings`), 4 of 16: `getMaxAge`, `getPartitioned`, `setMaxAge`, `setPartitioned`
- `org.springframework.boot.web.server.PortInUseException`, 3 of 4: `ifCausedBy`, `ifPortBindingException`, `throwIfPortBindingException`
- `org.springframework.boot.web.server.Ssl` (Dart `ServerSslSettings`), 31 of 43: `forBundle`, `getBundle`, `getCiphers`, `getEnabledProtocols`, `getKeyAlias`, `getKeyStore`, `getKeyStorePassword`, `getKeyStoreProvider`, `getKeyStoreType`, `getProtocol`, `getServerNameBundles`, `getTrustCertificatePrivateKey`, `getTrustStore`, `getTrustStorePassword`, `getTrustStoreProvider`, `getTrustStoreType`, `setBundle`, `setCiphers`, `setEnabledProtocols`, `setKeyAlias`, `setKeyStore`, `setKeyStorePassword`, `setKeyStoreProvider`, `setKeyStoreType`, `setProtocol`, `setServerNameBundles`, `setTrustCertificatePrivateKey`, `setTrustStore`, `setTrustStorePassword`, `setTrustStoreProvider`, `setTrustStoreType`
- `org.springframework.boot.web.server.Ssl$ClientAuth` (Dart `ClientAuth`), 1 of 4: `map`
- `org.springframework.boot.web.server.WebServer`, 2 of 5: `destroy`, `shutDownGracefully`
- `org.springframework.boot.web.server.autoconfigure.ServerProperties` (Dart `ServerSettings`), 7 of 19: `getHttp2`, `getMaxHttpRequestHeaderSize`, `getReactive`, `getServerHeader`, `getServlet`, `setMaxHttpRequestHeaderSize`, `setServerHeader`
- `org.springframework.boot.web.server.context.WebServerInitializedEvent`, 2 of 3: `getApplicationContext`, `getWebServer`
- `org.springframework.boot.web.server.servlet.Session` (Dart `ServerSessionSettings`), 7 of 10: `getSessionStoreDirectory`, `getStoreDir`, `getTrackingModes`, `isPersistent`, `setPersistent`, `setStoreDir`, `setTrackingModes`

### Property gaps (22)

- `server.compression.additional-mime-types` (String[], default `[]`), planned in roadmap/spring_boot_starter_web.md
- `server.compression.excluded-user-agents` (String[]), planned in roadmap/spring_boot_starter_web.md
- `server.http2.enabled` (Boolean, default `false`), planned in roadmap/spring_boot_starter_web.md
- `server.max-http-request-header-size` (DataSize, default `8KB`), planned in roadmap/spring_boot_starter_web.md
- `server.server-header` (String), planned in unplanned
- `server.servlet.session.cookie.max-age` (Duration), planned in unplanned
- `server.servlet.session.cookie.partitioned` (Boolean), planned in unplanned
- `server.ssl.bundle` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.ciphers` (String[]), planned in unplanned
- `server.ssl.enabled-protocols` (String[]), planned in unplanned
- `server.ssl.key-alias` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.key-store` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.key-store-password` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.key-store-provider` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.key-store-type` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.protocol` (String, default `TLS`), planned in unplanned
- `server.ssl.server-name-bundles` (List<Ssl$ServerNameSslBundle>), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.trust-certificate-private-key` (String), planned in unplanned
- `server.ssl.trust-store` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.trust-store-password` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.trust-store-provider` (String), planned in roadmap/spring_boot_starter_web.md
- `server.ssl.trust-store-type` (String), planned in roadmap/spring_boot_starter_web.md

### Properties the port names otherwise (8)

- `server.servlet.context-path`: `server.servlet.context-path` is `server.context-path` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.domain`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.http-only`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.name`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.path`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.same-site`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.cookie.secure`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.
- `server.servlet.session.timeout`: `server.servlet.session` is `server.session` (decided (docs/configuration.md)): There is no servlet container.

### Left out

- **internal** (15)
  - `org.springframework.boot.web.server.AbstractConfigurableWebServerFactory*` (2, proposed): The base of Boot's server factories; the web starter's own.
  - `org.springframework.boot.web.server.Cookie$SameSite` (1, proposed): The SameSite values of server.session.cookie.same-site, read by the web starter.
  - `org.springframework.boot.web.server.ForwardedRequestHeaders` (1, proposed): The forwarded headers' settings; the web starter's ServerForwardedHeaderSettings.
  - `org.springframework.boot.web.server.GracefulShutdown*` (2, proposed): The graceful shutdown's callback and result; the web starter's server.shutdown.
  - `org.springframework.boot.web.server.MimeMappings*` (2, proposed): The MIME types by extension; the web starter's server.mime-mappings.*.
  - `org.springframework.boot.web.server.WebServerFactoryCustomizerBeanPostProcessor` (1, proposed): Applies the WebServerFactoryCustomizer beans; the web starter applies them itself.
  - `org.springframework.boot.web.server.autoconfigure.ConditionalOnForwardedHeaderStrategy` (1, proposed): Boot's adapters and conditions of the server properties; the web starter's own.
  - `org.springframework.boot.web.server.autoconfigure.ServerPropertyAdapters` (1, proposed): Boot's adapters and conditions of the server properties; the web starter's own.
  - `org.springframework.boot.web.server.context.MissingWebServerFactoryBeanException` (1, proposed): Boot's server lifecycle, port publication and missing-factory error; the web starter's WebServerStartStopLifecycle and local.server.port.
  - `org.springframework.boot.web.server.context.ServerPortInfoApplicationContextInitializer` (1, proposed): Boot's server lifecycle, port publication and missing-factory error; the web starter's WebServerStartStopLifecycle and local.server.port.
  - `org.springframework.boot.web.server.context.WebServerGracefulShutdownLifecycle` (1, proposed): Boot's server lifecycle, port publication and missing-factory error; the web starter's WebServerStartStopLifecycle and local.server.port.
  - `org.springframework.boot.web.server.servlet.ContextPath` (1, proposed): The servlet context path; the web starter's server.context-path.
- **jvm** (38)
  - `org.springframework.boot.web.server.autoconfigure.ServerProperties$Encoding` (1, proposed): The servlet container's character encodings (server.servlet.encoding.*).
  - `org.springframework.boot.web.server.autoconfigure.servlet` (3, proposed): Servlet web server configuration.
  - `org.springframework.boot.web.server.servlet.*Servlet*` (11, proposed): Servlet web server factories, JSP, listeners and document roots.
  - `org.springframework.boot.web.server.servlet.CookieSameSiteSupplier` (1, proposed): SameSite of the servlet container's cookies.
  - `org.springframework.boot.web.server.servlet.DocumentRoot` (1, proposed): Servlet web server factories, JSP, listeners and document roots.
  - `org.springframework.boot.web.server.servlet.Jsp` (1, proposed): JSP.
  - `org.springframework.boot.web.server.servlet.Session$SessionTrackingMode` (1, proposed): Servlet session tracking modes (cookie, URL, SSL).
  - `org.springframework.boot.web.server.servlet.SessionStoreDirectory` (1, proposed): Sessions the servlet container keeps across restarts.
  - `org.springframework.boot.web.server.servlet.WebListener*` (2, proposed): Servlet web server factories, JSP, listeners and document roots.
  - `server.servlet` (10, proposed): The servlet container's settings.
  - `server.servlet.jsp` (3, proposed): JSP.
  - `server.servlet.session.persistent` (1, proposed): Sessions the servlet container keeps across restarts.
  - `server.servlet.session.store-dir` (1, proposed): Sessions the servlet container keeps across restarts.
  - `server.servlet.session.tracking-modes` (1, proposed): Servlet session tracking modes (cookie, URL, SSL).
- **differs** (23)
  - `org.springframework.boot.web.server.autoconfigure.ServerProperties$Reactive*` (2, proposed): The reactive server's settings.
  - `org.springframework.boot.web.server.autoconfigure.ServerProperties$Servlet` (1, decided (docs/configuration.md)): The servlet container's settings; the context path and the sessions are server.context-path and server.session.*.
  - `org.springframework.boot.web.server.autoconfigure.reactive` (2, proposed): Reactive web server configuration.
  - `org.springframework.boot.web.server.context.*WebServerApplicationContext` (2, proposed): A context that owns its web server; the WebServer bean and WebServerInitializedEvent give it.
  - `org.springframework.boot.web.server.reactive` (3, proposed): Reactive web servers.
  - `org.springframework.boot.web.server.reactive.context` (3, proposed): Reactive web server contexts.
  - `server.reactive` (10, proposed): The reactive web stack.

## spring-boot-web-server-test

### Left out

- **differs** (1)
  - `org.springframework.boot.web.server.test.AutoConfigureWebServer` (1, proposed): springBootTest(webEnvironment) chooses whether the server starts.

## spring-boot-webmvc

### Gap `org.springframework.boot.webmvc.autoconfigure.ResourceHandlerRegistrationCustomizer`, planned in unplanned: Customizing the static resources' registration. (1)

- `org.springframework.boot.webmvc.autoconfigure`: `ResourceHandlerRegistrationCustomizer`

### Gap `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$Contentnegotiation`, planned in unplanned: Content negotiation by a request parameter and extra media types (spring.mvc.contentnegotiation.*). (1)

- `org.springframework.boot.webmvc.autoconfigure`: `WebMvcProperties.Contentnegotiation`

### Gap `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$Format`, planned in unplanned: Date and time formats of web parameters (spring.mvc.format.*). (1)

- `org.springframework.boot.webmvc.autoconfigure`: `WebMvcProperties.Format`

### Gap `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$View`, planned in roadmap/spring_boot_starter_web.md: View names' prefix and suffix; the web roadmap leaves views "to investigate". (1)

- `org.springframework.boot.webmvc.autoconfigure`: `WebMvcProperties.View`

### Gap `org.springframework.boot.webmvc.autoconfigure.WebMvcRegistrations`, planned in unplanned: Replacing Web MVC's handler mapping, handler adapter or exception resolver. (1)

- `org.springframework.boot.webmvc.autoconfigure`: `WebMvcRegistrations`

### Gap `org.springframework.boot.webmvc.autoconfigure.actuate.web.ManagementErrorEndpoint`, planned in roadmap/spring_boot_actuator.md: The error endpoint of a management server of its own. (1)

- `org.springframework.boot.webmvc.autoconfigure.actuate.web`: `ManagementErrorEndpoint`

### Found types with members missing (1)

- `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties` (Dart `MvcSettings`), 17 of 23: `getContentnegotiation`, `getFormat`, `getMessageCodesResolverFormat`, `getProblemdetails`, `getServlet`, `getView`, `getWebjarsPathPattern`, `isDispatchOptionsRequest`, `isDispatchTraceRequest`, `isLogResolvedException`, `isPublishRequestHandledEvents`, `setDispatchOptionsRequest`, `setDispatchTraceRequest`, `setLogResolvedException`, `setMessageCodesResolverFormat`, `setPublishRequestHandledEvents`, `setWebjarsPathPattern`

### Property gaps (14)

- `spring.mvc.contentnegotiation.default-content-types` (List<MediaType>), planned in unplanned
- `spring.mvc.contentnegotiation.favor-parameter` (Boolean, default `false`), planned in unplanned
- `spring.mvc.contentnegotiation.media-types` (Map<String,MediaType>), planned in unplanned
- `spring.mvc.contentnegotiation.parameter-name` (String), planned in unplanned
- `spring.mvc.format.date` (String), planned in unplanned
- `spring.mvc.format.date-time` (String), planned in unplanned
- `spring.mvc.format.time` (String), planned in unplanned
- `spring.mvc.hiddenmethod.filter.enabled` (Boolean, default `false`), planned in unplanned
- `spring.mvc.log-resolved-exception` (Boolean, default `false`), planned in unplanned
- `spring.mvc.message-codes-resolver-format` (DefaultMessageCodesResolver$Format), planned in unplanned
- `spring.mvc.publish-request-handled-events` (Boolean, default `true`), planned in unplanned
- `spring.mvc.view.prefix` (String), planned in roadmap/spring_boot_starter_web.md
- `spring.mvc.view.suffix` (String), planned in roadmap/spring_boot_starter_web.md
- `spring.mvc.webjars-path-pattern` (String, default `/webjars/**`), planned in roadmap/spring_boot_starter_web.md

### Auto-configurations (6), compared by their beans and properties

`DispatcherServletAutoConfiguration`, `WebMvcAutoConfiguration`, `WebMvcObservationAutoConfiguration`, `WebMvcHealthEndpointExtensionAutoConfiguration`, `WebMvcMappingsAutoConfiguration`, `ErrorMvcAutoConfiguration`

### Left out

- **internal** (7)
  - `org.springframework.boot.webmvc.actuate.endpoint.web` (6, proposed): Handler mappings of the endpoints in Web MVC; the actuator starter's WebEndpointHandlerMapping answers them.
  - `org.springframework.boot.webmvc.autoconfigure.actuate.web.WebMvcEndpointManagementContextConfiguration` (1, proposed): The endpoints' handler mapping in Web MVC; the actuator starter's own.
- **differs** (19)
  - `org.springframework.boot.webmvc.actuate.web.mappings` (7, decided (framework/starters/ops/spring_boot_starter_actuator/README.md)): The mappings endpoint in Web MVC's shape; the port answers in WebFlux's shape (dispatcherHandlers).
  - `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$MatchingStrategy` (1, proposed): Ant path matching beside PathPattern; the port has one path model (PathPattern).
  - `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$Problemdetails` (1, decided (docs/configuration.md)): Errors are always ProblemDetail.
  - `org.springframework.boot.webmvc.autoconfigure.error` (6, decided (framework/starters/web/spring_boot_starter_web/README.md)): The /error controller and error views; errors are ProblemDetail, with no /error endpoint and no ErrorController.
  - `org.springframework.boot.webmvc.error` (3, decided (framework/starters/web/spring_boot_starter_web/README.md)): Error attributes and ErrorController; errors are ProblemDetail, with no /error endpoint and no ErrorController.
  - `spring.mvc.problemdetails` (1, decided (docs/configuration.md)): Errors are always ProblemDetail.
- **jvm** (13)
  - `org.springframework.boot.webmvc.autoconfigure.DispatcherServlet*` (5, proposed): The DispatcherServlet and its servlet registration.
  - `org.springframework.boot.webmvc.autoconfigure.JspTemplateAvailabilityProvider` (1, proposed): JSP.
  - `org.springframework.boot.webmvc.autoconfigure.WebMvcProperties$Servlet` (1, proposed): The DispatcherServlet's settings.
  - `spring.mvc.dispatch-options-request` (1, proposed): Whether the DispatcherServlet's doService gets OPTIONS requests.
  - `spring.mvc.dispatch-trace-request` (1, proposed): Whether the DispatcherServlet's doService gets TRACE requests.
  - `spring.mvc.formcontent` (2, proposed): FormContentFilter, form bodies of PUT, PATCH and DELETE as servlet request parameters.
  - `spring.mvc.servlet` (2, proposed): The DispatcherServlet's settings.

## spring-boot-webmvc-test

### Gap `org.springframework.boot.webmvc.test.autoconfigure.*`, planned in roadmap/spring_boot_starter_web.md: The Web MVC test slice (@WebMvcTest). (2)

- `org.springframework.boot.webmvc.test.autoconfigure`: `AutoConfigureWebMvc`, `WebMvcTest`

### Gap `org.springframework.boot.webmvc.test.autoconfigure.MockMvcPrint`, planned in unplanned: Printing the exchanges of MockMvc on failure (spring.test.mockmvc.print). (1)

- `org.springframework.boot.webmvc.test.autoconfigure`: `MockMvcPrint`

### Found types with members missing (1)

- `org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc`, 4 of 4: `addFilters`, `htmlUnit`, `print`, `printOnlyOnFailure`

### Property gaps (2)

- `spring.test.mockmvc.print` (MockMvcPrint, default `default`), planned in unplanned
- `spring.test.mockmvc.print-only-on-failure` (Boolean, default `true`), planned in unplanned

### Left out

- **jvm** (7)
  - `org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc$HtmlUnit` (1, proposed): HtmlUnit, a Java headless browser.
  - `org.springframework.boot.webmvc.test.autoconfigure.*HtmlUnit*` (1, proposed): HtmlUnit and Selenium, Java browsers.
  - `org.springframework.boot.webmvc.test.autoconfigure.WebDriver*` (2, proposed): HtmlUnit and Selenium, Java browsers.
  - `spring.test.mockmvc.htmlunit` (3, proposed): HtmlUnit and Selenium, Java browsers.
- **differs** (3)
  - `org.springframework.boot.webmvc.test.autoconfigure.*MockMvcBuilderCustomizer` (2, proposed): MockMvc is ready-made (app.mockMvc, or an injected MockMvc); no builder to customize.
  - `spring.test.mockmvc.add-filters` (1, proposed): MockMvc always runs the filters.

## spring-boot-websocket

### Auto-configurations (1), compared by their beans and properties

`WebSocketMessagingAutoConfiguration`

### Left out

- **jvm** (1)
  - `spring.websocket.messaging.preferred-json-mapper` (1, proposed): Choosing a Java JSON library (Jackson, Gson, JSON-B).
