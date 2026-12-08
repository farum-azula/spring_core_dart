import 'dart:async';
import 'dart:io' as io;

/// The process's standard input.
Stream<List<int>> get processInput => io.stdin;

/// The process's standard output.
StreamSink<List<int>> get processOutput => io.stdout;
