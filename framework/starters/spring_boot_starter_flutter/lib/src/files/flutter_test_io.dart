import 'dart:io';

/// Whether the code runs in `flutter test`, which sets the variable.
final bool isFlutterTest = Platform.environment.containsKey('FLUTTER_TEST');
