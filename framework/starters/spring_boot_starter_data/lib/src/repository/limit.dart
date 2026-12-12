/// The most results a query reads: [Limit.of] a number, or
/// [Limit.unlimited] for all of them.
///
/// A derived query may take one as a parameter, a cut of its result
/// chosen by the caller instead of by the name (`findFirst10By...`):
///
/// ```dart
/// abstract interface class NoteRepository
///     implements DataRepository<Note, int> {
///   Future<List<Note>> findByAuthorOrderByCreatedAtDesc(
///     String author,
///     Limit limit,
///   );
/// }
///
/// final latest = await notes.findByAuthorOrderByCreatedAtDesc(
///   'ada',
///   Limit.of(10),
/// );
/// ```
///
/// A `Limit` stands beside a `Sort`, never beside a `Pageable` (which has
/// its own size) nor a `First`/`Top` of the name; for a method that
/// returns a `Window` it is the size of the window. [Limit.unlimited],
/// like a `null` argument, reads every result.
///
/// The type makes no assumption on the sign of [max]: a repository
/// refuses a negative one, and reads nothing for zero.
///
/// Spring (Java): `org.springframework.data.domain.Limit`.
sealed class Limit {
  const Limit._();

  /// A limit of [max] results.
  const factory Limit.of(int max) = _Limited;

  /// No limit: every result. [isUnlimited] is `true` and [max] throws.
  const factory Limit.unlimited() = _Unlimited;

  /// The most results to read. Throws a [StateError] for [Limit.unlimited],
  /// which has none: check [isLimited] first.
  int get max;

  /// Whether the results are cut at [max] ([Limit.of]).
  bool get isLimited;

  /// Whether every result is read ([Limit.unlimited]).
  bool get isUnlimited => !isLimited;
}

final class _Limited extends Limit {
  const _Limited(this.max) : super._();

  @override
  final int max;

  @override
  bool get isLimited => true;

  @override
  bool operator ==(Object other) => other is _Limited && other.max == max;

  @override
  int get hashCode => max.hashCode;

  @override
  String toString() => 'Limit [$max]';
}

final class _Unlimited extends Limit {
  const _Unlimited() : super._();

  @override
  int get max => throw StateError(
    'Unlimited does not define max: check isLimited before reading max',
  );

  @override
  bool get isLimited => false;

  @override
  bool operator ==(Object other) => other is _Unlimited;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'Limit [unlimited]';
}
