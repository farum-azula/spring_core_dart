import 'dart:io' as io;
import 'dart:isolate';

/// The id of this process, for `${PID}` in log patterns.
int? get processId => io.pid;

/// The name of the current isolate, for `%thread`; `main` when the
/// isolate has no debug name, as the main one. Read once per isolate.
final String isolateName = Isolate.current.debugName ?? 'main';
