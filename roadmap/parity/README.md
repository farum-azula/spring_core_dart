# Spring parity inventory

Written by `dart run tool/spring_inventory/bin/spring_inventory.dart` on 2026-12-10 from the jars on Maven Central; not edited by hand. The decisions are in [tool/spring_inventory/scope.yaml](../../tool/spring_inventory/scope.yaml) and its `scope/` files, the procedure in [roadmap/spring_parity.md](../spring_parity.md) and [the tool](../../tool/spring_inventory/README.md).

"Found" means a Dart type of the same name exists (or of the name scope.yaml gives, or one whose documentation names the Spring type), and a member of the same name, getters and setters without `get`, `set` and `is`, case and underscores aside. It shows that nothing is skipped without a decision, not that it behaves like Spring: the differential tests show that, where they exist. "Gaps" are missing and to be ported, with their plan; "untriaged" are missing and no rule says what they are yet. Deprecated types, members and properties are not counted (the port takes their replacements), nor constructors (Dart has named parameters where Java has overloads), nor auto-configurations (compared by their beans and properties).

| Project | Version | Artifacts compared / out / undecided | Types found / in scope | Type gaps | Types untriaged | Members missing / compared | Properties present / in scope | Renamed | Property gaps | Properties untriaged | Defaults differing, unexplained |
|---|---|---|---|---|---|---|---|---|---|---|---|
| [Spring Framework](spring-framework.md) | 7.1.0 | 13 / 9 / 0 | 684 / 1350 (50.7 %) | 666 | 0 | 2533 / 4497 | 0 / 0 (-) | 0 | 0 | 0 | 0 |
| [Spring Boot](spring-boot.md) | 4.2.0 | 43 / 274 / 0 | 241 / 637 (37.8 %) | 396 | 0 | 594 / 1230 | 218 / 533 (40.9 %) | 46 | 315 | 0 | 3 |
| [Spring Security](spring-security.md) | 7.2.0 | 14 / 11 / 0 | 376 / 919 (40.9 %) | 543 | 0 | 557 / 1510 | 0 / 0 (-) | 0 | 0 | 0 | 0 |
| [Spring Data](spring-data.md) | 2026.1.0 | 9 / 8 / 0 | 120 / 1843 (6.5 %) | 1723 | 0 | 460 / 695 | 0 / 0 (-) | 0 | 0 | 0 | 0 |
| [Spring Session](spring-session.md) | 4.2.0 | 3 / 0 / 0 | 4 / 53 (7.5 %) | 49 | 0 | 13 / 30 | 0 / 0 (-) | 0 | 0 | 0 | 0 |
| [Spring AI](spring-ai.md) | 2.1.0 | 58 / 125 / 0 | 667 / 716 (93.2 %) | 49 | 0 | 1323 / 3846 | 453 / 523 (86.6 %) | 33 | 70 | 0 | 0 |
| [MCP Java SDK](mcp-java-sdk.md) | 2.2.0 | 1 / 4 / 0 | 151 / 176 (85.8 %) | 25 | 0 | 383 / 809 | 0 / 0 (-) | 0 | 0 | 0 | 0 |
| [MCP Security (Spring AI community)](mcp-security.md) | 0.1.15 | 5 / 2 / 0 | 1 / 51 (2.0 %) | 50 | 0 | 2 / 3 | 1 / 4 (25.0 %) | 1 | 3 | 0 | 0 |

## Waiting for the owner

Artifacts without a decision: 0. Decisions to leave something out that are proposed, not decided: 2222. Gaps (to be ported): 717 rules. Each project page lists them.
