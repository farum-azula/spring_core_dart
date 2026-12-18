import 'package:flutter/foundation.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_flutter/src/magnifier/page_magnifier.dart';
import 'package:spring_boot_starter_flutter/src/properties/flutter_properties.dart';
import 'package:spring_boot_starter_flutter/src/spring_app.dart';

/// Puts the [PageMagnifier] around the app (`spring.flutter.magnifier.*`):
/// first, so it is inside every other customizer's widgets and the debug
/// tools keep their size while the app is magnified.
final class PageMagnifierCustomizer implements FlutterAppCustomizer, Ordered {
  /// The magnifier [properties] describe, back to its own size on every
  /// notification of [resetOn].
  const PageMagnifierCustomizer(this.properties, {this.resetOn});

  /// `spring.flutter.magnifier.*`.
  final FlutterMagnifierProperties properties;

  /// What shows the app at its own size again: the `PageChanges` bean,
  /// when `spring.flutter.magnifier.reset-on-page-change` is on.
  final Listenable? resetOn;

  @override
  int get order => Ordered.highestPrecedence;

  @override
  void customize(FlutterAppSettings app) {
    final inner = app.builder;
    app.builder = (context, child) => PageMagnifier(
      maxScale: properties.maxScale,
      resetOn: resetOn,
      child: inner == null ? child : inner(context, child),
    );
  }
}
