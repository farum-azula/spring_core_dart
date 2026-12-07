/// Spaces out the messages a bot sends, so it stays within Telegram's
/// limit (about 30 messages a second in all): each send waits its turn,
/// at most [messagesPerSecond] a second, evenly.
///
/// Only calls that send a message count (`send…`, `copy…`, `forward…`);
/// the others go at once.
final class MessageSendLimiter {
  /// A limiter of [messagesPerSecond]; [now] and [wait] are the clock
  /// (replaced in tests).
  MessageSendLimiter({
    this.messagesPerSecond = 30,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
  }) : _now = now ?? DateTime.now,
       _wait = wait ?? Future<void>.delayed {
    if (messagesPerSecond <= 0) {
      throw ArgumentError.value(messagesPerSecond, 'messagesPerSecond');
    }
  }

  /// The most messages a second.
  final int messagesPerSecond;

  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;
  DateTime? _next;

  /// Whether calls of [method] count as messages.
  static bool sendsMessage(String method) =>
      method.startsWith('send') ||
      method.startsWith('copy') ||
      method.startsWith('forward');

  /// Waits for the turn of a call of [method].
  Future<void> acquire(String method) async {
    if (!sendsMessage(method)) {
      return;
    }
    final now = _now();
    final next = _next;
    final start = next == null || next.isBefore(now) ? now : next;
    _next = start.add(
      Duration(
        microseconds: Duration.microsecondsPerSecond ~/ messagesPerSecond,
      ),
    );
    if (start.isAfter(now)) {
      await _wait(start.difference(now));
    }
  }
}
