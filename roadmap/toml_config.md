# TOML config files

The owner, 6 December 2026: config files in TOML, next to `.properties`
and YAML, because YAML's meaning hangs on counting spaces. Not started; no
release named.

Spring Boot reads `.properties` and YAML only: TOML is a feature of our
own, and the docs say so.

## What it is

`application.toml` and `application-<profile>.toml`, in `lib/resources/`
and `config/`, give the same flat keys the other two formats give:

```toml
[spring.flutter.debug.console]
enabled = true
panes = ["logs", "commands"]

[spring.flutter.theme.styles.save-button]
radius = 5
fill = { color = "green", alpha = "20%" }
```

is `spring.flutter.debug.console.enabled=true`,
`spring.flutter.debug.console.panes[0]=logs`, and so on. Nothing else of
the environment changes: the order of the sources, the profiles, relaxed
names and placeholders work as for the other files. Existing YAML and
`.properties` files keep working; nothing has to move.

## What it takes

1. **A parser of TOML 1.0 of our own**, in `spring_core_dart`: no package
   of the Dart or Flutter teams reads TOML, and the runtime packages
   depend on no other (see the rules in [README.md](README.md)). Its tests
   are the specification's examples and the `toml-test` suite's valid and
   invalid files; a broken file fails the start naming the file, the line
   and the column.
2. **`TomlPropertySourceLoader`** (`fileExtensions: ['toml']`), beside
   `PropertiesPropertySourceLoader` and `YamlPropertySourceLoader`, and
   `SpringApplication` using it as it uses those two (today it always uses
   only the two built-in loaders). Arrays of tables become indexed keys
   (`servers[0].host`), dates keep their TOML text. When one place holds
   the same file in two formats (`application.yml` and
   `application.toml`), a fixed order decides, written in the docs.
3. **The generator reads TOML wherever it reads YAML** at build time: the
   build switches (which modules go into the build), the `--dart-define`
   keys, the SEO and the web page loader, the actuator, the asset check,
   the data schemas, the key files. A test builds the same application
   from a YAML file and from a TOML file and compares what it generated:
   a module switched on in TOML must be in the build as from YAML.
4. **Themes and styles in TOML.** TOML has no anchors or merge keys
   (`&box`, `<<: *box`): a style needs an inheritance of its own
   (`extends = "primary-button"`), if themes do not have one for styles yet;
   check before designing it.
5. **Editor support:** the `dart_spring` language server completes and
   checks keys in `.toml` files as it does in YAML and `.properties`
   ([editor_extensions.md](editor_extensions.md)).
6. **Docs:** a section on config file formats in
   [docs/configuration.md](../docs/configuration.md), every example of a
   key also shown in TOML where it helps, the theme guide's styles.
