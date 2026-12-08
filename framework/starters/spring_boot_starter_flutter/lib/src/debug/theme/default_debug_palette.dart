import 'package:flutter/widgets.dart';

/// The colours of the built-in `default` debug theme: a dark panel of its
/// own, the same in every app, no colour of the app's theme in it. Each
/// text colour reads on [background] (4.5:1 or more).
///
/// Not exported: only the debug themes read it (the `default` theme and
/// the rest of a declared one), and they are in the build only with the
/// debug panel or the console, so a build without both has none of it.
abstract final class DefaultDebugPalette {
  /// The fill of the panel and the console.
  static const background = Color(0xFF0D1017);

  /// The text: 11.8:1.
  static const text = Color(0xFFC8CCD5);

  /// Secondary text, the time of a record: 4.9:1.
  static const dim = Color(0xFF7C8290);

  /// Lines between rows, the borders of chips and fields.
  static const line = Color(0xFF3A4150);

  /// What is selected or on, numbers, warnings: 10.9:1.
  static const yellow = Color(0xFFD4C664);

  /// A state that is fine, the level of an info record: 9.1:1.
  static const green = Color(0xFF76C48E);

  /// A state that is wrong, errors: 6.4:1.
  static const red = Color(0xFFFF5C7A);

  /// The logger, a method that reads: 8.1:1.
  static const cyan = Color(0xFF58B6C2);

  /// A command, a method that writes: 4.9:1.
  static const pink = Color(0xFFCC5C87);

  /// The level of a debug record, the hot branches of the graph: 6.2:1.
  static const lavender = Color(0xFF938AD6);
}
