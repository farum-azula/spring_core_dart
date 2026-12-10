import 'dart:isolate';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/outputs/isolate_log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';

/// The outputs where isolates exist: the process's log isolate, which an
/// isolate of a pool (the web server's `server.isolates.*`) joins and the
/// application's first isolate starts.
LogOutputs createLogOutputs(
  LogOutputSettings settings,
  LogOutputSource source,
) => switch (IsolateHandoff.received(IsolateLogOutputs.handoffName)) {
  final SendPort directory => IsolateLogOutputs.join(
    directory,
    settings,
    source,
  ),
  _ => IsolateLogOutputs.start(settings, source),
};
