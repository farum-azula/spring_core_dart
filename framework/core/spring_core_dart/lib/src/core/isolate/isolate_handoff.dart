/// What a pool of isolates hands each isolate it starts, besides the
/// application: values the application's first isolate [contribute]s, so
/// that the others join what exists once for the process instead of
/// making their own, such as the isolate that writes the log file.
///
/// Every isolate of a pool (the web server's `server.isolates.*`) runs
/// the whole application again, with beans of its own. A pool calls
/// [collect] in the isolate that starts another, and [receive] in the new
/// isolate before its application starts there; code in that isolate
/// reads a value with [received]. The pool does not know what it hands
/// over, so a library adds its own without the pool depending on it.
///
/// ```dart
/// // In the first isolate: the port of the one writer of the audit file.
/// IsolateHandoff.contribute('neon.audit', () => auditWriter.sendPort);
///
/// // In every isolate, as its application starts.
/// final writer =
///     IsolateHandoff.received('neon.audit') as SendPort? ?? startWriter();
/// ```
///
/// Spring has no counterpart: its beans share one JVM.
abstract final class IsolateHandoff {
  static final _contributions = <String, Object? Function()>{};
  static Map<String, Object?> _received = const {};

  /// Hands what [value] returns to every isolate a pool starts from now
  /// on, under [name]. It is called each time an isolate starts, so what
  /// it returns may change; `null` hands nothing. The value must be one
  /// that can be sent to another isolate of the program (numbers, text,
  /// lists and maps of them, a `SendPort`). A second call with the same
  /// [name] replaces the first.
  static void contribute(String name, Object? Function() value) =>
      _contributions[name] = value;

  /// Stops handing [name] to the isolates started from now on.
  static void withdraw(String name) => _contributions.remove(name);

  /// What to hand an isolate about to start, by name: the value of each
  /// contribution now, without the `null`s and without a contribution that
  /// throws. A pool calls it in the isolate that starts the other.
  static Map<String, Object?> collect() => {
    for (final MapEntry(:key, :value) in _contributions.entries)
      key: ?_valueOf(value),
  };

  static Object? _valueOf(Object? Function() contribution) {
    try {
      return contribution();
    } on Object {
      return null;
    }
  }

  /// Gives this isolate the [values] the isolate that started it
  /// collected: a pool calls it in the new isolate before its application
  /// starts.
  static void receive(Map<String, Object?> values) =>
      _received = Map.unmodifiable(values);

  /// The value handed under [name] by the isolate that started this one;
  /// `null` in an isolate no pool started, and when nothing was handed
  /// under that name.
  static Object? received(String name) => _received[name];
}
