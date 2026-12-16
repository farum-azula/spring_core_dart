import 'dart:math';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show InvalidDataAccessResourceUsageException;
import 'package:spring_boot_starter_supabase/src/data/postgrest_answers.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// The locks in a table of the Supabase project, through its REST API:
/// the [LockRegistry] every server and every Edge Function instance of
/// the project shares, the one `spring.task.scheduling.lock.registry:
/// supabase` gives the locks of `@Scheduled`.
///
/// A lock is a row of [table] (`spring.supabase.lock-registry.table`,
/// default `spring_lock`): its key, its holder (a random id of the lock
/// object) and the end of its lease on the database's clock. Taking and
/// renewing it are one call each of a database function
/// ([acquireFunction], [renewFunction]: one `insert ... on conflict do
/// update ... where` and one `update`, atomic in the database whatever
/// the number of callers); giving it up is one `DELETE` of the holder's
/// row. Every call is made as the service role (the table and the
/// functions are closed to `anon` and `authenticated`), whoever is signed
/// in.
///
/// The table and the functions come from the application's migration,
/// which `dart run spring_boot_starter_supabase:migrations` writes; the
/// functions run as their caller (`security invoker`) and touch only the
/// table. The running application creates nothing.
///
/// ```dart
/// final registry = SupabaseLockRegistry(http: http, credentials: credentials);
/// final lock = registry.obtain('report:monthly');
/// if (await lock.tryLock(lease: const Duration(minutes: 5))) { ... }
/// ```
///
/// Spring Integration (Java): `JdbcLockRegistry` on a
/// `DefaultLockRepository`, here over the REST API of the project.
final class SupabaseLockRegistry implements LockRegistry {
  /// A registry over the REST API of [http], called as the service role
  /// of [credentials]; the functions and the table in [schema] (the
  /// project's default unless given). Throws an [ArgumentError] when
  /// [table] is no lower-case SQL name short enough for its functions'.
  SupabaseLockRegistry({
    required this.http,
    required this.credentials,
    this.table = 'spring_lock',
    this.schema,
    this.idleBetweenTries = const Duration(milliseconds: 100),
  }) {
    checkTableName(table);
  }

  static final _name = RegExp(r'^[a-z_][a-z0-9_]*$');

  /// The longest table name: its functions' names (`<table>_acquire`)
  /// are within PostgreSQL's 63 characters.
  static const maxTableNameLength = 55;

  static final _random = Random.secure();

  /// Throws an [ArgumentError] when [table] is not a lower-case SQL name
  /// of at most [maxTableNameLength] characters: it names the table of the
  /// REST API and the functions.
  static void checkTableName(String table) {
    if (!_name.hasMatch(table) || table.length > maxTableNameLength) {
      throw ArgumentError.value(
        table,
        'table',
        'The lock table is a lower-case SQL name (letters, digits and _) of '
            'at most $maxTableNameLength characters',
      );
    }
  }

  /// The client of the project's REST API.
  final SupabaseHttp http;

  /// The credentials whose service role makes the calls.
  final SupabaseCredentials credentials;

  /// The table of the locks.
  final String table;

  /// The schema of the table and the functions (`Content-Profile`);
  /// `null` for the project's default.
  final String? schema;

  /// How long a waiting [DistributedLock.tryLock] pauses between tries.
  final Duration idleBetweenTries;

  /// The function that takes a lock: `<table>_acquire`.
  String get acquireFunction => '${table}_acquire';

  /// The function that renews a lease: `<table>_renew`.
  String get renewFunction => '${table}_renew';

  @override
  DistributedLock obtain(String key) {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'A lock has a key');
    }
    return _SupabaseLock(this, key, _holder());
  }

  static String _holder() => [
    for (var i = 0; i < 16; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  // Whether [function] did what it was called for.
  Future<bool> _call(String function, Map<String, Object> arguments) async {
    final response = await _send(
      HttpMethod.post,
      '/rpc/${Uri.encodeComponent(function)}',
      json: arguments,
      what: 'function $function',
    );
    return PostgrestAnswers.answer(response, 'function $function') == true;
  }

  // How many rows of [holder]'s lock on [key] the delete removed.
  Future<int> _release(String key, String holder) async {
    final response = await _send(
      HttpMethod.delete,
      '/${Uri.encodeComponent(table)}',
      query: [
        MapEntry('lock_key', 'eq.$key'),
        MapEntry('holder', 'eq.$holder'),
      ],
      prefer: 'count=exact,return=minimal',
      what: table,
    );
    return PostgrestAnswers.totalOf(response, table);
  }

  Future<HttpResponse> _send(
    HttpMethod method,
    String path, {
    required String what,
    List<MapEntry<String, String>> query = const [],
    Object? json,
    String? prefer,
  }) async {
    try {
      return PostgrestAnswers.checked(
        await credentials.asServiceRole(
          () => PostgrestAnswers.guard(
            () => http.send(
              SupabaseService.rest,
              method,
              path,
              query: query,
              headers: {'Content-Profile': ?schema, 'Prefer': ?prefer},
              json: json,
            ),
          ),
        ),
        what,
      );
    } on InvalidDataAccessResourceUsageException catch (error) {
      throw StateError(
        'The locks of ${ConditionalOnLockRegistry.registryProperty}=supabase '
        'need the table $table and its functions $acquireFunction and '
        '$renewFunction in the project ($error): write the migration with '
        '`dart run spring_boot_starter_supabase:migrations --output '
        'supabase/migrations` and apply it',
      );
    }
  }

  @override
  String toString() => 'SupabaseLockRegistry($table)';
}

final class _SupabaseLock implements DistributedLock {
  _SupabaseLock(this._registry, this.key, this._holder);

  final SupabaseLockRegistry _registry;
  final String _holder;

  @override
  final String key;

  var _held = false;

  Map<String, Object> _arguments(Duration lease) => {
    'p_key': key,
    'p_holder': _holder,
    'p_lease': lease.inMicroseconds / 1e6,
  };

  @override
  Future<bool> tryLock({
    required Duration lease,
    Duration wait = Duration.zero,
  }) async {
    _checkLease(lease);
    if (wait.isNegative) {
      throw ArgumentError.value(wait, 'wait', 'must not be negative');
    }
    var left = wait;
    while (true) {
      final taken = await _registry._call(
        _registry.acquireFunction,
        _arguments(lease),
      );
      if (taken) {
        return _held = true;
      }
      _held = false;
      if (left <= Duration.zero) {
        return false;
      }
      final idle = _registry.idleBetweenTries;
      final pause = left < idle ? left : idle;
      await Future<void>.delayed(pause);
      left -= pause;
    }
  }

  @override
  Future<void> renew(Duration lease) async {
    _checkLease(lease);
    _checkHeld('renew');
    final renewed = await _registry._call(
      _registry.renewFunction,
      _arguments(lease),
    );
    if (!renewed) {
      _held = false;
      throw LockLostException(key, 'table ${_registry.table}');
    }
  }

  @override
  Future<void> unlock() async {
    _checkHeld('unlock');
    _held = false;
    final released = await _registry._release(key, _holder);
    if (released != 1) {
      throw LockLostException(key, 'table ${_registry.table}');
    }
  }

  void _checkHeld(String action) {
    if (!_held) {
      throw StateError(
        "Cannot $action the lock '$key': this holder does not have it "
        '(take it with tryLock first)',
      );
    }
  }

  static void _checkLease(Duration lease) {
    if (lease <= Duration.zero) {
      throw ArgumentError.value(lease, 'lease', 'must be positive');
    }
  }

  @override
  String toString() =>
      "DistributedLock('$key', ${_held ? 'held' : 'free'}, "
      'table ${_registry.table})';
}
