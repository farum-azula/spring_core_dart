import 'dart:convert';
import 'dart:ffi';
import 'dart:io' as io;

import 'package:spring_core_dart/src/core/log.dart';
import 'package:spring_core_dart/src/core/log_console.dart';

/// The platform this code runs on, where `dart:io` exists.
ConsolePlatform currentConsolePlatform() => ConsolePlatform(
  operatingSystem: io.Platform.operatingSystem,
  // Not redundant: only false where analyzed (the VM).
  // ignore: avoid_redundant_argument_values
  flutter: const bool.fromEnvironment('dart.library.ui'),
  // Not redundant: only false where analyzed (JIT).
  // ignore: avoid_redundant_argument_values
  release: const bool.fromEnvironment('dart.vm.product'),
);

/// The consoles where `dart:io` exists, in the order they are asked: the
/// native logs of Flutter release builds, `print` in Flutter, standard
/// output.
List<PlatformConsoleFactory> builtInConsoleFactories() => [
  AndroidLogConsoleFactory(),
  SystemLogConsoleFactory(),
  const FlutterPrintConsoleFactory(),
  const StandardOutputConsoleFactory(),
];

/// Standard output (or standard error) on the Dart VM and in an
/// executable: [StandardOutputConsole].
final class StandardOutputConsoleFactory implements PlatformConsoleFactory {
  /// The factory.
  const StandardOutputConsoleFactory();

  @override
  bool supports(ConsolePlatform platform) => !platform.flutter;

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => StandardOutputConsole(standardError ? io.stderr : io.stdout);
}

/// Writes lines to standard output or standard error, synchronously and
/// not through `print`, which a zone may redirect; the lines of a batch
/// in one write.
final class StandardOutputConsole extends PlatformConsole {
  /// A console writing to [sink] (`stdout` or `stderr`).
  StandardOutputConsole(this.sink);

  /// Where the lines go.
  final io.Stdout sink;

  @override
  void write(String line, SpringLogLevel level) => sink.writeln(line);

  @override
  void writeAll(List<String> lines, List<SpringLogLevel> levels) {
    if (lines.isNotEmpty) {
      sink.write('${lines.join('\n')}\n');
    }
  }

  /// Whether [sink] is a terminal that shows ANSI colours: not a file or a
  /// pipe. Asked once.
  @override
  late final bool supportsAnsi = () {
    try {
      return sink.hasTerminal && sink.supportsAnsiEscapes;
    } on Object {
      return false;
    }
  }();

  /// Standard output (or standard error) in another isolate.
  @override
  PlatformConsole Function()? get inAnotherIsolate => identical(sink, io.stdout)
      ? _standardOutput
      : identical(sink, io.stderr)
      ? _standardError
      : null;
}

PlatformConsole _standardOutput() => StandardOutputConsole(io.stdout);

PlatformConsole _standardError() => StandardOutputConsole(io.stderr);

/// `print` in a Flutter app that has no native log of its own here: its
/// device log, which `flutter run` and the IDEs show in a debug or profile
/// build.
final class FlutterPrintConsoleFactory implements PlatformConsoleFactory {
  /// The factory.
  const FlutterPrintConsoleFactory();

  @override
  bool supports(ConsolePlatform platform) => platform.flutter;

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) {
    // iOS's system log shows ESC as `\^[` in `flutter run`.
    final ios = platform.operatingSystem == 'ios';
    return PrintConsole(
      supportsAnsi: !platform.release && !ios,
      escapesAnsi: ios,
    );
  }
}

/// logcat in a Flutter release build on Android: [AndroidLogConsole].
final class AndroidLogConsoleFactory implements PlatformConsoleFactory {
  /// The factory; [writer] replaces liblog's `__android_log_write` (a
  /// test's).
  AndroidLogConsoleFactory({this.writer});

  /// What writes one entry; `null`: liblog.
  final NativeLogWriter? writer;

  @override
  bool supports(ConsolePlatform platform) =>
      platform.flutter &&
      platform.release &&
      platform.operatingSystem == 'android';

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) {
    final writer = this.writer;
    return writer == null
        ? AndroidLogConsole._liblog()
        : AndroidLogConsole(writer);
  }
}

/// Writes each record as logcat entries of the record's priority
/// (`VERBOSE` for trace, `DEBUG`, `INFO`, `WARN`, `ERROR`), tagged
/// `flutter` as Flutter's `print`, through liblog's
/// `__android_log_write`. A record longer than an entry can hold (about
/// 4 KB) is cut at line breaks.
final class AndroidLogConsole extends PlatformConsole {
  /// A console writing with [writer].
  AndroidLogConsole(this.writer) : _liblog = false;

  AndroidLogConsole._liblog()
    : writer = _AndroidLog.open().write,
      _liblog = true;

  // Whether [writer] is liblog's, which another isolate opens again.
  final bool _liblog;

  /// Writes one entry: priority, tag, text.
  final NativeLogWriter writer;

  /// The tag of every entry.
  static const tag = 'flutter';

  /// The most bytes of text in one entry.
  static const entryLimit = 4000;

  @override
  void write(String line, SpringLogLevel level) {
    final priority = switch (level) {
      SpringLogLevel.trace => 2, // ANDROID_LOG_VERBOSE
      SpringLogLevel.debug => 3,
      SpringLogLevel.info => 4,
      SpringLogLevel.warning => 5,
      SpringLogLevel.error || SpringLogLevel.off => 6,
    };
    for (final entry in splitForNativeLog(line, entryLimit)) {
      writer(priority, tag, entry);
    }
  }

  @override
  bool get supportsAnsi => false;

  @override
  bool get escapesAnsi => true;

  /// logcat through liblog in another isolate; `null` with a writer of
  /// yours.
  @override
  PlatformConsole Function()? get inAnotherIsolate =>
      _liblog ? AndroidLogConsole._liblog : null;
}

/// The unified system log in a Flutter release build on iOS and macOS:
/// [SystemLogConsole].
final class SystemLogConsoleFactory implements PlatformConsoleFactory {
  /// The factory; [writer] replaces libSystem's `syslog` (a test's).
  SystemLogConsoleFactory({this.writer});

  /// What writes one message; `null`: `syslog`.
  final NativeLogWriter? writer;

  @override
  bool supports(ConsolePlatform platform) =>
      platform.flutter &&
      platform.release &&
      (platform.operatingSystem == 'ios' ||
          platform.operatingSystem == 'macos');

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) {
    final writer = this.writer;
    return writer == null
        ? SystemLogConsole._syslog()
        : SystemLogConsole(writer);
  }
}

/// Writes each record to the unified system log of iOS and macOS with
/// `syslog`, as Flutter's `print` does on iOS. It needs no plugin:
/// `syslog` is a function of libSystem, which every app loads (`os_log` is
/// a macro whose format must be a constant of the binary, out of reach of
/// `dart:ffi`). The unified log keeps two of syslog's levels apart: trace
/// and debug records are of its Info type (shown with "Include Info
/// Messages" in Console, `log stream --info`), the others of its Default
/// type, shown and kept by default; syslog cannot reach its Error type. A
/// record longer than a message shows whole (about 1 KB) is cut at line
/// breaks.
final class SystemLogConsole extends PlatformConsole {
  /// A console writing with [writer].
  SystemLogConsole(this.writer) : _syslog = false;

  SystemLogConsole._syslog() : writer = _SystemLog.open().write, _syslog = true;

  // Whether [writer] is libSystem's syslog, which another isolate finds
  // again.
  final bool _syslog;

  /// Writes one message: priority, tag (unused), text.
  final NativeLogWriter writer;

  /// The most bytes of text in one message.
  static const messageLimit = 1000;

  @override
  void write(String line, SpringLogLevel level) {
    // LOG_DEBUG would be dropped: the unified log takes syslog's LOG_INFO
    // as its Info type and LOG_NOTICE to LOG_EMERG as its Default type.
    final priority = switch (level) {
      SpringLogLevel.trace || SpringLogLevel.debug => 6, // LOG_INFO
      SpringLogLevel.info => 5, // LOG_NOTICE
      SpringLogLevel.warning => 4, // LOG_WARNING
      SpringLogLevel.error || SpringLogLevel.off => 3, // LOG_ERR
    };
    for (final message in splitForNativeLog(line, messageLimit)) {
      writer(priority, '', message);
    }
  }

  @override
  bool get supportsAnsi => false;

  @override
  bool get escapesAnsi => true;

  /// The unified log through syslog in another isolate; `null` with a
  /// writer of yours.
  @override
  PlatformConsole Function()? get inAnotherIsolate =>
      _syslog ? SystemLogConsole._syslog : null;
}

/// Writes one entry of a native log: its priority, its tag and its text.
typedef NativeLogWriter = void Function(int priority, String tag, String text);

/// [text] in pieces of at most [limit] bytes of UTF-8, cut after a line
/// break where one is near enough, else between characters.
List<String> splitForNativeLog(String text, int limit) {
  if (text.length * 3 <= limit || utf8.encode(text).length <= limit) {
    return [text];
  }
  final pieces = <String>[];
  final current = StringBuffer();
  var size = 0;
  void cut() {
    if (current.isNotEmpty) {
      pieces.add(current.toString());
      current.clear();
      size = 0;
    }
  }

  for (final line in text.split('\n')) {
    final bytes = utf8.encode(line).length;
    if (size > 0 && size + 1 + bytes > limit) {
      cut();
    }
    if (bytes <= limit) {
      if (size > 0) {
        current.write('\n');
        size++;
      }
      current.write(line);
      size += bytes;
      continue;
    }
    cut();
    // A line longer than a piece: between characters, never inside one.
    var piece = StringBuffer();
    var pieceSize = 0;
    for (final rune in line.runes) {
      final length = rune < 0x80
          ? 1
          : (rune < 0x800 ? 2 : (rune < 0x10000 ? 3 : 4));
      if (pieceSize + length > limit) {
        pieces.add(piece.toString());
        piece = StringBuffer();
        pieceSize = 0;
      }
      piece.writeCharCode(rune);
      pieceSize += length;
    }
    current.write(piece);
    size = pieceSize;
  }
  cut();
  return pieces;
}

// liblog's __android_log_write(int priority, const char* tag, const char*
// text), with the tag kept in C memory.
final class _AndroidLog {
  _AndroidLog._(this._write, this._memory);

  factory _AndroidLog.open() {
    final write = DynamicLibrary.open('liblog.so')
        .lookupFunction<
          Int32 Function(Int32, Pointer<Uint8>, Pointer<Uint8>),
          int Function(int, Pointer<Uint8>, Pointer<Uint8>)
        >('__android_log_write');
    return _AndroidLog._(write, _CMemory.open());
  }

  final int Function(int, Pointer<Uint8>, Pointer<Uint8>) _write;
  final _CMemory _memory;
  final _tags = <String, Pointer<Uint8>>{};

  void write(int priority, String tag, String text) {
    final cTag = _tags[tag] ??= _memory.keep(tag);
    _memory.withText(text, (cText) => _write(priority, cTag, cText));
  }
}

// libSystem's syslog(int priority, const char* format, ...), called with
// the format "%s", so the text is never read as a format.
final class _SystemLog {
  _SystemLog._(this._syslog, this._memory, this._format);

  factory _SystemLog.open() {
    final memory = _CMemory.open();
    final syslog = DynamicLibrary.process()
        .lookupFunction<
          Void Function(Int32, Pointer<Uint8>, VarArgs<(Pointer<Uint8>,)>),
          void Function(int, Pointer<Uint8>, Pointer<Uint8>)
        >('syslog');
    return _SystemLog._(syslog, memory, memory.keep('%s'));
  }

  final void Function(int, Pointer<Uint8>, Pointer<Uint8>) _syslog;
  final _CMemory _memory;
  final Pointer<Uint8> _format;

  void write(int priority, String tag, String text) =>
      _memory.withText(text, (cText) => _syslog(priority, _format, cText));
}

// C strings in memory of the C library's malloc and free, found in the
// process (the Flutter engine and every app have them): no dependency on
// package:ffi. One buffer is reused from text to text.
final class _CMemory {
  _CMemory._(this._malloc, this._free);

  factory _CMemory.open() {
    final process = DynamicLibrary.process();
    return _CMemory._(
      process.lookupFunction<
        Pointer<Void> Function(IntPtr),
        Pointer<Void> Function(int)
      >('malloc'),
      process.lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free'),
    );
  }

  final Pointer<Void> Function(int size) _malloc;
  final void Function(Pointer<Void> pointer) _free;
  Pointer<Uint8> _buffer = nullptr;
  var _capacity = 0;

  // [text] as a C string that lives as long as the process.
  Pointer<Uint8> keep(String text) {
    final bytes = utf8.encode(text);
    final pointer = _malloc(bytes.length + 1).cast<Uint8>();
    pointer.asTypedList(bytes.length + 1)
      ..setAll(0, bytes)
      ..[bytes.length] = 0;
    return pointer;
  }

  // Calls [body] with [text] as a C string in the reused buffer.
  void withText(String text, void Function(Pointer<Uint8> cText) body) {
    final bytes = utf8.encode(text);
    if (bytes.length + 1 > _capacity) {
      if (_buffer != nullptr) {
        _free(_buffer.cast());
      }
      _capacity = bytes.length + 1 < 256 ? 256 : bytes.length + 1;
      _buffer = _malloc(_capacity).cast<Uint8>();
    }
    _buffer.asTypedList(bytes.length + 1)
      ..setAll(0, bytes)
      ..[bytes.length] = 0;
    body(_buffer);
  }
}
