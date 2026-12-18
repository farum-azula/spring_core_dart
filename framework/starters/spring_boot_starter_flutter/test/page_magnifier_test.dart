// spring.flutter.magnifier: a pinch (PointerScaleEvent) magnifies the app
// about the pointer, a scroll pans the magnified page before a scrollable
// takes it, taps land where they show, at its own size the magnifier
// paints nothing of its own, and another page starts at its own size.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

Future<void> _pinch(WidgetTester tester, Offset at, double scale) =>
    tester.sendEventToBinding(
      PointerScaleEvent(
        position: at,
        scale: scale,
        kind: PointerDeviceKind.trackpad,
      ),
    );

Future<void> _scroll(WidgetTester tester, Offset at, Offset delta) =>
    tester.sendEventToBinding(
      PointerScrollEvent(
        position: at,
        scrollDelta: delta,
        kind: PointerDeviceKind.trackpad,
      ),
    );

RenderPageMagnifier _magnifier(WidgetTester tester) =>
    tester.renderObject<RenderPageMagnifier>(find.byType(PageMagnifier));

final _home = GlobalKey();

Future<ApplicationContext> _start(
  WidgetTester tester,
  String properties,
) async {
  late ApplicationContext context;
  await tester.pumpWidget(
    SpringApplicationWidget(
      application: () => SpringApplication(
        [
          BeanModule(
            'test',
            const [],
            resources: {
              'application.properties': EmbeddedResource.text(properties),
            },
          ),
        ],
        autoConfigurations: [
          springBootStarterFlutterAutoConfiguration,
          springBootStarterFlutterMagnifierAutoConfiguration,
        ],
        bannerMode: BannerMode.off,
      ),
      home: Builder(
        builder: (inner) {
          context = SpringScope.of(inner);
          return SizedBox.expand(key: _home);
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return context;
}

NavigatorState _navigator() => Navigator.of(_home.currentContext!);

Route<void> _page() => PageRouteBuilder<void>(
  pageBuilder: (context, animation, secondary) => const SizedBox.expand(),
);

Route<void> _dialog() => RawDialogRoute<void>(
  pageBuilder: (context, animation, secondary) => const SizedBox(),
);

final class _Delegate extends RouterDelegate<Uri> with ChangeNotifier {
  Uri? location;

  bool get watched => hasListeners;

  void go(String to) {
    location = Uri.parse(to);
    notifyListeners();
  }

  @override
  Uri? get currentConfiguration => location;

  @override
  Widget build(BuildContext context) => const SizedBox();

  @override
  Future<bool> popRoute() => SynchronousFuture(false);

  @override
  Future<void> setNewRoutePath(Uri configuration) => SynchronousFuture(null);
}

final class _Parser extends RouteInformationParser<Uri> {
  @override
  RouteInformation restoreRouteInformation(Uri configuration) =>
      RouteInformation(uri: configuration);
}

void main() {
  testWidgets('a pinch magnifies about the pointer, the point under it stays', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      PageMagnifier(child: SizedBox.expand(key: key)),
    );
    const at = Offset(200, 150);
    await _pinch(tester, at, 2);
    await tester.pump();

    final magnifier = _magnifier(tester);
    expect(magnifier.scale, 2);
    expect(magnifier.origin, const Offset(100, 75));
    final box = key.currentContext!.findRenderObject()! as RenderBox;
    expect(box.localToGlobal(at), at);
    expect(box.localToGlobal(const Offset(300, 150)), const Offset(400, 150));

    await _pinch(tester, at, 0.25);
    await tester.pump();
    expect(magnifier.scale, 1);
    expect(magnifier.origin, Offset.zero);
  });

  testWidgets('never past max-scale, never below the app\'s own size', (
    tester,
  ) async {
    await tester.pumpWidget(
      const PageMagnifier(maxScale: 3, child: SizedBox.expand()),
    );
    await _pinch(tester, const Offset(400, 300), 10);
    await tester.pump();
    expect(_magnifier(tester).scale, 3);
    await _pinch(tester, const Offset(400, 300), 0.01);
    await tester.pump();
    expect(_magnifier(tester).scale, 1);
  });

  testWidgets('while magnified a scroll pans first, then the list scrolls', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageMagnifier(
          child: ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 50; i++)
                SizedBox(height: 100, child: Text('$i')),
            ],
          ),
        ),
      ),
    );
    await _pinch(tester, Offset.zero, 2);
    await tester.pump();
    final magnifier = _magnifier(tester);

    await _scroll(tester, const Offset(100, 100), const Offset(0, 200));
    await tester.pump();
    expect(magnifier.origin, const Offset(0, 100));
    expect(controller.offset, 0);

    await _scroll(tester, const Offset(100, 100), const Offset(0, 400));
    await tester.pump();
    expect(magnifier.origin, const Offset(0, 300));
    expect(controller.offset, 0);

    await _scroll(tester, const Offset(100, 100), const Offset(0, 120));
    await tester.pump();
    expect(magnifier.origin, const Offset(0, 300));
    expect(controller.offset, 120);

    await _scroll(tester, const Offset(100, 100), const Offset(-50, 0));
    await tester.pump();
    expect(magnifier.origin, const Offset(0, 300));
  });

  testWidgets('a tap lands on what shows under it', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageMagnifier(
          child: Row(
            children: [
              for (final name in ['left', 'right'])
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps.add(name),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await _pinch(tester, const Offset(400, 300), 4);
    await tester.pump();
    await tester.tapAt(const Offset(10, 300));
    await tester.tapAt(const Offset(790, 300));
    expect(taps, ['left', 'right']);

    await _scroll(tester, const Offset(400, 300), const Offset(-2000, 0));
    await tester.pump();
    expect(_magnifier(tester).origin.dx, 0);
    await tester.tapAt(const Offset(790, 300));
    expect(taps, ['left', 'right', 'left']);
  });

  testWidgets('a widget that registers the pinch keeps it', (tester) async {
    final pinches = <double>[];
    await tester.pumpWidget(
      PageMagnifier(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerSignal: (event) =>
              GestureBinding.instance.pointerSignalResolver.register(
                event,
                (event) => pinches.add((event as PointerScaleEvent).scale),
              ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _pinch(tester, const Offset(400, 300), 2);
    await tester.pump();
    expect(_magnifier(tester).scale, 1);
    expect(pinches, [2]);
  });

  testWidgets('over an ExcludePageMagnifier it neither magnifies nor pans', (
    tester,
  ) async {
    final transform = TransformationController();
    addTearDown(transform.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageMagnifier(
          child: Row(
            children: [
              const Expanded(child: SizedBox.expand()),
              Expanded(
                child: ExcludePageMagnifier(
                  child: InteractiveViewer(
                    transformationController: transform,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await _pinch(tester, const Offset(600, 300), 2);
    await tester.pump();
    expect(_magnifier(tester).scale, 1);
    expect(transform.value.getMaxScaleOnAxis(), 2);

    await _pinch(tester, const Offset(100, 300), 2);
    await tester.pump();
    expect(_magnifier(tester).scale, 2);
    final origin = _magnifier(tester).origin;
    await _scroll(tester, const Offset(790, 300), const Offset(0, 40));
    await tester.pump();
    expect(_magnifier(tester).origin, origin);
    await _scroll(tester, const Offset(10, 300), const Offset(0, 40));
    await tester.pump();
    expect(_magnifier(tester).origin, origin + const Offset(0, 20));
  });

  testWidgets('at its own size it paints no layer of its own', (tester) async {
    await tester.pumpWidget(
      const PageMagnifier(child: RepaintBoundary(child: SizedBox.expand())),
    );
    expect(tester.layers.whereType<ClipRectLayer>(), isEmpty);

    await _pinch(tester, const Offset(400, 300), 2);
    await tester.pump();
    expect(tester.layers.whereType<ClipRectLayer>(), hasLength(1));
    expect(
      tester.layers.whereType<TransformLayer>().where(
        (layer) => layer.transform!.getMaxScaleOnAxis() == 2,
      ),
      hasLength(1),
    );

    await _pinch(tester, const Offset(400, 300), 0.5);
    await tester.pump();
    expect(tester.layers.whereType<ClipRectLayer>(), isEmpty);
    expect(
      tester.layers.whereType<TransformLayer>().where(
        (layer) => layer.transform!.getMaxScaleOnAxis() == 2,
      ),
      isEmpty,
    );
  });

  test('the customizer puts the magnifier inside every other customizer', () {
    const customizer = PageMagnifierCustomizer(
      FlutterMagnifierProperties(enabled: true, maxScale: 2.5),
    );
    expect(customizer.order, Ordered.highestPrecedence);
    final app = FlutterAppSettings();
    customizer.customize(app);
    final built = app.builder!(_FakeContext(), const SizedBox());
    expect(built, isA<PageMagnifier>());
    expect((built as PageMagnifier).maxScale, 2.5);
    expect(built.child, isA<SizedBox>());
  });

  testWidgets('another page starts at its own size, a dialog keeps it', (
    tester,
  ) async {
    final context = await _start(
      tester,
      'spring.flutter.magnifier.enabled=true',
    );
    expect(context.getBeansOfType<PageChanges>(), hasLength(1));
    const at = Offset(200, 150);
    await _pinch(tester, at, 2);
    await tester.pump();
    final magnifier = _magnifier(tester);
    expect(magnifier.scale, 2);

    unawaited(_navigator().push(_dialog()));
    await tester.pumpAndSettle();
    expect(magnifier.scale, 2);
    _navigator().pop();
    await tester.pumpAndSettle();
    expect(magnifier.scale, 2);

    unawaited(_navigator().push(_page()));
    await tester.pump();
    expect(magnifier.scale, 1);
    await tester.pumpAndSettle();

    await _pinch(tester, at, 3);
    await tester.pump();
    expect(magnifier.scale, 3);
    _navigator().pop();
    await tester.pump();
    expect(magnifier.scale, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('reset-on-page-change false keeps the enlargement', (
    tester,
  ) async {
    final context = await _start(
      tester,
      'spring.flutter.magnifier.enabled=true\n'
      'spring.flutter.magnifier.reset-on-page-change=false',
    );
    expect(context.getBeansOfType<PageChanges>(), isEmpty);
    await _pinch(tester, const Offset(200, 150), 2);
    await tester.pump();
    unawaited(_navigator().push(_page()));
    await tester.pumpAndSettle();
    expect(_magnifier(tester).scale, 2);
  });

  test('a router address with another path is another page', () {
    final delegate = _Delegate()..go('/guide');
    final router = RouterConfig<Object>(
      routerDelegate: delegate,
      routeInformationParser: _Parser(),
      routeInformationProvider: PlatformRouteInformationProvider(
        initialRouteInformation: RouteInformation(uri: Uri.parse('/guide')),
      ),
    );
    var read = 0;
    final changes = PageChanges(
      router: () {
        read++;
        return router;
      },
    );
    expect(read, 0);
    expect(delegate.watched, isFalse);

    var told = 0;
    void listener() => told++;
    changes.addListener(listener);
    expect(read, 1);
    expect(delegate.watched, isTrue);

    delegate
      ..go('/guide#install')
      ..go('/guide?tab=yaml');
    expect(told, 0);
    delegate.go('/reference');
    expect(told, 1);
    delegate.go('/reference');
    expect(told, 1);

    changes.removeListener(listener);
    expect(delegate.watched, isFalse);
    delegate.go('/guide');
    expect(told, 1);
  });
}

final class _FakeContext extends Fake implements BuildContext {}
