import 'package:flutter/widgets.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart' show Ordered;
import 'package:spring_boot_starter_flutter/src/debug/debug_style.dart';
import 'package:spring_boot_starter_flutter/src/debug/theme/default_debug_palette.dart';

/// A look of the debug tools (the panel, the console, the frame meter
/// over the app): every colour and font they draw with, as a
/// [DebugStyle]. A bean of this type is a debug theme, offered by its
/// [name] beside those declared under `spring.flutter.debug.themes` and
/// the built-in `default` ([DefaultDebugTheme], a dark panel of its own)
/// and `app` ([AppDebugTheme], the app theme's colours);
/// `spring.flutter.debug.theme` selects the one the app starts with, and
/// the debug panel's Theme tab switches them live.
///
/// ```dart
/// @Component()
/// class SolarizedDebugTheme implements DebugTheme {
///   @override
///   String get name => 'solarized';
///
///   @override
///   DebugStyle styleOf(BuildContext context) => DebugStyle.fromApp(
///     context,
///     background: const Color(0xFF002B36),
///     foreground: const Color(0xFF93A1A1),
///     command: const Color(0xFFCB4B16),
///   );
/// }
/// ```
///
/// Debug themes are in the build only with the debug panel or the
/// console: with neither, none of their code is.
///
/// Spring has no counterpart.
abstract interface class DebugTheme {
  /// The name it is selected by (`spring.flutter.debug.theme`).
  String get name;

  /// Its style, under [context] (the app's theme is there, for a theme
  /// that builds on it as [DebugStyle.fromApp] does). Called whenever a
  /// debug tool draws: keep it cheap.
  DebugStyle styleOf(BuildContext context);
}

/// The built-in debug theme, `default` (the `defaultDebugTheme` bean): a
/// dark panel of its own, the same in every app, whatever the app's theme
/// sets. Its text is a light grey, secondary text and times a dimmer one,
/// what is selected and the numbers yellow, the logs' levels green,
/// yellow and red (lavender for debug), the loggers cyan, the commands
/// pink; every text colour reads on its fill (4.5:1 or more). The fonts
/// are the app theme's (`code` for the logs and the console). It comes
/// after every other debug theme but [AppDebugTheme]: one of the same name
/// replaces it.
final class DefaultDebugTheme implements DebugTheme, Ordered {
  /// The theme.
  const DefaultDebugTheme();

  /// Its name, the theme selected when `spring.flutter.debug.theme` is not
  /// set.
  static const String defaultName = 'default';

  @override
  String get name => defaultName;

  @override
  int get order => Ordered.lowestPrecedence;

  @override
  DebugStyle styleOf(BuildContext context) => DebugStyle.fromApp(
    context,
    background: DefaultDebugPalette.background,
    foreground: DefaultDebugPalette.text,
    muted: DefaultDebugPalette.dim,
    accent: DefaultDebugPalette.yellow,
    number: DefaultDebugPalette.yellow,
    good: DefaultDebugPalette.green,
    warning: DefaultDebugPalette.yellow,
    bad: DefaultDebugPalette.red,
    error: DefaultDebugPalette.red,
    line: DefaultDebugPalette.line,
    levelError: DefaultDebugPalette.red,
    levelWarning: DefaultDebugPalette.yellow,
    levelInfo: DefaultDebugPalette.green,
    levelDebug: DefaultDebugPalette.lavender,
    time: DefaultDebugPalette.dim,
    logger: DefaultDebugPalette.cyan,
    command: DefaultDebugPalette.pink,
    argument: DefaultDebugPalette.dim,
    methodRead: DefaultDebugPalette.cyan,
    methodWrite: DefaultDebugPalette.pink,
    graphFlash: DefaultDebugPalette.yellow,
    graphHot: DefaultDebugPalette.lavender,
  );
}

/// The built-in debug theme `app` (the `appDebugTheme` bean): the look of
/// the app's theme ([DebugStyle.fromApp]), the panel in the app's
/// `surface`, `on-surface` and `primary`, the logs in a terminal's palette
/// for a dark background or a light one. A colour of the app's that does
/// not read on the panel's fill is replaced, so the panel stays readable
/// whatever the app sets. It comes last: one of the same name replaces it.
///
/// ```yaml
/// spring.flutter.debug.theme: app
/// ```
final class AppDebugTheme implements DebugTheme, Ordered {
  /// The theme.
  const AppDebugTheme();

  /// Its name.
  static const String appName = 'app';

  @override
  String get name => appName;

  @override
  int get order => Ordered.lowestPrecedence;

  @override
  DebugStyle styleOf(BuildContext context) => DebugStyle.fromApp(context);
}
