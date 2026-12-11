import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

final class Tracker implements BackgroundWorkTracker {
  final tracked = <Future<void>>[];

  @override
  void track(Future<void> work) => tracked.add(work);
}

final class Handler {
  final gate = Completer<void>();
  final done = <String>[];

  Future<void> handle(String event) async {
    await gate.future;
    done.add(event);
  }
}

final class AsyncListener implements ApplicationListener<String> {
  final gate = Completer<void>();
  final done = <String>[];

  @override
  Future<void> onApplicationEvent(String event) async {
    await gate.future;
    done.add(event);
  }
}

AnnotationConfigApplicationContext context(
  List<BeanDefinition<Object>> beans,
) => AnnotationConfigApplicationContext([
  BeanModule('m', beans),
], environment: StandardEnvironment(systemEnvironment: {}))..refresh();

BeanDefinition<Tracker> trackerBean(Tracker tracker) => BeanDefinition<Tracker>(
  name: 'tracker',
  types: const [Tracker, BackgroundWorkTracker],
  create: (_) => tracker,
);

BeanDefinition<Handler> handlerBean() => BeanDefinition<Handler>(
  name: 'handler',
  create: (_) => Handler(),
  eventListeners: [
    EventListenerMethod.of<Handler, String>(
      'Handler.handle',
      (bean, event) => bean.handle(event),
    ),
  ],
);

void main() {
  group('SimpleApplicationEventMulticaster', () {
    test('passes the Future a listener returns to the tracker', () async {
      final tracker = Tracker();
      final listener = AsyncListener();
      SimpleApplicationEventMulticaster()
        ..workTracker = tracker
        ..addApplicationListener(
          ApplicationListenerAdapter.forListener<String>(listener),
        )
        ..multicastEvent('a');
      expect(tracker.tracked, hasLength(1));
      expect(listener.done, isEmpty);
      listener.gate.complete();
      await Future.wait(tracker.tracked);
      expect(listener.done, ['a']);
    });

    test('a synchronous listener tracks nothing', () {
      final tracker = Tracker();
      final seen = <String>[];
      SimpleApplicationEventMulticaster()
        ..workTracker = tracker
        ..addApplicationListener(
          ApplicationListenerAdapter.of<String>(seen.add),
        )
        ..multicastEvent('a');
      expect(seen, ['a']);
      expect(tracker.tracked, isEmpty);
    });

    test('without a tracker the Future is left alone, as before', () async {
      final listener = AsyncListener();
      SimpleApplicationEventMulticaster()
        ..addApplicationListener(
          ApplicationListenerAdapter.forListener<String>(listener),
        )
        ..multicastEvent('a');
      listener.gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(listener.done, ['a']);
    });

    test('a synchronous error still reaches the error handler, or the '
        'publisher', () {
      final errors = <Object>[];
      final tracker = Tracker();
      void fail(String _) => throw StateError('x');
      SimpleApplicationEventMulticaster(
          errorHandler: (error, stack) => errors.add(error),
        )
        ..workTracker = tracker
        ..addApplicationListener(ApplicationListenerAdapter.of<String>(fail))
        ..multicastEvent('a');
      expect(errors.single, isA<StateError>());
      expect(
        () =>
            (SimpleApplicationEventMulticaster()
                  ..workTracker = tracker
                  ..addApplicationListener(
                    ApplicationListenerAdapter.of<String>(fail),
                  ))
                .multicastEvent('a'),
        throwsStateError,
      );
      expect(tracker.tracked, isEmpty);
    });
  });

  group('a context', () {
    test(
      'hands the Future of an @EventListener method to its tracker',
      () async {
        final tracker = Tracker();
        final ctx = context([trackerBean(tracker), handlerBean()]);
        addTearDown(ctx.close);
        ctx.publishEvent('a');
        expect(tracker.tracked, hasLength(1));
        final handler = ctx.getBean<Handler>();
        expect(handler.done, isEmpty);
        handler.gate.complete();
        await Future.wait(tracker.tracked);
        expect(handler.done, ['a']);
      },
    );

    test(
      'hands the Future of an ApplicationListener bean to its tracker',
      () async {
        final tracker = Tracker();
        final ctx = context([
          trackerBean(tracker),
          BeanDefinition<AsyncListener>(
            name: 'listener',
            types: const [AsyncListener, ApplicationListener<String>],
            create: (_) => AsyncListener(),
            eventListeners: [
              EventListenerMethod.of<AsyncListener, String>(
                'AsyncListener.onApplicationEvent',
                (bean, event) => bean.onApplicationEvent(event),
              ),
            ],
          ),
        ]);
        addTearDown(ctx.close);
        ctx.publishEvent('a');
        expect(tracker.tracked, hasLength(1));
        ctx.getBean<AsyncListener>().gate.complete();
        await Future.wait(tracker.tracked);
        expect(ctx.getBean<AsyncListener>().done, ['a']);
      },
    );

    test('without a tracker bean the work just runs', () async {
      final ctx = context([handlerBean()]);
      addTearDown(ctx.close);
      ctx.publishEvent('a');
      final handler = ctx.getBean<Handler>()..gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(handler.done, ['a']);
    });
  });
}
