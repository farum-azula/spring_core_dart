@Tags(['supabase'])
library;

// The endpoint pg_cron calls (POST /_spring/scheduled/{task}): a call
// signed with the secret for its task and slot, in time, answers 202 at
// once and runs the task in the background; anything else is answered as
// if there were no endpoint (404). A slot runs once, whoever sends it
// again, and a run never overlaps the one before.
import 'dart:async';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _secret = '0123456789abcdef0123456789abcdef';
final _now = DateTime.utc(2026, 12, 16, 10, 5, 20);
const _slot = '2026-12-16T10:05:00Z';

/// Keeps the work handed to it, as a function's `waitUntil` does.
final class KeptWork implements BackgroundWorkTracker {
  final work = <Future<void>>[];

  @override
  void track(Future<void> work) => this.work.add(work);

  Future<void> settle() async {
    while (work.isNotEmpty) {
      final pending = List.of(work);
      work.clear();
      await Future.wait(pending);
    }
  }
}

/// Records the keys asked of [delegate].
final class KeysRegistry implements LockRegistry {
  KeysRegistry(this.delegate);

  final LockRegistry delegate;
  final keys = <String>[];

  @override
  DistributedLock obtain(String key) {
    keys.add(key);
    return delegate.obtain(key);
  }
}

final class _Errors implements ErrorHandler {
  final errors = <Object>[];

  @override
  void handleError(Object error, StackTrace stackTrace) => errors.add(error);
}

void main() {
  late DateTime now;
  late DefaultLockRegistry registry;
  late KeptWork kept;

  setUp(() {
    now = _now;
    registry = DefaultLockRegistry(now: () => now);
    kept = KeptWork();
  });

  // The scheduler with the task [id] (cron every five minutes) whose run is
  // [run].
  PgCronTaskScheduler scheduler(
    FutureOr<void> Function() run, {
    String id = 'jobs.report',
    Trigger? trigger,
    ErrorHandler? errorHandler,
  }) {
    final tasks = PgCronTaskScheduler(
      now: () => now,
      errorHandler: errorHandler,
    );
    tasks.register(
      run,
      ScheduledTaskDefinition(
        id: id,
        name: 'Jobs.report',
        beanName: 'jobs',
        methodName: 'report',
        trigger:
            trigger ??
            CronTrigger(CronExpression.parse('0 */5 * * * *'), utc: true),
        scheduler: tasks,
      ),
    );
    return tasks;
  }

  // An instance whose clock is [ahead] of the registry's (behind when
  // negative).
  PgCronScheduledTaskEndpoint endpoint(
    PgCronTaskScheduler tasks, {
    LockRegistry? locks,
    Duration ahead = Duration.zero,
    Duration clockSkew = const Duration(seconds: 30),
  }) => PgCronScheduledTaskEndpoint(
    tasks: tasks,
    secret: _secret,
    locks: locks ?? registry,
    work: kept,
    clockSkew: clockSkew,
    now: () => now.add(ahead),
  );

  String sign(String task, String slot, [String secret = _secret]) =>
      ScheduledTaskSignature(secret).sign(task, slot);

  // A call of pg_cron for [task]; null headers leave them out. The answer
  // is 404 when no handler takes it, as the dispatcher would give.
  Future<MockServerHttpResponse> call(
    PgCronScheduledTaskEndpoint endpoint, {
    String task = 'jobs.report',
    String? slot = _slot,
    String? signature,
    bool signed = true,
    HttpMethod method = HttpMethod.post,
    String? path,
  }) async {
    final headers = HttpHeaders()..contentType = 'application/json';
    if (slot != null) {
      headers.set(PgCronScheduledTaskEndpoint.slotHeader, slot);
    }
    final sent =
        signature ?? (signed && slot != null ? sign(task, slot) : null);
    if (sent != null) {
      headers.set(PgCronScheduledTaskEndpoint.signatureHeader, sent);
    }
    final request = MockServerHttpRequest(
      method,
      path ?? '/_spring/scheduled/${Uri.encodeComponent(task)}',
      headers: headers,
    )..setBody('{}');
    final response = MockServerHttpResponse();
    final handler = await endpoint.getHandler(request);
    if (handler == null) {
      response.statusCode = 404;
      return response;
    }
    await handler.handle(request, response);
    return response;
  }

  group('a call pg_cron signed', () {
    test(
      'answers 202 at once and runs the task once, in the background',
      () async {
        var runs = 0;
        final target = endpoint(scheduler(() => runs++));
        final response = await call(target);
        expect(response.statusCode, 202);
        expect(response.json, {'task': 'jobs.report', 'slot': _slot});
        expect(kept.work, hasLength(1));
        await kept.settle();
        expect(runs, 1);
        expect(target.tasks.tasks.single.runs, 1);
      },
    );

    test('the answer goes out before the task ends', () async {
      final running = Completer<void>();
      final target = endpoint(scheduler(() => running.future));
      final response = await call(target);
      expect(response.statusCode, 202);
      expect(response.isCommitted, isTrue);
      running.complete();
      await kept.settle();
    });

    test('a slot within the clock skew ahead of now is taken', () async {
      var runs = 0;
      final target = endpoint(scheduler(() => runs++));
      now = DateTime.utc(2026, 12, 16, 10, 4, 50);
      expect((await call(target)).statusCode, 202);
      await kept.settle();
      expect(runs, 1);
    });

    test('a task whose id needs escaping in the path (#2)', () async {
      var runs = 0;
      final target = endpoint(scheduler(() => runs++, id: 'jobs.report#2'));
      expect((await call(target, task: 'jobs.report#2')).statusCode, 202);
      await kept.settle();
      expect(runs, 1);
    });
  });

  group('answered as if there were no endpoint (404)', () {
    late PgCronScheduledTaskEndpoint target;
    var runs = 0;

    setUp(() {
      runs = 0;
      target = endpoint(scheduler(() => runs++));
    });

    tearDown(() async {
      await kept.settle();
      expect(runs, 0);
    });

    test('no signature', () async {
      expect((await call(target, signed: false)).statusCode, 404);
    });

    test('no slot', () async {
      expect(
        (await call(
          target,
          slot: null,
          signature: sign('jobs.report', ''),
        )).statusCode,
        404,
      );
    });

    test('a signature made with another secret', () async {
      final other = sign('jobs.report', _slot, 'f' * 32);
      expect((await call(target, signature: other)).statusCode, 404);
    });

    test('a signature of another slot or another task', () async {
      expect(
        (await call(
          target,
          signature: sign('jobs.report', '2026-12-16T10:00:00Z'),
        )).statusCode,
        404,
      );
      expect(
        (await call(
          target,
          signature: sign('jobs.other', _slot),
        )).statusCode,
        404,
      );
    });

    test('a signature that is no hex, or of another length', () async {
      expect((await call(target, signature: 'zz' * 32)).statusCode, 404);
      expect(
        (await call(
          target,
          signature: sign('jobs.report', _slot).substring(2),
        )).statusCode,
        404,
      );
    });

    test('an unknown task, even signed', () async {
      expect((await call(target, task: 'jobs.unknown')).statusCode, 404);
    });

    test('a slot older than the window (5 minutes)', () async {
      now = DateTime.utc(2026, 12, 16, 10, 10, 1);
      expect((await call(target)).statusCode, 404);
    });

    test('a slot further ahead than the clock skew (30 seconds)', () async {
      now = DateTime.utc(2026, 12, 16, 10, 4, 29);
      expect((await call(target)).statusCode, 404);
    });

    test('a slot that is no time in UTC', () async {
      for (final slot in ['yesterday', '2026-12-16T10:05:00', '']) {
        expect((await call(target, slot: slot)).statusCode, 404);
      }
    });

    test('another method, another path', () async {
      expect((await call(target, method: HttpMethod.get)).statusCode, 404);
      expect(
        (await call(
          target,
          path: '/_spring/scheduledx/jobs.report',
        )).statusCode,
        404,
      );
      expect((await call(target, path: '/_spring/scheduled/')).statusCode, 404);
      expect(
        (await call(
          target,
          path: '/_spring/scheduled/jobs.report/x',
        )).statusCode,
        404,
      );
    });

    test('a task cancelled when the context closed', () async {
      target.tasks.tasks.single.cancel();
      expect((await call(target)).statusCode, 404);
    });
  });

  group('one run per slot', () {
    test('the same call again (a replay of a valid call) does not run the '
        'task twice', () async {
      var runs = 0;
      final target = endpoint(scheduler(() => runs++));
      expect((await call(target)).statusCode, 202);
      await kept.settle();
      expect((await call(target)).statusCode, 202);
      await kept.settle();
      expect(runs, 1);
    });

    test('nor on another instance of the application on the same '
        'registry', () async {
      var first = 0;
      var second = 0;
      final one = endpoint(scheduler(() => first++));
      final other = endpoint(scheduler(() => second++));
      await call(one);
      await call(other);
      await kept.settle();
      expect(first + second, 1);
    });

    test('nor on an instance whose clock is behind that of the instance '
        'that ran it, within the clock skew', () async {
      var first = 0;
      var second = 0;
      final ahead = endpoint(
        scheduler(() => first++),
        ahead: const Duration(seconds: 20),
      );
      final behind = endpoint(scheduler(() => second++));
      now = DateTime.utc(2026, 12, 16, 10, 9, 35);
      expect((await call(ahead)).statusCode, 202);
      await kept.settle();
      now = DateTime.utc(2026, 12, 16, 10, 9, 50);
      expect((await call(behind)).statusCode, 202);
      await kept.settle();
      expect((first, second), (1, 0));
    });

    test('a slot whose lock key an earlier slot used is not skipped while '
        "that slot's lock lasts, with clocks the skew apart", () async {
      var runs = 0;
      CronTrigger everyMinute() =>
          CronTrigger(CronExpression.parse('0 * * * * *'), utc: true);
      const skew = Duration(seconds: 50);
      final behind = endpoint(
        scheduler(() => runs++, trigger: everyMinute()),
        ahead: -skew,
        clockSkew: skew,
      );
      final ahead = endpoint(
        scheduler(() => runs++, trigger: everyMinute()),
        ahead: skew,
        clockSkew: skew,
      );
      now = DateTime.utc(2026, 12, 16, 10, 5, 49);
      await call(behind, slot: '2026-12-16T10:00:00Z');
      await kept.settle();
      now = DateTime.utc(2026, 12, 16, 10, 6, 20);
      await call(ahead, slot: '2026-12-16T10:08:00Z');
      await kept.settle();
      expect(runs, 2);
    });

    test('the next slot runs', () async {
      var runs = 0;
      final target = endpoint(scheduler(() => runs++));
      await call(target);
      await kept.settle();
      now = DateTime.utc(2026, 12, 16, 10, 10, 2);
      await call(target, slot: '2026-12-16T10:10:00Z');
      await kept.settle();
      expect(runs, 2);
    });

    test('the slots of a task take a few lock keys again and again, not one '
        'per slot', () async {
      final keys = KeysRegistry(registry);
      var runs = 0;
      final target = endpoint(scheduler(() => runs++), locks: keys);
      for (var minute = 0; minute < 120; minute += 5) {
        final slot = DateTime.utc(2026, 12, 16, 10).add(
          Duration(minutes: minute),
        );
        now = slot.add(const Duration(seconds: 1));
        await call(target, slot: ScheduledTaskSignature.slotText(slot));
        await kept.settle();
      }
      expect(runs, 24);
      final slotKeys = keys.keys.where((k) => k != 'jobs.report').toSet();
      expect(slotKeys.length, lessThanOrEqualTo(8));
      expect(slotKeys, everyElement(startsWith('jobs.report@')));
    });
  });

  group('no overlap', () {
    final logs = captureLogs(level: SpringLogLevel.debug);

    test('a run still going: the next slot is skipped, logged', () async {
      final running = Completer<void>();
      var runs = 0;
      final target = endpoint(
        scheduler(() {
          runs++;
          return running.future;
        }),
      );
      await call(target);
      await Future<void>.delayed(Duration.zero);
      now = DateTime.utc(2026, 12, 16, 10, 10, 2);
      expect(
        (await call(target, slot: '2026-12-16T10:10:00Z')).statusCode,
        202,
      );
      running.complete();
      await kept.settle();
      expect(runs, 1);
      expect(
        logs.records.map((r) => r.message),
        contains(
          allOf(
            contains('Jobs.report'),
            contains('2026-12-16T10:10:00Z'),
            contains('still runs'),
          ),
        ),
      );
    });

    test('the lock of the task is given up when the run ends', () async {
      var runs = 0;
      final target = endpoint(scheduler(() => runs++));
      await call(target);
      await kept.settle();
      expect(
        await registry
            .obtain('jobs.report')
            .tryLock(lease: const Duration(seconds: 1)),
        isTrue,
      );
    });
  });

  group('a run that fails', () {
    final logs = captureLogs();

    test('is logged as a @Scheduled failure; the next slot runs', () async {
      var runs = 0;
      final target = endpoint(
        scheduler(() {
          runs++;
          throw StateError('the report broke');
        }),
      );
      expect((await call(target)).statusCode, 202);
      await kept.settle();
      expect(
        logs.atLevel(SpringLogLevel.error).single.message,
        contains('Scheduled task Jobs.report failed'),
      );
      now = DateTime.utc(2026, 12, 16, 10, 10, 2);
      await call(target, slot: '2026-12-16T10:10:00Z');
      await kept.settle();
      expect(runs, 2);
    });

    test("goes to the application's ErrorHandler when it has one", () async {
      final errors = _Errors();
      final target = endpoint(
        scheduler(
          () => Future<void>.error(StateError('broke')),
          errorHandler: errors,
        ),
      );
      await call(target);
      await kept.settle();
      expect(errors.errors.single, isA<StateError>());
    });
  });

  group('the signature', () {
    test('HMAC-SHA256 of the task, a line feed and the slot, in hex', () {
      expect(
        ScheduledTaskSignature(_secret).sign('jobs.report', _slot),
        '29a91ddfb1ee66e6130b533768a0f20d4cb1e7fb4568a7854ac7f50abce017f0',
      );
    });

    test('a slot is written in UTC to the second', () {
      expect(
        ScheduledTaskSignature.slotText(DateTime.utc(2026, 12, 16, 10, 5)),
        _slot,
      );
    });
  });

  group('the scheduler without timers', () {
    test('a schedule made in code fails: timers do not live there', () {
      final tasks = PgCronTaskScheduler();
      final failures = <void Function()>[
        () =>
            tasks.schedule(() {}, PeriodicTrigger(const Duration(minutes: 1))),
        () => tasks.scheduleAt(() {}, DateTime.utc(2027)),
        () => tasks.scheduleAtFixedRate(() {}, const Duration(minutes: 1)),
        () => tasks.scheduleWithFixedDelay(() {}, const Duration(minutes: 1)),
      ];
      for (final failure in failures) {
        expect(
          failure,
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('spring.supabase.scheduling.mode is pg-cron'),
                contains('@Scheduled'),
              ),
            ),
          ),
        );
      }
    });

    test('a @Scheduled pg_cron cannot run fails when it is registered', () {
      final tasks = PgCronTaskScheduler();
      expect(
        () => tasks.register(
          () {},
          ScheduledTaskDefinition(
            id: 'jobs.report',
            name: 'Jobs.report',
            beanName: 'jobs',
            methodName: 'report',
            trigger: PeriodicTrigger(const Duration(minutes: 1)),
            scheduler: tasks,
          ),
        ),
        throwsA(isA<PgCronScheduleException>()),
      );
    });

    test('a task knows its pg_cron schedule and next slot', () {
      final tasks = scheduler(() {});
      final task = tasks.tasks.single;
      expect(task.schedule.expression, '*/5 * * * *');
      expect(task.nextExecution, DateTime.utc(2026, 12, 16, 10, 10));
      expect(tasks.task('jobs.report'), same(task));
    });
  });
}
