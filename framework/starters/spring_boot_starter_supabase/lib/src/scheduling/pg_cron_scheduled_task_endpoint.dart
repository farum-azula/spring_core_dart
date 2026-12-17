import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_task_scheduler.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/scheduled_task_signature.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.supabase.scheduling');

/// The endpoint pg_cron calls to run a `@Scheduled` method
/// (`spring.supabase.scheduling.mode: pg-cron`): `POST <path>/<task>`,
/// `/_spring/scheduled/reportJobs.nightly` by default.
///
/// A call is taken only when all of this holds, and is otherwise answered
/// as if there were no endpoint (the 404 of the dispatcher), so that
/// nobody learns which tasks exist:
///
/// - the method is POST and the path is [path], a slash and one task id;
/// - [slotHeader] is a time in UTC to the second, at most [window] old and
///   at most [clockSkew] ahead;
/// - [signatureHeader] is the HMAC-SHA256 of the task and the slot under
///   the secret ([ScheduledTaskSignature]), compared in constant time;
/// - the task is one of [tasks].
///
/// It answers 202 at once and runs the task in the background, handed to
/// [work] (on an Edge Function, `EdgeRuntime.waitUntil`). The run first
/// takes the lock of its slot in [locks], and never gives it back: a call
/// sent again, to this instance or another, finds it taken and runs
/// nothing. The lock keys of a task's slots are a few, used in turn (the
/// slot's number modulo how many slots fit in the window and twice the
/// skew, plus two), each held until its slot is out of the window of an
/// instance whose clock is behind by the skew. Then the run
/// takes the lock of the task itself, so it never overlaps the run before:
/// while that one goes on, the slot is skipped and logged. That lock
/// lasts at most [maxHold], is renewed at half of it during the run, and
/// is given up when the run ends.
///
/// The running application only checks: the jobs, the secrets in Vault
/// and the extensions come from the migration that
/// `dart run spring_boot_starter_supabase:schedules` writes, applied at
/// deploy time.
///
/// Spring (Java): none.
final class PgCronScheduledTaskEndpoint implements HandlerMapping, Ordered {
  /// The endpoint for [tasks], taking calls signed with [secret].
  PgCronScheduledTaskEndpoint({
    required this.tasks,
    required String secret,
    required this.locks,
    this.work = const UnawaitedWorkTracker(),
    this.path = defaultPath,
    this.window = const Duration(minutes: 5),
    this.clockSkew = const Duration(seconds: 30),
    this.maxHold = const Duration(minutes: 10),
    DateTime Function()? now,
  }) : _signature = ScheduledTaskSignature(secret),
       _now = now ?? DateTime.now {
    if (!pathPattern.hasMatch(path)) {
      throw ArgumentError.value(path, 'path', pathRule);
    }
    for (final (value, name) in [
      (window, 'window'),
      (maxHold, 'maxHold'),
    ]) {
      if (value <= Duration.zero) {
        throw ArgumentError.value(value, name, 'must be positive');
      }
    }
    if (clockSkew.isNegative) {
      throw ArgumentError.value(clockSkew, 'clockSkew', 'must not be negative');
    }
  }

  /// The path of `spring.supabase.scheduling.path` by default.
  static const String defaultPath = '/_spring/scheduled';

  /// What a [path] may be: segments of letters, digits, `_`, `.` and `-`,
  /// each after a `/`. The deploy's migration writes it into SQL.
  static final RegExp pathPattern = RegExp(r'^(/[A-Za-z0-9_.-]+)+$');

  /// [pathPattern] in words, for the errors.
  static const String pathRule =
      'it must start with /, not end with /, and hold only letters, digits '
      'and / _ . -, like $defaultPath';

  /// The header with the slot, `2026-12-16T10:05:00Z`.
  static const String slotHeader = 'X-Spring-Scheduled-Slot';

  /// The header with the signature, 64 hex digits.
  static const String signatureHeader = 'X-Spring-Scheduled-Signature';

  /// The order of the mapping: before the controllers and the static
  /// resources, so neither can take its path.
  static const int mappingOrder = -10;

  /// The tasks it runs.
  final PgCronTaskScheduler tasks;

  /// Where the locks of the slots and of the tasks are; shared by every
  /// instance of the application.
  final LockRegistry locks;

  /// Takes the runs, which go on after the answer.
  final BackgroundWorkTracker work;

  /// Where the calls come (`spring.supabase.scheduling.path`).
  final String path;

  /// How old a slot may be (`spring.supabase.scheduling.window`).
  final Duration window;

  /// How far ahead of this clock a slot may be
  /// (`spring.supabase.scheduling.clock-skew`).
  final Duration clockSkew;

  /// The longest lease of a task's lock
  /// (`spring.task.scheduling.lock.max-hold`).
  final Duration maxHold;

  final ScheduledTaskSignature _signature;
  final DateTime Function() _now;

  @override
  int get order => mappingOrder;

  @override
  FutureOr<HttpHandler?> getHandler(ServerHttpRequest request) {
    if (request.method != HttpMethod.post ||
        !request.path.startsWith('$path/')) {
      return null;
    }
    final String id;
    try {
      id = Uri.decodeComponent(request.path.substring(path.length + 1));
    } on ArgumentError {
      return null;
    }
    if (id.isEmpty || id.contains('/')) {
      return null;
    }
    final slot = request.headers[slotHeader] ?? '';
    final time = ScheduledTaskSignature.parseSlot(slot);
    if (time == null) {
      return null;
    }
    final now = _now();
    if (now.difference(time) > window || time.difference(now) > clockSkew) {
      return null;
    }
    final signature = request.headers[signatureHeader] ?? '';
    if (!_signature.verify(id, slot, signature)) {
      return null;
    }
    final task = tasks.task(id);
    if (task == null || task.isCancelled) {
      return null;
    }
    return FunctionHttpHandler((request, response) async {
      work.track(_runSlot(task, slot, time));
      await response.send(
        202,
        jsonEncode({'task': task.id, 'slot': slot}),
        contentType: 'application/json',
      );
    });
  }

  // The lock key of the slot [time] of [task]: one of a few, used in turn,
  // so that the store keeps a bounded number of rows per task. A slot's
  // lock lasts until the window and the skew have passed on the clock of
  // an instance behind by the skew; the next slot of the same key may be
  // taken by an instance ahead by the skew: the keys cover the window and
  // twice the skew, and two slots more.
  String _slotKey(PgCronTask task, DateTime time) {
    final slotSeconds = task.schedule.slot.inSeconds;
    final keys = ((window + clockSkew * 2).inSeconds / slotSeconds).ceil() + 2;
    final number = time.millisecondsSinceEpoch ~/ 1000 ~/ slotSeconds;
    return '${task.id}@${number % keys}';
  }

  Future<void> _runSlot(PgCronTask task, String slot, DateTime time) async {
    final DistributedLock taskLock;
    try {
      // Held until the slot is out of the window of every instance, whose
      // clock may be behind this one's by the clock skew: a call sent
      // again finds it taken, and later calls of the slot are refused
      // anyway.
      final slotLock = locks.obtain(_slotKey(task, time));
      var lease = time.add(window + clockSkew).difference(_now()) + _slack;
      if (lease < _slack) {
        lease = _slack;
      }
      if (!await slotLock.tryLock(lease: lease)) {
        _log.debug(
          () =>
              '@Scheduled ${task.name}: the slot $slot has run already (a '
              'call sent again)',
        );
        return;
      }
      taskLock = locks.obtain(task.id);
      if (!await taskLock.tryLock(lease: maxHold)) {
        _log.info(
          '@Scheduled ${task.name} skips the slot $slot: its run before '
          'still runs',
        );
        return;
      }
    } on Object catch (error, stackTrace) {
      _log.error(
        '@Scheduled ${task.name} did not run for the slot $slot: its lock '
        'could not be taken',
        error: error,
        stackTrace: stackTrace,
        fields: {'task': task.name},
      );
      return;
    }
    final renewal = Timer.periodic(maxHold ~/ 2, (timer) {
      unawaited(
        _renew(task, taskLock).then((kept) {
          if (!kept) {
            timer.cancel();
          }
        }),
      );
    });
    try {
      await task.run();
    } finally {
      renewal.cancel();
      try {
        await taskLock.unlock();
      } on LockLostException {
        _lost(task);
      } on Object catch (error) {
        _log.warning(
          "The lock '${task.id}' of ${task.name} could not be given up "
          '($error); it is free when its lease runs out',
        );
      }
    }
  }

  static const _slack = Duration(seconds: 1);

  // A new lease for the task's lock; false when it was lost.
  Future<bool> _renew(PgCronTask task, DistributedLock lock) async {
    try {
      await lock.renew(maxHold);
      return true;
    } on LockLostException {
      _lost(task);
      return false;
    } on Object catch (error) {
      _log.warning(
        "The lease of the lock '${task.id}' of ${task.name} could not be "
        'renewed ($error); it is tried again while the run goes on',
      );
      return true;
    }
  }

  void _lost(PgCronTask task) => _log.warning(
    "The lease of the lock '${task.id}' ran out during a run of "
    '${task.name} and another holder took it: the task may have run twice '
    'at once. Raise spring.task.scheduling.lock.max-hold above the longest '
    'run',
  );

  @override
  String toString() => 'PgCronScheduledTaskEndpoint($path)';
}
