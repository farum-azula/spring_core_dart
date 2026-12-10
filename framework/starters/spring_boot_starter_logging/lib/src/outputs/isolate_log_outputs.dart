import 'dart:async';
import 'dart:collection';
import 'dart:io' show sleep;
import 'dart:isolate';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/file_appender.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_overflow_policy.dart';
import 'package:spring_boot_starter_logging/src/outputs/written_records.dart';
import 'package:spring_boot_starter_logging/src/platform.dart' as platform;

const _log = SpringLog('spring_boot_starter_logging');

/// The outputs where isolates exist: one log isolate per process formats
/// the records and writes the console and the file, in batches, with the
/// roll-over of the file; the isolates that log only hand records over.
///
/// The application's first isolate starts the log isolate
/// ([IsolateLogOutputs.start]) and hands its directory to the isolates a
/// pool starts (`IsolateHandoff`, under [handoffName]); each of those
/// joins it ([IsolateLogOutputs.join]), so the process has one
/// writer of the file. A record is handed over as text and numbers: the
/// level, the logger, the message, the error and its stack trace as
/// text, the fields as text, the time, the sequence number and the name
/// of the isolate it was logged in (`%t`). The records of one microtask
/// go in one message, at most 512; the log isolate answers each message
/// once written, and the records not answered yet count as waiting
/// ([waiting]): while some wait, this isolate is kept alive, so the end
/// of `main` does not cut the last lines.
///
/// Each isolate that logs bounds its own queue (`LogOverflowPolicy`). A
/// warning or an error that finds it full makes the caller wait, as
/// Logback's `AsyncAppender` does, until the log isolate has written
/// enough for it: the caller hands over what it holds and sleeps, reading
/// how many records the log isolate has written in memory both isolates
/// reach ([WrittenRecords]), since its answers cannot arrive while the
/// caller's event loop waits. The lines stay whole and in order, and the
/// log isolate stays the one writer of the console and the file. When the
/// log isolate writes nothing for `logging.async.max-flush-time`, the
/// record is dropped and counted, and so are the next ones until it
/// writes again. With `logging.async.never-block`, before the log isolate
/// has started, and where that memory cannot be had, a full queue drops
/// and counts.
final class IsolateLogOutputs implements LogOutputs {
  IsolateLogOutputs._(this._settings, this.source, this._owner)
    : _policy = LogOverflowPolicy(
        queueSize: _settings.queueSize,
        maxInMemorySize: _settings.maxInMemorySize,
      ),
      _written = WrittenRecords.allocate() {
    _answers = RawReceivePort(_received, 'spring-log-answers')
      ..keepIsolateAlive = false;
  }

  /// Starts the log isolate of this process, as [settings] say, with the
  /// console [source] gives; the application's first isolate does.
  factory IsolateLogOutputs.start(
    LogOutputSettings settings,
    LogOutputSource source,
  ) => IsolateLogOutputs._(settings, source, true).._startLogIsolate();

  /// Joins the log isolate whose [directory] an isolate of a pool was
  /// handed: the records go there, written with this isolate's console
  /// settings and the first isolate's file.
  factory IsolateLogOutputs.join(
    SendPort directory,
    LogOutputSettings settings,
    LogOutputSource source,
  ) {
    final outputs = IsolateLogOutputs._(settings, source, false);
    directory.send(outputs._answers.sendPort);
    return outputs;
  }

  /// The name the first isolate hands its log isolate under to the
  /// isolates of a pool.
  static const handoffName = 'spring.logging.outputs';

  /// Where the console comes from.
  final LogOutputSource source;

  LogOutputSettings _settings;
  LogOverflowPolicy _policy;
  final bool _owner;
  late final RawReceivePort _answers;
  RawReceivePort? _directory;
  final _directoryRequests = <SendPort>[];
  SendPort? _inbox;
  // Batches of records, and settings, until the log isolate's port is
  // known.
  final _queued = <Object>[];
  var _unsent = <SpringLogRecord>[];
  var _unsentBytes = 0;
  var _scheduled = false;
  // Records handed over (or queued for the log isolate) and not known to
  // be written, and the bytes they are counted as.
  var _unanswered = 0;
  var _unansweredBytes = 0;
  // The batches of those records, oldest first: two numbers each, its
  // records and its bytes.
  final _inFlight = ListQueue<int>();
  var _closed = false;
  Completer<void>? _drained;
  Completer<void>? _finished;

  // What the log isolate has written for this isolate, as it counts it
  // (null: no such memory, a full queue drops); the records of it known
  // here, modulo 2^32; the batches known written from it whose answers
  // are still to come; its count when a wait last gave up.
  WrittenRecords? _written;
  var _knownWritten = 0;
  var _answersAhead = 0;
  int? _stalledAt;

  // The console last described to the log isolate.
  var _consoleTold = false;
  ConsoleAppender? _toldConsole;
  LogPattern? _toldPattern;
  SpringLogLevel? _toldThreshold;
  bool? _toldRecordBar;
  PlatformConsole? _toldOutput;

  static const _batchLimit = 512;

  // How long a caller at a full queue sleeps between two looks at what
  // the log isolate has written.
  static const _pause = Duration(microseconds: 250);

  @override
  int get waiting => _unsent.length + _unanswered;

  @override
  int get waitingBytes => _unsentBytes + _unansweredBytes;

  @override
  bool get inThisIsolate => false;

  @override
  void add(SpringLogRecord record) {
    if (_closed) {
      return;
    }
    final size = LogOverflowPolicy.sizeOf(record);
    switch (_policy.admit(record.level, size, waiting, waitingBytes)) {
      case LogAdmission.admitted:
        break;
      case LogAdmission.discarded:
        return;
      case LogAdmission.full:
        if (!_waitForRoom(record.level, size)) {
          _policy.drop(record.level);
          return;
        }
    }
    if (waiting == 0) {
      _answers.keepIsolateAlive = true;
    }
    _unsent.add(record);
    _unsentBytes += size;
    if (_unsent.length >= _batchLimit) {
      _send();
    } else if (!_scheduled) {
      _scheduled = true;
      // Outside the caller's zone: a zone that runs microtasks itself
      // (a fake clock in a test) does not hold the lines back.
      Zone.root.scheduleMicrotask(_send);
    }
  }

  // Whether a record of [level] and [size] fits once the log isolate has
  // written enough; false when it cannot be waited for, or it writes
  // nothing for max-flush-time.
  bool _waitForRoom(SpringLogLevel level, int size) {
    final written = _written;
    if (_settings.neverBlock || written == null || _inbox == null) {
      return false;
    }
    if (_fitsAfterCatchingUp(written, level, size)) {
      return true;
    }
    if (_stalledAt == written.value) {
      return false;
    }
    _send();
    final idle = Stopwatch()..start();
    var last = written.value;
    while (!_fitsAfterCatchingUp(written, level, size)) {
      final now = written.value;
      if (now != last) {
        last = now;
        idle.reset();
      } else if (idle.elapsed >= _settings.maxFlushTime) {
        _stalledAt = now;
        return false;
      }
      sleep(_pause);
    }
    _stalledAt = null;
    return true;
  }

  bool _fitsAfterCatchingUp(
    WrittenRecords written,
    SpringLogLevel level,
    int size,
  ) {
    _catchUp(written.value);
    return _policy.admit(level, size, waiting, waitingBytes) ==
        LogAdmission.admitted;
  }

  // Takes the batches the log isolate counts as written, [count] records
  // in all so far, but has not answered yet: whole batches, oldest first.
  void _catchUp(int count) {
    var ahead = (count - _knownWritten) & 0xFFFFFFFF;
    while (_inFlight.isNotEmpty && _inFlight.first <= ahead) {
      final records = _inFlight.removeFirst();
      final bytes = _inFlight.removeFirst();
      ahead -= records;
      _knownWritten = (_knownWritten + records) & 0xFFFFFFFF;
      _unanswered -= records;
      _unansweredBytes -= bytes;
      _answersAhead++;
    }
  }

  void _send() {
    _scheduled = false;
    if (_unsent.isEmpty) {
      return;
    }
    final records = _unsent;
    final bytes = _unsentBytes;
    _unsent = <SpringLogRecord>[];
    _unsentBytes = 0;
    _postRecords(records, bytes, fileOnly: false);
  }

  @override
  void replay(List<SpringLogRecord> records) {
    if (_closed || records.isEmpty) {
      return;
    }
    _send();
    if (waiting == 0) {
      _answers.keepIsolateAlive = true;
    }
    var bytes = 0;
    for (final record in records) {
      bytes += LogOverflowPolicy.sizeOf(record);
    }
    _postRecords(records, bytes, fileOnly: true);
  }

  // Sends [records] to the log isolate, counted as [bytes] until they are
  // made text (then as that text), or queues them until its port is known.
  void _postRecords(
    List<SpringLogRecord> records,
    int bytes, {
    required bool fileOnly,
  }) {
    var counted = bytes;
    final inbox = _inbox;
    if (inbox == null) {
      _queued.add(fileOnly ? _Replayed(records) : records);
    } else {
      final (message, size) = _encode(records, fileOnly: fileOnly);
      counted = size;
      inbox.send(message);
    }
    _unanswered += records.length;
    _unansweredBytes += counted;
    _inFlight
      ..add(records.length)
      ..add(counted);
  }

  // Sends [message] (settings, or the first isolate's last message) to the
  // log isolate, or queues it until its port is known.
  void _postControl(Object message) {
    final inbox = _inbox;
    if (inbox == null) {
      _queued.add(message);
    } else {
      inbox.send(message);
    }
  }

  Object _message(Object item) => switch (item) {
    final List<SpringLogRecord> records => _encode(records, fileOnly: false).$1,
    _Replayed(:final records) => _encode(records, fileOnly: true).$1,
    _ => item,
  };

  // [records] as a message: a header (the port to answer, the isolate's
  // name, the console when it changed, whether for the file only, where
  // the log isolate counts what it writes) and nine values per record;
  // and the bytes they are counted as, now that they are text.
  (List<Object?>, int) _encode(
    List<SpringLogRecord> records, {
    required bool fileOnly,
  }) {
    final message = List<Object?>.filled(
      _LogWriter.header + records.length * _LogWriter.slots,
      null,
    );
    message[0] = _answers.sendPort;
    message[1] = platform.isolateName;
    message[2] = _consoleChange();
    message[3] = fileOnly;
    message[4] = _written?.address ?? 0;
    var bytes = 0;
    var i = _LogWriter.header;
    for (final record in records) {
      var text = 0;
      message[i] = record.level.index;
      message[i + 1] = record.loggerName;
      message[i + 2] = record.message;
      if (record.error case final error?) {
        final errorText = _text(error);
        final stack = record.stackTrace?.toString();
        message[i + 3] = errorText;
        message[i + 4] = stack;
        text += errorText.length + (stack?.length ?? 0);
      }
      if (record.fields.isNotEmpty) {
        final fields = <String?>[];
        for (final MapEntry(:key, :value) in record.fields.entries) {
          final valueText = value == null ? null : _text(value);
          fields
            ..add(key)
            ..add(valueText);
          text += key.length + (valueText?.length ?? 0);
        }
        message[i + 5] = fields;
      }
      message[i + 6] = record.time.microsecondsSinceEpoch;
      message[i + 7] = record.time.isUtc;
      message[i + 8] = record.sequence;
      bytes += LogOverflowPolicy.sizeOf(record) + 2 * text;
      i += _LogWriter.slots;
    }
    return (message, bytes);
  }

  static String _text(Object value) {
    try {
      return '$value';
    } on Object {
      return 'Instance of ${value.runtimeType}';
    }
  }

  // The console the log isolate should write for this isolate when it
  // changed: `null` unchanged, `false` none, else its settings.
  Object? _consoleChange() {
    final console = source.asyncConsole;
    if (console == null) {
      if (_consoleTold && _toldConsole == null) {
        return null;
      }
      _consoleTold = true;
      _toldConsole = null;
      return false;
    }
    if (_consoleTold &&
        identical(console, _toldConsole) &&
        identical(console.pattern, _toldPattern) &&
        console.threshold == _toldThreshold &&
        console.recordBar == _toldRecordBar &&
        identical(console.output, _toldOutput)) {
      return null;
    }
    _consoleTold = true;
    _toldConsole = console;
    _toldPattern = console.pattern;
    _toldThreshold = console.threshold;
    _toldRecordBar = console.recordBar;
    _toldOutput = console.output;
    return ConsoleOutputSettings.of(
      console,
      make: console.output.inAnotherIsolate!,
    );
  }

  void _received(Object? message) {
    switch (message) {
      case int():
        _answered();
        _progressed();
      case final SendPort inbox:
        _inbox = inbox;
        for (final item in _queued) {
          inbox.send(_message(item));
        }
        _queued.clear();
        for (final request in _directoryRequests) {
          request.send(inbox);
        }
        _directoryRequests.clear();
        if (_closed && waiting == 0 && _finished == null) {
          _answers.close();
        }
      case _Finished():
        _finished?.complete();
    }
  }

  // The log isolate answered the oldest batch not answered yet: taken
  // already when a full queue read its count, else now.
  void _answered() {
    if (_answersAhead > 0) {
      _answersAhead--;
      return;
    }
    if (_inFlight.isEmpty) {
      return;
    }
    final records = _inFlight.removeFirst();
    final bytes = _inFlight.removeFirst();
    _knownWritten = (_knownWritten + records) & 0xFFFFFFFF;
    _unanswered -= records;
    _unansweredBytes -= bytes;
  }

  void _progressed() {
    // Logged first: a flush waits for the count too.
    final dropped = _policy.takeDropped(waiting, waitingBytes);
    if (dropped != null) {
      _log.warning(droppedRecordsMessage(dropped, _settings));
    }
    if (waiting == 0) {
      _answers.keepIsolateAlive = false;
      final drained = _drained;
      _drained = null;
      drained?.complete();
      if (_closed) {
        _releaseWritten();
      }
    }
  }

  // Once the log isolate has answered every batch: it reads the memory no
  // more.
  void _releaseWritten() {
    final written = _written;
    _written = null;
    written?.free();
  }

  void _startLogIsolate() {
    final directory = _directory = RawReceivePort(
      _directoryRequest,
      'spring-log-directory',
    )..keepIsolateAlive = false;
    IsolateHandoff.contribute(
      handoffName,
      () => _closed ? null : directory.sendPort,
    );
    unawaited(
      Isolate.spawn(
        _logIsolateMain,
        (_settings, _answers.sendPort),
        debugName: 'spring-log',
      ).then<void>((_) {}, onError: _failedToStart),
    );
  }

  // An isolate of a pool asks where the log isolate is.
  void _directoryRequest(Object? message) {
    if (message is! SendPort) {
      return;
    }
    final inbox = _inbox;
    if (inbox == null) {
      _directoryRequests.add(message);
    } else {
      message.send(inbox);
    }
  }

  void _failedToStart(Object error) {
    final (:records, :replayed) = takeUnsent();
    final lost = records.length + replayed.length;
    PlatformConsole.current.write(
      'Cannot start the log isolate (logging.async.enabled): $error; '
      '$lost log records lost',
      SpringLogLevel.error,
    );
    _closed = true;
    _answers.close();
    _directory?.close();
    _releaseWritten();
  }

  @override
  void configure(LogOutputSettings settings) {
    _policy = _policy.resized(
      queueSize: settings.queueSize,
      maxInMemorySize: settings.maxInMemorySize,
    );
    _settings = settings;
    if (_owner && !_closed) {
      _send();
      _postControl(settings);
    }
  }

  @override
  UnsentLogRecords takeUnsent() {
    final records = <SpringLogRecord>[
      for (final item in _queued)
        if (item is List<SpringLogRecord>) ...item,
    ];
    final replayed = <SpringLogRecord>[
      for (final item in _queued)
        if (item is _Replayed) ...item.records,
    ];
    if (records.isNotEmpty || replayed.isNotEmpty) {
      // Queued only while the log isolate's port is unknown: then every
      // batch not known to be written is one of these.
      _unanswered = 0;
      _unansweredBytes = 0;
      _inFlight.clear();
    }
    _queued.removeWhere(
      (item) => item is List<SpringLogRecord> || item is _Replayed,
    );
    records.addAll(_unsent);
    _unsent = <SpringLogRecord>[];
    _unsentBytes = 0;
    return (records: records, replayed: replayed);
  }

  @override
  Future<void> flush(Duration timeout) {
    _send();
    if (waiting == 0) {
      return Future.value();
    }
    final drained = _drained ??= Completer<void>();
    return drained.future.timeout(timeout, onTimeout: () {});
  }

  @override
  FutureOr<void> close(Duration timeout) {
    if (_closed) {
      return null;
    }
    _send();
    _closed = true;
    if (_owner) {
      IsolateHandoff.withdraw(handoffName);
      _directory?.close();
      _postControl(_Finish(_answers.sendPort));
    }
    if (waiting == 0) {
      _releaseWritten();
      // Before the log isolate's port is known the last message waits
      // for it (see _received).
      if (_inbox != null) {
        _answers.close();
      }
      return null;
    }
    // The log isolate answers each batch, then (to the first isolate)
    // that it closed the file.
    final done = _owner
        ? (_finished = Completer<void>()).future
        : (_drained ??= Completer<void>()).future;
    _answers.keepIsolateAlive = true;
    return done.timeout(timeout, onTimeout: () {}).whenComplete(_answers.close);
  }
}

// Records the console has shown already: for the file only.
final class _Replayed {
  const _Replayed(this.records);

  final List<SpringLogRecord> records;
}

// The first isolate's last message: the log isolate writes what it has,
// closes the file, answers [reply] and ends.
final class _Finish {
  const _Finish(this.reply);

  final SendPort reply;
}

final class _Finished {
  const _Finished();
}

// The log isolate: it writes each batch with the console of the isolate
// that sent it and the one file, then answers it.
void _logIsolateMain((LogOutputSettings, SendPort) start) {
  final (settings, owner) = start;
  final writer = _LogWriter(settings);
  late final RawReceivePort inbox;
  inbox = RawReceivePort((Object? message) {
    switch (message) {
      case final List<Object?> batch:
        writer.write(batch);
      case final LogOutputSettings settings:
        writer.configure(settings);
      case _Finish(:final reply):
        writer.close();
        inbox.close();
        reply.send(const _Finished());
    }
  }, 'spring-log-inbox');
  owner.send(inbox.sendPort);
}

final class _LogWriter {
  _LogWriter(LogOutputSettings settings) {
    configure(settings);
  }

  static const header = 5;
  static const slots = 9;

  final _consoles = <SendPort, ConsoleAppender?>{};
  FileAppender? _file;
  // The isolate of the batch being written: what %t prints.
  var _isolate = 'main';

  String _thread() => _isolate;

  void configure(LogOutputSettings settings) {
    logPatternOrigin = settings.origin;
    _file?.close();
    _file = null;
    final file = settings.file;
    if (file == null) {
      return;
    }
    try {
      _file = file.open(thread: _thread);
    } on Object catch (error) {
      _log.error(
        'Cannot open the log file ${file.path} (logging goes on without '
        'it): $error',
      );
    }
  }

  void write(List<Object?> batch) {
    final answer = batch[0]! as SendPort;
    _isolate = batch[1]! as String;
    switch (batch[2]) {
      case final ConsoleOutputSettings console:
        _consoles[answer] = console.open(thread: _thread);
      case false:
        _consoles[answer] = null;
    }
    final records = _decode(batch);
    if (batch[3] != true) {
      try {
        _consoles[answer]?.writeAll(records);
      } on Object catch (_) {
        // A broken console must not keep the lines from the file.
      }
    }
    if (_file case final file?) {
      records.forEach(file.append);
      file.flush();
    }
    // Counted before the answer: the isolate that logs may read the count
    // before it receives the answer, never after.
    if (batch[4] case final int address when address != 0) {
      WrittenRecords.add(address, records.length);
    }
    answer.send(records.length);
  }

  static List<SpringLogRecord> _decode(List<Object?> batch) {
    final records = <SpringLogRecord>[];
    for (var i = header; i + slots <= batch.length; i += slots) {
      final error = batch[i + 3] as String?;
      final stack = batch[i + 4] as String?;
      final fields = batch[i + 5] as List<Object?>?;
      final micros = batch[i + 6]! as int;
      records.add(
        SpringLogRecord(
          SpringLogLevel.values[batch[i]! as int],
          batch[i + 1]! as String,
          batch[i + 2]! as String,
          error: error == null ? null : _LoggedError(error),
          stackTrace: stack == null ? null : StackTrace.fromString(stack),
          fields: fields == null
              ? const {}
              : {
                  for (var f = 0; f + 1 < fields.length; f += 2)
                    fields[f]! as String: fields[f + 1],
                },
          time: DateTime.fromMicrosecondsSinceEpoch(
            micros,
            isUtc: batch[i + 7]! as bool,
          ),
          sequence: batch[i + 8]! as int,
        ),
      );
    }
    return records;
  }

  void close() {
    _file?.close();
    _file = null;
  }
}

// An error of another isolate, as the text it printed there.
final class _LoggedError {
  const _LoggedError(this.text);

  final String text;

  @override
  String toString() => text;
}
