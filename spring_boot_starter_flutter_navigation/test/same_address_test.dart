// The address shown already, handed again by the Router (it does so
// whenever what it inherits changes: a MediaQuery, a theme, a locale), is
// no link: the stack and the top screen's state stay. A screen pushed over
// another that is not its parent kept no screen under it and got a new one
// on top. Another address still opens as before.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';

import 'support/design_starters.dart';

/// A screen with state: how many times it was made.
class _Note extends StatefulWidget {
  const _Note();

  static var made = 0;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  late final int number = ++_Note.made;

  @override
  Widget build(BuildContext context) => Text('note $number');
}

SpringApplication _application() => SpringApplication(
  [
    BeanModule(
      'test',
      [
        BeanDefinition<ScreenRoutes>(
          name: 'routes',
          create: (_) => ScreenRoutes.route()
              .screen('/', (r) => const Text('home'))
              .screen('/note', (r) => const _Note())
              .screen('/about', (r) => const Text('about'))
              .build(),
        ),
      ],
      resources: {
        'application.properties': const EmbeddedResource.text(
          'spring.flutter.app.type=material\n',
        ),
      },
    ),
  ],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterFlutterAutoConfiguration,
    springBootStarterFlutterNavigationAutoConfiguration,
    ...DesignStarters.onlyMaterial.autoConfigurations,
  ],
  autoConfigurationMetadata: DesignStarters.onlyMaterial.metadata,
  bannerMode: BannerMode.off,
);

void main() {
  setUp(() => _Note.made = 0);

  testWidgets('the address shown, handed again, keeps the stack and the top '
      "screen's state; another address is still a link", (tester) async {
    await tester.pumpWidget(SpringApplicationWidget(application: _application));
    await tester.pumpAndSettle();
    final context = SpringScope.of(tester.element(find.text('home')));
    final route = context.getBean<RouteTemplate>();
    final router = context.getBean<SpringRouterConfig>();

    unawaited(route.push('/note?id=1'));
    await tester.pumpAndSettle();
    expect(find.text('note 1'), findsOneWidget);
    final shown = router.routerDelegate.currentConfiguration!;
    expect(shown.uri.toString(), '/note?id=1');

    // A MediaQuery above the Router changes: the Router hands the address
    // shown again.
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    await router.routerDelegate.setNewRoutePath(shown);
    await tester.pumpAndSettle();

    expect(find.text('note 1'), findsOneWidget);
    expect(_Note.made, 1, reason: 'no new screen');
    expect(router.navigation.root, hasLength(2), reason: 'home stays under');

    await router.routerDelegate.setNewRoutePath(RouteLocation('/about'));
    await tester.pumpAndSettle();
    expect(find.text('about'), findsOneWidget);
  });
}
