# Debug Tour

A small notes app with every Flutter-side starter at once, built with
every debug tool in it. Its test opens each tool and fails on any Flutter
error, so a tab, a theme or an overlay that breaks with some starter is
caught before an app finds it.

| Starter | What the app has of it |
|---|---|
| `spring_boot_starter_flutter` | `SpringApplicationWidget`, Spring widgets, the debug panel, the console, the frame meter |
| `spring_boot_starter_flutter_material` | `spring.flutter.app.type: material`: the `MaterialApp` |
| `spring_boot_starter_flutter_navigation` | two screens with their own addresses: `/` and `/assistant` |
| `spring_boot_starter_flutter_signals` | the notes as followed state (`@Signal`, `@Computed`) |
| `spring_boot_starter_data` | the `notes` table: an entity, a repository and a migration on SQLite |
| `spring_boot_starter_ai` | a chat model of the app's own that needs no network (`LocalChatModel`) |
| `spring_boot_starter_flutter_ai` | a component the model may answer with (`A2uiComponent`) and the conversation |
| `spring_boot_starter_logging` | the log buffer the Logs tab and the console's `logs` pane read |

## The debug tools in the build

`lib/resources/application.yml` puts every debug tool in the build: the
panel and each tab with a switch of its own (frame meter, motion, Flutter
tools, isolates, timeline, network, log export, graph, the Signals tab),
the console with every segment and every pane (`segments: ['*']`,
`panes: ['*']`), and a light debug theme, `paper`, beside the built-in
`default`. These switches are `true`, so a release build has the tools
too: right for this app, wrong for an app that ships.

## The test

```sh
dart run build_runner build
flutter test
```

`test/debug_tour_test.dart` starts the app with `springBootTest(...)`
(the notes in an in-memory SQLite database, a scripted `MockChatModel`
for the model), saves a note, opens the assistant and asks it something,
then:

- shows every debug overlay (the console with every pane and segment, in
  both ways it takes the pointer, and the frame meter), in every debug
  theme;
- opens the debug panel and selects each of its tabs, in every debug
  theme;
- turns on every option of every layer of the Graph tab (the framework's
  beans among them), takes each of their choices, shows every node, and
  walks the tabs again;
- walks the tabs once more on a phone, where the menu is a drawer.

The tabs, the themes, the overlays and the graph's options are read from
the running app (`DebugPanelCustomizer.sections`, `DebugThemes.names`,
the `DebugOverlay` and `DebugGraphLayer` beans), so a tab a starter adds
is opened too. A Flutter error at any step fails the test with the step,
the tab and the theme.

A `@SpringBootTest` class in the same file checks the beans behind the
walk: every tab the properties turn on is in the panel, both debug
themes, the console's panes and segments, and a group for every bean of
the application graph, the framework's too.
