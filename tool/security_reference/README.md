# security_reference

The Spring side of the security verification
([roadmap/security_verification.md](../../roadmap/security_verification.md)):
a Spring Boot application (Spring Security 7, Java 21, Maven) the Dart
security packages are compared with.

```sh
cd tool/security_reference
mvn -q -DskipTests package
run() { java -Dloader.main=dev.farumazula.reference.$1 -cp target/security-reference-0.0.0.jar \
  org.springframework.boot.loader.launch.PropertiesLauncher "${@:2}"; }
```

## The requests of the differential test

`framework/starters/security/spring_boot_starter_security/test/differential_test.dart` starts the jar
three times: as it is (the rules of `ReferenceApplication`), with the
profile `oauth2` (`OAuth2LoginReference`: `oauth2Login()` with one
registration, `fake`, from `application-oauth2.properties`, and the
OpenID Connect logout) and with the profile `dpop`
(`DPoPResourceServerReference`: Spring Boot's resource server chain with
`dPoP()`). For the last two the test starts its fake OpenID Connect
provider first and passes its address
(`--spring.security.oauth2.client.provider.fake.issuer-uri=...`, which
Spring discovers at startup, or
`--spring.security.oauth2.resourceserver.jwt.jwk-set-uri=...`). The Dart
applications get the same requests.

## Authorities

The group `authorities` of the differential test starts the jar with the
profile `authorities` (`AuthoritiesReference`: the role and authority
rules of `authorizeHttpRequests`, `hasAllAuthorities` and `hasAllRoles`
included, and method security with `@PreAuthorize`, `@Secured` and the
JSR-250 annotations, `@EnableMethodSecurity(securedEnabled = true,
jsr250Enabled = true)`, over a role hierarchy that gives permissions that
are no roles), once with the default JWT authorities (`SCOPE_`) and once
with `authorities-claim-name=roles` and `authority-prefix=ROLE_`. Its Dart
twin is `framework/starters/security/spring_boot_starter_security/test/app/authorities_reference`.
HTTP Basic users and HS256 bearer tokens (the shared secret of both
sides) call every rule and method; the statuses must match. The answers
that differ on purpose are listed in the test: an empty `@Secured` and an
expression giving `null` let the call through in Spring and not here, and
Spring Security 7 gives every password login `FACTOR_PASSWORD`
(multi-factor authentication, not in the Dart packages).

The application is built on Spring Boot 4.2.0 (Spring Framework 7.1.0,
Spring Security 7.2.0), the versions the Dart packages follow
([roadmap/spring_parity.md](../../roadmap/spring_parity.md)); every
differential test passed against it on 1 December 2026.

## Flyway's checksums

Flyway (the version Spring Boot manages) writes the checksums of
migration files; the data starter's migrations must give the same
(`framework/starters/data/spring_boot_starter_data/test/schema/flyway_checksums_test.dart`), so a
history Flyway wrote goes on there:

```sh
run FlywayChecksums write ../../framework/starters/data/spring_boot_starter_data/test/vectors/flyway_checksums.json
```

## Static resources

`framework/starters/web/spring_boot_starter_web/test/static_resources_differential_test.dart`
starts the jar with the profile `static` (`StaticResourcesReference`: every
request permitted, Spring Security's headers off) and
`--spring.web.resources.static-locations=file:<dir>/`, a directory the test
writes; the Dart application serves the same directory. Statuses and the
headers of the answers are compared request by request; the paths that try
to leave the directory must be refused by both, and the differences that
are on purpose are listed in the test with their reason.

## Actuator

`framework/starters/ops/spring_boot_starter_actuator/test/actuator_differential_test.dart` starts
the jar with the profile `actuator` (`ActuatorReference`: Spring Boot
Actuator's `health` and `info`, the probes at `/livez` and `/readyz`, all
permitted through a chain matched with `EndpointRequest`; the settings are
in `application-actuator.properties`). The other profiles have no
endpoint (`management.endpoints.access.default=none`). The Dart
application gets the same `management.*` settings and the same requests;
the statuses, the media types and the JSON are compared, with the disk's
sizes, the hosts of the links, Spring Boot's `ssl` indicator and the Dart
application's own indicator left out.

## Password hashes, both ways

Spring writes hashes with its encoders (Argon2, PBKDF2, scrypt with
`defaultsForSpringSecurity_v5_8`, and the delegating encoder); the Dart tests
check them (`framework/core/spring_security_core/test/password_encoder_test.dart`):

```sh
run PasswordVectors write ../../framework/core/spring_security_core/test/vectors/spring_password_hashes.json
```

The Dart encoders write hashes; Spring checks them (every line `ok`):

```sh
(cd ../../framework/core/spring_security_core && dart run test/vectors/write_password_hashes.dart \
  test/vectors/dart_password_hashes.json)
run PasswordVectors check ../../framework/core/spring_security_core/test/vectors/dart_password_hashes.json
```

What the comparison found so far:

- Spring Security 7 never matches an empty password (it still hashes one):
  the Dart encoders do the same.
- Spring's delegating encoder writes `{bcrypt}`, which the Dart side does
  not check (no vetted BCrypt): it fails with an error saying so; Dart writes
  `{argon2}`, which Spring checks.
