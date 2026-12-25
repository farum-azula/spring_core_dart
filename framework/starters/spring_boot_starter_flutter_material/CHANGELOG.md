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

- First version: Material Design for `spring_boot_starter_flutter`, which knows no design library from this release on. Built on the Flutter team's `material_ui` (Flutter 3.50 deprecates `package:flutter/material.dart`).
- **Fixed:** a page that asks for `PageTransition.platform` showed no transition when the theme set no `motion.page-transition` (the theme's `none` made Material's route too), and the theme's kind when it set one. It now has the platform's own (Cupertino's slide on iOS and macOS, the predictive back on Android, the zoom on Windows and Linux), with the theme's duration and curve when it gives them. A `pageTransitionsTheme` that code sets (a `ThemeCustomizer`) is still Material's route's. Material's routes of the app's own follow the theme's `motion.page-transition` as before.
- The app widget of `spring.flutter.app.type: material`: a `MaterialApp` (`MaterialAppFactory`, the bean `materialAppFactory`), with the settings and themes it had in `spring_boot_starter_flutter` before.
- `MaterialThemeDesign`, among the module's factories: the palette of `seed-color`, `scheme-variant` and `contrast` (`ColorScheme.fromSeed`), the theme properties `components.*`, `visual-density`, `tap-target-size` and the ink `splash`, and the `zoom` page transition.
- **Moved here from `spring_boot_starter_flutter`:** `SpringThemeData.toMaterial()`, `visualDensity`, `tapTargetSize` and `splashFactory` (now the extension `MaterialSpringThemeData`, with `materialColorScheme`), `SpringThemeExtension`, `ThemeCustomizer`, and the component themes (`ThemeComponent`, `themeComponents`, `themeComponentNames`).
- **Changed:** `SpringThemes.material(name)` is `MaterialThemes.theme(name)`: the bean `materialThemes` has the themes as `ThemeData`, changed by the `ThemeCustomizer` beans; a `ThemeData` bean named `theme` or `darkTheme` still replaces the made `light` or `dark` theme.
- `MaterialThemeReader`: `density`, `inputBorder` and `splash` on the `ThemeReader` of a component.
- `MaterialPageRoutes` (the bean `materialPageRoutes`): Material's page route and hero flights for the router of `spring_boot_starter_flutter_navigation`.
- `MaterialDesignControls`: Material's text field and filled button for the widgets that draw a form without knowing the design (the login form of `spring_boot_starter_flutter_security`), given through the `DesignScope` of the app.
