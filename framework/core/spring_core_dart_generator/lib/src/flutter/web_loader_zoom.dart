import 'package:spring_core_dart/core.dart' show Environment;

/// `spring.flutter.web.loader.zoom`: whether the page loader keeps the
/// browser's zoom while it shows (see `WebPageLoader`).
///
/// A zoom made over the loader (a pinch, ⌘ or Ctrl with the wheel, ⌘ or
/// Ctrl with + and -) stays on the page after Flutter starts, and Flutter
/// takes those gestures for itself, so the same gesture cannot undo it.
/// `locked`, the default, makes the loader's script cancel them while the
/// loader is in the page, and nothing after; ⌘0 or Ctrl+0 still resets.
/// `allowed` writes the script without the lock.
///
/// Spring has no counterpart.
abstract final class WebLoaderZoom {
  /// The property, `locked` or `allowed`.
  static const property = 'spring.flutter.web.loader.zoom';

  /// The values [property] takes, the default first.
  static const values = ['locked', 'allowed'];

  /// Whether [environment] locks the zoom while the loader shows: unless
  /// [property] is `allowed` (in any case). A value that is neither goes
  /// to [problem], and the zoom stays locked.
  static bool locked(
    Environment? environment, {
    required void Function(String message) problem,
  }) {
    final value = environment?.getProperty(property)?.trim();
    if (value == null || value.isEmpty) {
      return true;
    }
    switch (value.toLowerCase()) {
      case 'locked':
        return true;
      case 'allowed':
        return false;
    }
    problem(
      "$property is '$value': write locked (the default: the page loader "
      "cancels the browser's zoom while it shows) or allowed (the browser "
      'zooms the page over the loader too).',
    );
    return true;
  }
}
