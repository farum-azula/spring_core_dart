// A listener's work after its first await, published while a request is
// handled, is handed to the platform's waitUntil: on a function the
// instance may stop once the response is out.
import 'dart:async';

import 'package:spring_boot_starter_edge/spring_auto_configuration.dart';
import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';
import 'package:spring_boot_starter_scheduling/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final class SomethingIssued {
  const SomethingIssued(this.fail);
  final bool fail;
}

final class Janitor {
  final done = <String>[];
  final gate = Completer<void>();

  Future<void> cleanup(SomethingIssued event) async {
    await gate.future;
    if (event.fail) {
      throw StateError('cleanup failed');
    }
    done.add('cleanup');
  }
}

BeanDefinition<Janitor> janitor({required bool async}) =>
    BeanDefinition<Janitor>(
      name: 'janitor',
      create: (_) => Janitor(),
      eventListeners: [
        EventListenerMethod.of<Janitor, SomethingIssued>(
          'Janitor.cleanup',
          (bean, event) => bean.cleanup(event),
          async: async ? const Async() : null,
        ),
      ],
    );

final class OwnExecutor implements TaskExecutor {
  @override
  void execute(FutureOr<void> Function() task) => task();
}

AnnotationConfigApplicationContext application({
  String? runtime,
  bool async = false,
  List<BeanDefinition<Object>> extra = const [],
}) => AnnotationConfigApplicationContext(
  [
    BeanModule('app', [janitor(async: async), ...extra]),
    springBootAutoConfiguration,
    springBootStarterEdgeAutoConfiguration,
    springBootStarterSchedulingAutoConfiguration,
    springBootStarterWebAutoConfiguration,
  ],
  environment: StandardEnvironment(
    systemEnvironment: {'SPRING_EDGE_RUNTIME': ?runtime},
  ),
)..refresh();

R inRequest<R>(List<Future<void>> platform, String name, R Function() body) {
  final request = MockServerHttpRequest(HttpMethod.get, '/issue');
  request.attributes[fetchContextAttribute] = FetchContext(
    platform: name,
    waitUntil: platform.add,
  );
  return RequestContextHolder.runWith(request, body);
}

void main() {
  final logged = <SpringLogRecord>[];
  late SpringLogHandler saved;

  setUp(() {
    logged.clear();
    saved = SpringLog.handler;
    SpringLog.handler = logged.add;
  });
  tearDown(() => SpringLog.handler = saved);

  for (final runtime in ['supabase', 'cloudflare']) {
    for (final async in [false, true]) {
      group('on $runtime, ${async ? '@Async ' : ''}@EventListener', () {
        test('the listener ends through waitUntil', () async {
          final context = application(runtime: runtime, async: async);
          addTearDown(context.close);
          final janitor = context.getBean<Janitor>();
          final platform = <Future<void>>[];
          inRequest(platform, runtime, () {
            context.publishEvent(const SomethingIssued(false));
          });
          // The handler returned; the work is still going.
          expect(janitor.done, isEmpty);
          await Future<void>.delayed(Duration.zero);
          expect(platform, hasLength(1));
          janitor.gate.complete();
          await Future.wait(platform);
          expect(janitor.done, ['cleanup']);
          expect(logged.where((r) => r.error != null), isEmpty);
        });

        test('a failing listener is logged, not lost', () async {
          final context = application(runtime: runtime, async: async);
          addTearDown(context.close);
          final janitor = context.getBean<Janitor>();
          final platform = <Future<void>>[];
          await runZonedGuarded(() async {
            inRequest(platform, runtime, () {
              context.publishEvent(const SomethingIssued(true));
            });
            await Future<void>.delayed(Duration.zero);
            expect(platform, hasLength(1));
            janitor.gate.complete();
            await Future.wait(platform);
            // The platform's future does not fail; the error is logged.
            expect(logged.map((r) => r.error), contains(isA<StateError>()));
          }, (error, stack) => fail('uncaught: $error'));
        });

        test('outside a request the work just runs', () async {
          final context = application(runtime: runtime, async: async);
          addTearDown(context.close);
          final janitor = context.getBean<Janitor>();
          context.publishEvent(const SomethingIssued(false));
          janitor.gate.complete();
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(janitor.done, ['cleanup']);
        });
      });
    }
  }

  group('without spring.edge.runtime nothing is handed to waitUntil', () {
    for (final async in [false, true]) {
      test('${async ? '@Async ' : ''}@EventListener', () async {
        final context = application(async: async);
        addTearDown(context.close);
        expect(context.containsBean('edgeBackgroundWorkTracker'), isFalse);
        final janitor = context.getBean<Janitor>();
        final platform = <Future<void>>[];
        inRequest(platform, 'test', () {
          context.publishEvent(const SomethingIssued(false));
        });
        janitor.gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(platform, isEmpty);
        expect(janitor.done, ['cleanup']);
      });
    }

    test("the executor is the scheduling starter's", () {
      final context = application();
      addTearDown(context.close);
      expect(context.getBean<TaskExecutor>(), isA<SimpleAsyncTaskExecutor>());
    });
  });

  group('the executor', () {
    test('in a function it is the edge one', () {
      final context = application(runtime: 'supabase');
      addTearDown(context.close);
      expect(context.getBean<TaskExecutor>(), isA<EdgeTaskExecutor>());
      expect(
        context.getBean<TaskExecutor>(),
        same(context.getBeanByName('taskExecutor')),
      );
    });

    test("an application's own TaskExecutor is not replaced", () {
      final own = OwnExecutor();
      final context = application(
        runtime: 'supabase',
        extra: [
          BeanDefinition<OwnExecutor>(
            name: 'ownExecutor',
            types: const [OwnExecutor, TaskExecutor],
            create: (_) => own,
          ),
        ],
      );
      addTearDown(context.close);
      expect(context.getBean<TaskExecutor>(), same(own));
    });

    test("an application's own BackgroundWorkTracker is not replaced", () {
      final context = application(
        runtime: 'supabase',
        extra: [
          BeanDefinition<UnawaitedWorkTracker>(
            name: 'ownTracker',
            types: const [UnawaitedWorkTracker, BackgroundWorkTracker],
            create: (_) => const UnawaitedWorkTracker(),
          ),
        ],
      );
      addTearDown(context.close);
      expect(
        context.getBean<BackgroundWorkTracker>(),
        isA<UnawaitedWorkTracker>(),
      );
    });

    test('a task is handed to waitUntil of its request, and ends', () async {
      final executor = EdgeTaskExecutor();
      final platform = <Future<void>>[];
      final ran = <String>[];
      inRequest(platform, 'supabase', () {
        executor.execute(() async {
          await Future<void>.delayed(Duration.zero);
          ran.add('task');
        });
      });
      expect(ran, isEmpty);
      expect(platform, hasLength(1));
      expect(executor.activeCount, 1);
      await Future.wait(platform);
      expect(ran, ['task']);
      await executor.whenIdle;
      expect(executor.activeCount, 0);
    });

    test('a failing task is logged and its platform future ends', () async {
      final executor = EdgeTaskExecutor();
      final platform = <Future<void>>[];
      inRequest(platform, 'cloudflare', () {
        executor.execute(() => throw StateError('boom'));
      });
      await Future.wait(platform);
      await executor.whenIdle;
      expect(logged.map((r) => r.error), contains(isA<StateError>()));
    });
  });
}
