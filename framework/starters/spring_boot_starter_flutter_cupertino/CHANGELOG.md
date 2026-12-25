## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- No changes of its own; released with the family version 0.11.1.

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- No changes of its own; released with the family version 0.10.1.

## 0.10.0

- No changes of its own; released with the family version 0.10.0.

## 0.9.0

- No changes of its own; released with the family version 0.9.0.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- First version: Cupertino for apps of `spring_boot_starter_flutter`, which knows no design library from this release on. Built on `cupertino_ui`, the Flutter team's library that replaces `package:flutter/cupertino.dart`; no dependency on `material_ui`.
- The iOS route draws no dimming layer under its page when the theme has a `background`: iOS dims the page below with a light black while a page slides in and keeps it under the page, and a theme's background, which shows through every screen, stayed darker than the theme says. Without a background the page covers it, as in Flutter.
- The app widget of `spring.flutter.app.type: cupertino` (`CupertinoAppFactory`, the bean `cupertinoAppFactory`): a `CupertinoApp` with the title, locales, observers and theme of the configuration, as the Flutter starter built it before.
- `CupertinoThemeDesign`: the `cupertino.*` theme properties, the Material 3 palette of `seed-color`, `scheme-variant` and `contrast` (the same colors a Material app has, from `material_color_utilities`), and `motion.page-transition: cupertino`. The starter lists it in the factories of its module, so the themes have it while the splash shows.
- `SpringThemeData.toCupertino()`, `cupertinoPrimaryColor` and `cupertinoProperties` are an extension of this package (`CupertinoSpringThemeData`).
- `CupertinoThemes` (the bean `cupertinoThemes`): every theme as a `CupertinoThemeData`, changed by the `CupertinoThemeCustomizer` beans; an application's `CupertinoThemeData` bean replaces the made ones. **Breaking:** it replaces `SpringThemes.cupertino(name)` (`cupertinoThemes.theme(name)`), and `CupertinoThemeCustomizer` is imported from this package.
- `CupertinoPageRoutes` (the bean `cupertinoPageRoutes`): the iOS page route with its swipe back and Cupertino's hero flights, for the router of `spring_boot_starter_flutter_navigation`.
- `CupertinoDesignControls`: Cupertino's text field, filled button and error color for the widgets that draw a form without knowing the design (the login form of `spring_boot_starter_flutter_security`); the app widget gives them, and iOS's text selection handles, to its pages through a `DesignScope`.
- **Behavior change:** selectable text of the starter's widgets (`MarkdownView`) in a `CupertinoApp` on Android, Fuchsia, Linux and Windows has the Flutter starter's own selection handles (`SpringTextSelectionControls`), not Material's; iOS and macOS keep Cupertino's.
