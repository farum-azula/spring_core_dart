// motion.wheel-scroll: none by default; a step of the wheel arrives in
// a step in each frame over the duration, scaled by the speed; other
// pointer data and a trackpad's scroll pass as they came.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

WheelScrollSpec _spec(Map<String, String> values) =>
    SpringThemes(values).data('light').wheelScroll;

void main() {
  test('none by default; a map of duration and speed; wrong values named', () {
    expect(_spec(const {}), WheelScrollSpec.none);
    expect(_spec(const {'motion.wheel-scroll': 'none'}).isNone, isTrue);
    expect(
      _spec(const {
        'motion.wheel-scroll.duration': '300ms',
        'motion.wheel-scroll.speed': '0.5',
      }),
      const WheelScrollSpec(duration: Duration(milliseconds: 300), speed: 0.5),
    );
    for (final values in [
      const {'motion.wheel-scroll': 'smooth'},
      const {'motion.wheel-scroll.speed': '0'},
      const {'motion.wheel-scroll.pace': '1'},
    ]) {
      expect(
        () => _spec(values),
        throwsA(isA<ThemePropertyException>()),
        reason: '$values',
      );
    }
  });

  testWidgets('a wheel step arrives eased and scaled; the rest passes', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    final original = dispatcher.onPointerDataPacket;
    addTearDown(() => dispatcher.onPointerDataPacket = original);
    final received = <PointerData>[];
    dispatcher.onPointerDataPacket = (packet) => received.addAll(packet.data);

    final smoother = WheelScrollSmoother.of(dispatcher)
      ..spec = const WheelScrollSpec(
        duration: Duration(milliseconds: 240),
        speed: 0.5,
      );
    dispatcher.onPointerDataPacket!(
      const PointerDataPacket(
        data: [
          PointerData(
            kind: PointerDeviceKind.mouse,
            signalKind: PointerSignalKind.scroll,
            physicalX: 10,
            physicalY: 20,
            scrollDeltaY: 200,
          ),
          PointerData(
            change: PointerChange.hover,
            kind: PointerDeviceKind.mouse,
          ),
        ],
      ),
    );
    // The hover passes at once; the scroll is not one jump.
    expect(received.single.change, PointerChange.hover);
    // A step in each frame.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final scrolls = [
      for (final data in received)
        if (data.signalKind == PointerSignalKind.scroll) data,
    ];
    expect(scrolls.length, greaterThan(4));
    expect(
      scrolls.fold<double>(0, (sum, d) => sum + d.scrollDeltaY),
      closeTo(100, 0.001),
    );
    expect(scrolls.first.scrollDeltaY, lessThan(scrolls[1].scrollDeltaY + 50));
    expect(
      scrolls.every((d) => d.physicalX == 10 && d.physicalY == 20),
      isTrue,
    );
    expect(smoother.spec.speed, 0.5);

    // A trackpad's step is not eased: the next frame moves it.
    received.clear();
    dispatcher.onPointerDataPacket!(
      const PointerDataPacket(
        data: [
          PointerData(
            kind: PointerDeviceKind.trackpad,
            signalKind: PointerSignalKind.scroll,
            scrollDeltaY: 30,
          ),
        ],
      ),
    );
    expect(received, isEmpty);
    await tester.pump(const Duration(milliseconds: 16));
    expect(received.single.scrollDeltaY, greaterThan(25));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      received.fold<double>(0, (sum, d) => sum + d.scrollDeltaY),
      closeTo(30, 0.001),
    );
  });

  testWidgets('bunched trackpad steps move the page evenly, frame by frame', (
    tester,
  ) async {
    final pad = _Trackpad(tester, WheelScrollSpec.none);
    // Ninety steps a second of 6 points on a screen of sixty frames: the
    // frames get 12 points, 6, 12, 6 as they come.
    var at = 0;
    var sent = 0.0;
    final raw = <double>[];
    for (var frame = 1; frame <= 60; frame++) {
      var bunch = 0.0;
      while (at <= frame * 16667) {
        pad.send(6, at);
        at += 11111;
        sent += 6;
        bunch += 6;
      }
      raw.add(bunch);
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(raw.toSet(), {6, 12});
    final steady = pad.steps.sublist(15);
    for (final step in steady) {
      expect(step, closeTo(9, 0.9));
    }
    // The fingers stop: the rest arrives, nothing more, the frames end.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(pad.moved, closeTo(sent, 0.001));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a frame whose trackpad step comes late still moves', (
    tester,
  ) async {
    for (final merged in [false, true]) {
      final pad = _Trackpad(tester, WheelScrollSpec.none);
      final start = merged ? 10000000 : 0;
      for (var frame = 0; frame < 40; frame++) {
        // Frame 30's step comes in frame 31: on its own, or one step of
        // both, as a browser may hand them on.
        if (frame == 31 && !merged) {
          pad.send(10, start + 30 * 16667);
        }
        if (frame != 30) {
          pad.send(frame == 31 && merged ? 20 : 10, start + frame * 16667);
        }
        await tester.pump(const Duration(microseconds: 16667));
      }
      for (final step in pad.steps.sublist(20)) {
        expect(step, closeTo(10, 1), reason: 'merged: $merged');
      }
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      expect(pad.moved, closeTo(400, 0.001));
    }
  });

  testWidgets('the system\'s glide after the fingers slows down evenly', (
    tester,
  ) async {
    final pad = _Trackpad(tester, WheelScrollSpec.none);
    var step = 20.0;
    var at = 0;
    for (var frame = 1; frame <= 60; frame++) {
      while (at <= frame * 16667) {
        pad.send(step, at);
        at += 8333;
        step *= 0.96;
      }
      await tester.pump(const Duration(microseconds: 16667));
    }
    final steps = pad.steps.where((s) => s > 0.5).toList();
    for (var i = 8; i < steps.length - 1; i++) {
      expect(steps[i + 1], lessThan(steps[i] * 1.06), reason: 'frame $i');
    }
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('with inertia.trackpad the page glides on from the last step', (
    tester,
  ) async {
    final pad = _Trackpad(
      tester,
      const WheelScrollSpec(inertia: ScrollInertia(trackpad: 0.8)),
    );
    for (var frame = 0; frame < 10; frame++) {
      pad.send(10, frame * 16667);
      await tester.pump(const Duration(microseconds: 16667));
    }
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(pad.moved, greaterThan(100 + 20));
    final tail = pad.steps.sublist(pad.steps.length - 4);
    expect(tail[1], closeTo(tail[0] * 0.8, 0.01));
    expect(tester.binding.transientCallbackCount, 0);

    // A new scroll after a pause starts afresh: its first frame moves
    // nearly all of its step.
    pad.steps.clear();
    pad.send(10, 5000000);
    await tester.pump(const Duration(microseconds: 16667));
    expect(pad.steps.single, greaterThan(8));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
  });
}

// A trackpad on the smoother of the test's dispatcher: [send] a step at
// a time of the trackpad's own clock, [steps] what reached the app.
final class _Trackpad {
  _Trackpad(WidgetTester tester, WheelScrollSpec spec)
    : _dispatcher = tester.binding.platformDispatcher {
    final original = _dispatcher.onPointerDataPacket;
    addTearDown(() => _dispatcher.onPointerDataPacket = original);
    _dispatcher.onPointerDataPacket = (packet) => steps.addAll([
      for (final data in packet.data) data.scrollDeltaY,
    ]);
    WheelScrollSmoother.of(_dispatcher).spec = spec;
  }

  final PlatformDispatcher _dispatcher;
  final steps = <double>[];

  double get moved => steps.fold(0, (sum, step) => sum + step);

  void send(double dy, int microseconds) => _dispatcher.onPointerDataPacket!(
    PointerDataPacket(
      data: [
        PointerData(
          kind: PointerDeviceKind.trackpad,
          signalKind: PointerSignalKind.scroll,
          timeStamp: Duration(microseconds: microseconds),
          scrollDeltaY: dy,
        ),
      ],
    ),
  );
}
