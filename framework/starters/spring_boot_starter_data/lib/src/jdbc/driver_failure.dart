/// Why a driver cannot open a database, with what to do about it: the
/// `cause` of the `SqlError` of the connection, when the driver knows more
/// than the database said. The starter's failure analyzer shows it when it
/// stops the start.
final class DriverFailure implements Exception {
  /// A failure described by [message], ended by [action].
  const DriverFailure(this.message, {required this.action});

  /// What is wrong.
  final String message;

  /// What to do.
  final String action;

  @override
  String toString() => 'DriverFailure: $message';
}
