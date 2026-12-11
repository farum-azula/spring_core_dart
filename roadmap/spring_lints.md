# spring_lints (planned: the first patch after 0.12.0)

Decided by the owner on 11 December 2026: our own analyzer plugin. It
comes first after 0.12.0, before passkeys and crypto. All of Spring is
then run through it, and every package, example and tool is brought in
line (the quick fixes and `dart fix` do most of the work). It is
built on `analysis_server_plugin` (Dart team, Dart 3.10+) and enabled in
an application's `analysis_options.yaml`:

```yaml
plugins:
  spring_lints: ^0.13.0
```

Every rule can be switched on or off, and its severity set, under
`diagnostics:`. Every rule that can be fixed has a quick fix, so
`dart fix` applies it. The plugin works in every editor and in
`dart analyze` (CI), not only in Zed's `dart_spring` language server.
Checks that need the whole program (the bean graph) stay in the build.

## Rules the owner asked for

- **Trailing commas.** We still have to decide *when* a trailing comma is
  required and when it is not: it does not look right everywhere. The
  rule must agree with the tall-style formatter (Dart 3.7+ adds and
  removes trailing commas by itself; `formatter: trailing_commas:
  preserve` keeps them), not fight it.
- **Fields declared the new way:** primary constructors,
  `class Point(final int x, final int y)`. Today the code almost
  everywhere does it the old way, so the rule needs a quick fix that
  converts a class, and the framework's own code migrates with it.
- **Required bodies (opt-in):**
  - methods with a block body, never `=>`. The core lints have only the
    opposite (`prefer_expression_function_bodies`);
  - `if`, `for` and `while` with braces. Check what
    `curly_braces_in_flow_control_structures` already covers, and reuse
    it rather than duplicate it.
- **Sorted annotations (very important, opt-in):** the annotations above
  a class, method, field or parameter are sorted from the shortest to the
  longest, with a quick fix that sorts them.
- **More to come:** the owner is still thinking. The SpEL checks and the
  other checks of the `dart_spring` language server can move here.
