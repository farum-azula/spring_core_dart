import 'package:spring_boot_dart/spring_boot_dart.dart';

/// What an output that writes later does when it falls behind: from 80%
/// of [queueSize] records waiting on, it drops the records below warnings
/// and counts them; warnings and errors are always kept, past
/// [queueSize] too. Once fewer wait again, [takeDropped] gives the count
/// to report, once.
///
/// The asynchronous console and file (`logging.async.queue-size`) and
/// `BatchLogAppender` keep records by it.
final class LogOverflowPolicy {
  /// The policy of a queue of [queueSize] records.
  LogOverflowPolicy(this.queueSize)
    : mark = queueSize * 4 ~/ 5 < 1 ? 1 : queueSize * 4 ~/ 5 {
    if (queueSize < 1) {
      throw ArgumentError.value(queueSize, 'queueSize', 'must be positive');
    }
  }

  /// How many records may wait.
  final int queueSize;

  /// From how many waiting records on the ones below warnings are dropped:
  /// 80% of [queueSize].
  final int mark;

  /// The records dropped since the last report.
  int get dropped => _dropped;
  int _dropped = 0;

  /// Whether a record of [level] is kept while [waiting] records wait;
  /// counts it as dropped when not.
  bool keeps(SpringLogLevel level, int waiting) {
    if (waiting < mark || level.index >= SpringLogLevel.warning.index) {
      return true;
    }
    _dropped++;
    return false;
  }

  /// The records dropped, to report now that only [waiting] records wait,
  /// fewer than [mark]; `0` while there is nothing to report or the queue
  /// is still full. Reported once: the count starts again.
  int takeDropped(int waiting) {
    if (_dropped == 0 || waiting >= mark) {
      return 0;
    }
    final dropped = _dropped;
    _dropped = 0;
    return dropped;
  }
}
