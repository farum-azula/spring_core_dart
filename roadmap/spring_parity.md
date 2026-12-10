# Parity with Spring

Which version of Spring each package follows, and how the gap to
Spring's latest releases is found before every release.

## Why this file exists

Until December 2026 the reviews went from the port to Spring: a feature
of the port was checked against Spring's documentation of that feature.
That way finds a difference in what was ported, never what Spring added,
renamed, removed or changed by default elsewhere. A "follows Spring 7.1"
line was written from what was ported, not from 7.1's whole list of
changes. On 1 December 2026 the first check the other way (Spring's
release notes against the port) found changes from Spring 7.0 and Boot
4.0 a year old next to those of the releases of 19 and 20 November 2026;
they are [release 0.11.1](release_0_11_1.md).

## Before every release

0. Run the inventory
   ([tool/spring_inventory](../tool/spring_inventory/README.md)) for the
   versions in the table: every artifact of every project needs a
   decision in its `scope.yaml`, and [roadmap/parity/](parity/README.md)
   lists what is missing. Release notes say what changed; the inventory
   says what exists, including what no release note mentions and what
   lives in a project of its own (MCP Security).
1. For every Spring project below, read the release notes and the
   "What's New" (and the Boot configuration changelog) of every version
   after the one in the table up to the latest, GA and milestones:
   added, renamed, removed, deprecated, changed defaults.
2. For every change: the port has it, differs on purpose (the README
   says so), misses it, or has an outdated name, behaviour or default.
   What freezes with an API (a member of an interface, an enum value, a
   property name, a package name) is aligned before 1.0.
3. The AI providers' changelogs and API version notes (Anthropic, OpenAI,
   Google Gemini, Ollama, Mistral AI, DeepSeek), the MCP specification's
   revisions and the A2UI protocol and packages, for what breaks a call
   at run time.
4. The table below gets the versions checked and the date.

Spring releases its minor versions every six months, in May and in
November; the providers change every few weeks.

## Versions followed

Checked 10 December 2026: Spring released nothing after the releases of
19 and 20 November, so the versions are still those 0.11.1 follows (MCP
Security, in [parity/](parity/README.md), moved to 0.1.15).

| Package | Spring project | Version |
|---|---|---|
| spring_core_dart | Spring Framework | 7.1.0 |
| spring_boot_dart | Spring Boot | 4.2.0 |
| spring_web_dart | Spring Framework (web, HTTP clients) | 7.1.0 |
| spring_boot_starter_web | Spring Framework (Web MVC), Spring Boot | 7.1.0, 4.2.0 |
| spring_boot_starter_restclient | Spring Boot (HTTP clients) | 4.2.0 |
| spring_boot_starter_websocket | Spring Framework (WebSocket) | 7.1.0 |
| spring_boot_starter_scheduling | Spring Framework (scheduling), Spring Boot | 7.1.0, 4.2.0 |
| spring_boot_starter_cache | Spring Framework (cache), Spring Boot | 7.1.0, 4.2.0 |
| spring_boot_actuator, spring_boot_starter_actuator | Spring Boot Actuator | 4.2.0 |
| spring_boot_starter_test | Spring Framework (test), Spring Boot (test) | 7.1.0, 4.2.0 |
| spring_boot_starter_logging | Spring Boot (logging) | 4.2.0 |
| spring_core_dart_generator | Spring Framework (AOT), Spring Boot (configuration processor) | 7.1.0, 4.2.0 |
| spring_security_core | Spring Security | 7.2.0 |
| spring_boot_starter_security | Spring Security, Spring Boot | 7.2.0, 4.2.0 |
| spring_boot_starter_oauth2_client | Spring Security (OAuth2 client) | 7.2.0 |
| spring_boot_starter_flutter_security | Spring Security (OAuth2 client names) | 7.2.0 |
| spring_boot_starter_data | Spring Data (Commons, Relational), Spring Framework (transactions, JDBC) | 2026.1, 7.1.0 |
| spring_boot_starter_supabase | Spring Security (resource server), Spring Boot | 7.2.0, 4.2.0 |
| spring_boot_starter_ai | Spring AI; MCP | 2.1.0; 2026-07-28 |
| spring_boot_starter_flutter_ai | A2UI | protocol v1.0 |

The Flutter starters (the Flutter starter, Material, Cupertino,
navigation, scene, signals) and spring_search_dart have no Spring
counterpart.
