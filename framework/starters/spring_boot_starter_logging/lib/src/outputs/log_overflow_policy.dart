import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';

/// How a queue of log records written later stays bounded: the
/// asynchronous console and file (`logging.async.*`) and
/// `BatchLogAppender` keep their records by it.
///
/// The queue has two ceilings: [queueSize] records, and [maxInMemorySize]
/// bytes, each record counted as [sizeOf] gives. From 80% of either on,
/// a record below WARN is dropped and counted ([admit] answers
/// [LogAdmission.discarded]); a warning or an error is taken up to the
/// ceilings, at which the queue is full ([LogAdmission.full]): the queue
/// then makes the caller wait for room, or drops the record and counts
/// it ([drop]). An empty queue takes any one record. Once fewer than 80%
/// wait again, [takeDropped] gives the records dropped meanwhile, by
/// level, to report in one line.
final class LogOverflowPolicy {
  /// The policy of a queue of at most [queueSize] records and
  /// [maxInMemorySize] bytes; both must be positive.
  LogOverflowPolicy({required this.queueSize, required this.maxInMemorySize})
    : mark = _fourFifths(queueSize),
      byteMark = _fourFifths(maxInMemorySize) {
    if (queueSize < 1) {
      throw ArgumentError.value(queueSize, 'queueSize', 'must be positive');
    }
    if (maxInMemorySize < 1) {
      throw ArgumentError.value(
        maxInMemorySize,
        'maxInMemorySize',
        'must be positive',
      );
    }
  }

  static int _fourFifths(int size) => size * 4 ~/ 5 < 1 ? 1 : size * 4 ~/ 5;

  /// The most records that wait.
  final int queueSize;

  /// The most bytes the waiting records are counted as.
  final int maxInMemorySize;

  /// From how many waiting records on the ones below WARN are dropped:
  /// 80% of [queueSize].
  final int mark;

  /// From how many waiting bytes on the records below WARN are dropped:
  /// 80% of [maxInMemorySize].
  final int byteMark;

  /// What a record is counted as besides its message: the object, its
  /// time, level and logger.
  static const recordOverhead = 128;

  /// The bytes [record] is counted as while it waits: two a character of
  /// its message, the most a string takes in memory, and
  /// [recordOverhead]. The log isolate's queue adds the error, the stack
  /// trace and the fields once they are text.
  static int sizeOf(SpringLogRecord record) =>
      recordOverhead + 2 * record.message.length;

  final _dropped = List<int>.filled(SpringLogLevel.values.length, 0);
  var _total = 0;
  DateTime? _since;

  /// This policy with the ceilings [queueSize] and [maxInMemorySize]: this
  /// one when they are its own, else a new one that keeps the drops not
  /// reported yet.
  LogOverflowPolicy resized({
    required int queueSize,
    required int maxInMemorySize,
  }) {
    if (queueSize == this.queueSize &&
        maxInMemorySize == this.maxInMemorySize) {
      return this;
    }
    final policy = LogOverflowPolicy(
      queueSize: queueSize,
      maxInMemorySize: maxInMemorySize,
    );
    policy._dropped.setAll(0, _dropped);
    policy
      .._total = _total
      .._since = _since;
    return policy;
  }

  /// The records dropped since the last report.
  int get dropped => _total;

  /// Whether a record of [level], counted as [size] bytes, joins a queue
  /// where [records] records of [bytes] bytes wait; a record below WARN
  /// that does not is counted as dropped here.
  LogAdmission admit(SpringLogLevel level, int size, int records, int bytes) {
    if (records == 0) {
      return LogAdmission.admitted;
    }
    if (level.index < SpringLogLevel.warning.index) {
      if (records < mark && bytes + size <= byteMark) {
        return LogAdmission.admitted;
      }
      drop(level);
      return LogAdmission.discarded;
    }
    return records < queueSize && bytes + size <= maxInMemorySize
        ? LogAdmission.admitted
        : LogAdmission.full;
  }

  /// Counts a record of [level] as dropped: one a full queue could not
  /// take.
  void drop(SpringLogLevel level) {
    _since ??= DateTime.now();
    _dropped[level.index]++;
    _total++;
  }

  /// The records dropped, to report now that only [records] records of
  /// [bytes] bytes wait, under 80% of both ceilings; `null` while there
  /// is nothing to report or the queue is still that full. Reported once:
  /// the count starts again.
  DroppedLogRecords? takeDropped(int records, int bytes) {
    final since = _since;
    if (since == null || records >= mark || bytes >= byteMark) {
      return null;
    }
    final dropped = DroppedLogRecords._(List.unmodifiable(_dropped), since);
    _dropped.fillRange(0, _dropped.length, 0);
    _total = 0;
    _since = null;
    return dropped;
  }
}

/// What [LogOverflowPolicy.admit] says of a record.
enum LogAdmission {
  /// It joins the queue.
  admitted,

  /// It is below WARN and the queue is 80% full: dropped, and counted.
  discarded,

  /// It is a warning or an error, and the queue is full: the caller waits
  /// for room, or it is dropped ([LogOverflowPolicy.drop]).
  full,
}

/// The records a queue dropped between two reports, by level, from
/// [since] on.
final class DroppedLogRecords {
  DroppedLogRecords._(this._counts, this.since);

  final List<int> _counts;

  /// When the first of them was dropped.
  final DateTime since;

  /// How many were dropped.
  int get total => _counts.fold(0, (sum, count) => sum + count);

  /// How many of [level] were dropped.
  int of(SpringLogLevel level) => _counts[level.index];

  /// `1205 log records (1200 INFO, 5 WARN) since
  /// 2026-12-10T20:58:01.123456Z`: the levels with drops, the time in UTC.
  @override
  String toString() {
    final levels = [
      for (final level in SpringLogLevel.values)
        if (of(level) > 0) '${of(level)} ${LogPattern.levelName(level)}',
    ];
    final total = this.total;
    return '$total log record${total == 1 ? '' : 's'} '
        '(${levels.join(', ')}) since ${since.toUtc().toIso8601String()}';
  }
}

/// [bytes] as a property writes a size: `32MB`, `512KB`, else in bytes.
String describeDataSize(int bytes) {
  const kilobyte = 1024;
  const megabyte = 1024 * kilobyte;
  if (bytes % megabyte == 0) {
    return '${bytes ~/ megabyte}MB';
  }
  if (bytes % kilobyte == 0) {
    return '${bytes ~/ kilobyte}KB';
  }
  return '${bytes}B';
}
