# spring_inventory

The inventory of Spring against the port
([roadmap/spring_parity.md](../../roadmap/spring_parity.md)). Reading
release notes finds what a release note says; the inventory reads the
jars themselves, so nothing of the Spring versions the port follows is
skipped without a decision.

```sh
dart run tool/spring_inventory/bin/spring_inventory.dart          # writes roadmap/parity/
dart run tool/spring_inventory/bin/spring_inventory.dart --list   # every artifact and its decision
```

It needs Java 21 or later on the `PATH` and Maven Central; the jars stay in
`.dart_tool/spring_inventory/`.

## What it does

1. **Every artifact.** The BOM of each project in [scope.yaml](scope.yaml)
   (Spring Framework, Boot, Security, Data, Session, AI, the MCP Java SDK)
   lists its artifacts, or the project lists them (MCP Security). Each one
   needs a decision in `scope.yaml`: in, or out with the reason.
2. **Their public API.** [java/Extractor.java](java/Extractor.java) reads
   the jars of the artifacts that are in, with the ASM that spring-core
   repackages: every public type, its public and protected methods and
   fields, the configuration metadata
   (`META-INF/spring-configuration-metadata.json`) and the
   auto-configurations.
3. **The port's public API.** The analyzer parses what the public
   libraries of the packages in `dart_packages` export (`show` and `hide`
   applied, parts included), with each type's members, its supertypes'
   and its extensions'; the property keys come from each package's
   `lib/spring_gen/spring_metadata.json`.
4. **The comparison**, written to [roadmap/parity/](../../roadmap/parity/):
   for each project, how many types, members and properties are found,
   missing or left out, and the lists.

## What "found" means

A type is found when the port has a Dart type that:
- has the name `scope.yaml` gives (`names`, with `*` patterns), or
- names the Spring type in its documentation (`Spring (Java): \`HttpSecurity\``,
  the convention of the port's doc comments), or
- has the same simple name (for a nested type, `OuterInner`, or `Inner`
  when that is not a common name such as `Builder`).

A member is found when the Dart type, its supertypes or its extensions
have one of the same name. The comparison ignores case and underscores,
and getters and setters lose their `get`, `set` and `is`. A property is
found when the port has its key, list indexes and map keys aside.

Found shows that nothing is skipped silently; it does not show that the
port behaves like Spring. The differential tests show that, where they
exist (`tool/security_reference`).

The comparison leaves some things out on purpose:
- deprecated types, members and properties: the port takes their
  replacements;
- constructors: Dart has named parameters where Java has overloads;
- auto-configurations: they are listed, to be compared by their beans and
  properties.

## Decisions

A decision with `decided:` is the owner's, and says where it is written.
`fact: true` marks what has no API by nature, such as a starter that only
brings dependencies. Any other decision is proposed and waits for the
owner; the report counts them.
