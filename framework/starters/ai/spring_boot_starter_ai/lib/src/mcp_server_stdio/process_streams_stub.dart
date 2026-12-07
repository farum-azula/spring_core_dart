import 'dart:async';

/// The process's standard input, which this platform does not have.
Stream<List<int>> get processInput => throw UnsupportedError(
  'MCP over stdio needs a process with standard input (dart:io)',
);

/// The process's standard output, which this platform does not have.
StreamSink<List<int>> get processOutput => throw UnsupportedError(
  'MCP over stdio needs a process with standard output (dart:io)',
);
