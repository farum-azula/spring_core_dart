import 'package:spring_boot_starter_logging/src/outputs/event_loop_log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';

/// The outputs where no isolate can be started: on the next turn of the
/// event loop.
LogOutputs createLogOutputs(
  LogOutputSettings settings,
  LogOutputSource source,
) => EventLoopLogOutputs(settings, source);
