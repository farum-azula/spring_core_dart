import 'package:spring_core_dart/src/core/log_console.dart';

/// The platform this code runs on, where neither `dart:io` nor a browser
/// is known.
ConsolePlatform currentConsolePlatform() =>
    const ConsolePlatform(operatingSystem: 'unknown');

/// No console of its own: `print` ([PlatformConsole.select]'s fallback).
List<PlatformConsoleFactory> builtInConsoleFactories() => const [];
