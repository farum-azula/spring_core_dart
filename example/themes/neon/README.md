# Theme Showcase NEON

A custom design system on the theme of
[`spring_boot_starter_flutter`](../../../framework/starters/flutter/spring_boot_starter_flutter/README.md),
in an app of type `widgets`: **no Material, no Cupertino, no `ThemeData`**.
Everything on screen is a widget of [`neon_ui`](../neon_ui/README.md), the
NEON design system shipped as a library, or a small widget of this app.

The app and the library depend on no design library and on no design
starter: neither `material_ui` nor `cupertino_ui` is in the build. The
theme writes its color roles out (`colors.*`), because a palette from a
`seed-color` is made by a design starter.

The look is YAML. [`neon_ui`'s `themes/neon.yml`](../neon_ui/lib/resources/themes/neon.yml)
is imported with `spring.config.import: resources:themes/neon.yml` (with the
app's own `resources:themes/code.yml`, the languages of the code boxes), and
[`lib/resources/application.yml`](lib/resources/application.yml) adds a theme
of its own, `neon-ice`, that `extends: neon` and changes one color.

## Run

```bash
flutter pub get
dart run build_runner build      # writes lib/spring_gen/*.spring.dart (checked in)
flutter run                      # desktop; -d chrome for the web (port 1010)
```

## The pages

Each page is a screen of `spring_boot_starter_flutter_navigation` with its
own address: `@ScreenRoute('/components')` on the page's widget. The
`Shell` (`@RouteShell`) holds the logo, the `NeonChip` instances and the theme
switcher; each page is one of its branches, so a page keeps its state
while another one is shown. `/` opens `/overview`
(`spring.flutter.navigation.initial`), an unknown address shows
`NotFoundPage`, and on the web every page can be opened or reloaded at its
address (`/states`, `/themes`). A chip calls `ShellState.select`, which
switches pages at once, without a transition; code anywhere calls
`context.route.go('/logs')`.

The navigation is built from `NeonChip` instances; each page shows a capability, the
lines of YAML that make it (`NeonCode` boxes: a block of Markdown, split by
the languages of [`themes/code.yml`](lib/resources/themes/code.yml), imported
next to the library's theme, and colored by the `styles.code` of `neon_ui`'s
theme) and the result. A test
checks that every quoted line is in the resources.

1. **Overview**: what the app is, the import of the library's theme.
2. **Components**: buttons, chips, badges, text fields, code, panel and
   resize handle, logo, with their looks per state (`styles.*`).
3. **States**: `ThemeStates`: disabled, error, selected, hover, focus,
   press; a style of the app's own (`styles.showcase-tile`).
4. **Motion**: the glow modal whose border turns (`ThemeAnimation`,
   `animations.border-spin`), `motion.*` durations, reduce motion.
5. **Loaders**: the **gate** loader of `neon_ui` (`neon-gate`: dark panels
   slide in from different sides and close like a gate, their edges glowing
   in cyan and red with a little flicker; an angled red box in the middle
   fills by the real progress with its number, in 2.5 s at least; the panels
   part when it is done) with a progress slider, the built-in kinds in the
   neon colors (a spinner, dots, a bar with a fake upload), a skeleton, and
   the `splash` the app starts with, which is the gate alone (no image: the
   loader draws it all) and parts over the app (`exit.reveal`). On the web
   the page shows the same picture (CSS and SVG) and percentage before
   Flutter runs, and the splash goes on from the page's progress and time
   without a jump (the generator writes it into `web/index.html` from
   `neon_ui`'s `lib/resources/loaders/neon-gate.html`).
6. **Background**: the theme's `background` (a picture, a veil, a drift),
   `ThemeBackground.screen('stage')` and `ThemeBackground.none`.
7. **Tokens**: nested groups, a `List<Color>`, references and color
   expressions.
8. **Logs**: `NeonLogsPanel` on the app's `LogBuffer`; the pages and the
   theme switches write there through the Spring logger (never `print`).
9. **Transitions**: how a screen comes in: the platform's by default, as in
   Flutter, which is none in an app of type `widgets` (Flutter's
   `WidgetsApp` has no transition of its own); a screen chooses its
   own (`transition: PageTransition.fadeUpwards`; `zoom` and `cupertino`
   come with the Material and Cupertino starters), and the theme could turn
   one on for every screen (`motion.page-transition: { type: fade, duration:
   $motion.durations.fast, curve: ease-out }`).
10. **Themes**: `neon` and `neon-ice`, switched with `ThemeSelection` and the
   generated `AppThemes.*` constants; the choice is kept between runs
   (`spring.flutter.theme.remember`).

## The code

- `lib/main.dart`: `@SpringBootApplication` and `SpringApplicationWidget`
  without a `home`: the screens make the app.
- `lib/src/app/`: the shell (`@RouteShell`), the theme switcher, the
  logging beans.
- `lib/src/pages/`: the ten pages (`@ScreenRoute`) and the not-found
  page; they read `context.theme.*` from the
  generated `lib/spring_gen/theme.spring.keys.dart`. The app's keys include the library's
  theme: the generator follows `spring.config.import: resources:...` into
  the packages the app depends on.
- `lib/src/widgets/`: the frame of a page, a section, a code box
  (`YamlBox`, on `NeonCode`), a swatch, a tile in the app's own style, and
  `TileGrid`: tiles in as many columns as the width holds, a row as tall
  as its tallest tile (the Overview's pieces).

## In code

The app keeps its look in YAML on purpose. The same themes can be
changed in code when a value is known only at run time.

**A theme added at run time.** The `SpringThemes` bean's `load` takes
the keys of the YAML, relative to `spring.flutter.theme`, and the app
shows them at once (`loadYaml` takes a YAML document, from a server for
example). `neon-ice`, made in code instead of in `application.yml`:

```dart
class IceChip extends SpringStatelessWidget<(SpringThemes, ThemeSelection)> {
  const IceChip({super.key});

  @override
  Widget build(BuildContext context) {
    final (themes, selection) = beans;
    return NeonChip(
      label: 'neon-ice',
      selected: selection.active == 'neon-ice',
      onPressed: () {
        themes.load({
          'themes.neon-ice.extends': 'neon',
          'themes.neon-ice.colors.primary': r'$neon.cyan',
          'themes.neon-ice.colors.secondary': r'$neon.yellow',
        });
        selection.select('neon-ice');
      },
    );
  }
}
```

A theme loaded this way has no `AppThemes` constant and adds no
`context.theme` getter: the build writes both from the YAML. It must
still `extends: neon`, since `neon_ui`'s widgets read its keys.

An app of type `widgets` has no design library, so there is no
`ThemeData` or `CupertinoThemeData` to customize: what the widgets show
is the theme itself. Code reads it by name with `SpringTheme.of(context)`
(`space('m')`, `textStyle('code')`, `tokenColor('neon.cyan')`; a typo
gives `null` there, where a `context.theme` getter fails the build), and a loader
kind of your own is a class with `@ThemeLoaderKind('name')`, as
`NeonGateLoader` is.

**The splash.** `SpringApplicationWidget(splash: (context) => ...)`
builds the Flutter splash in code, over the theme's `splash`. The page
the generator writes into `web/index.html`, shown before Flutter runs,
comes from the YAML and `neon_ui`'s `neon-gate.html` only.

## Tests

```bash
flutter test --exclude-tags golden          # every page in both themes, and more
flutter test --tags golden                  # screenshots, macOS only
flutter test --tags golden --update-goldens # accept a new look
```

The tests cover every page in every theme (also a desktop run that scrolls,
and a narrow window), the theme switch, states, the modal, reduce motion,
the log and the YAML boxes.
