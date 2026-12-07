// The Mini App's Flutter glue the Telegram part writes into a Flutter
// application's generated library (APP-9 to APP-12): the customizer bean
// and its classes, `MiniAppButtons` usable with the import of the generated
// library alone, the navigation's buttons only with the navigation starter,
// nothing for a server, a nested module or an app without the switch.
// Built next to stub `flutter`, `spring_boot_starter_flutter` and
// `spring_boot_starter_flutter_navigation` packages (only what the
// generator and the glue look at); the output is compiled against them and
// the real Telegram starter.
import 'dart:isolate';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';
import '../support/spring_builder.dart' show hasCode, normalize;

const _stubs = {
  'flutter|lib/widgets.dart': '''
typedef VoidCallback = void Function();
typedef TransitionBuilder = Widget Function(BuildContext context, Widget? child);
typedef FrameCallback = void Function(Duration timeStamp);

enum Brightness { light, dark }

class Color {
  const Color(this.value);
  final int value;
  int toARGB32() => value;
}

class Key {
  const Key();
}

abstract class BuildContext {
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>();
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>();
}

abstract class Widget {
  const Widget({this.key});
  final Key? key;
}

abstract class StatelessWidget extends Widget {
  const StatelessWidget({super.key});
  Widget build(BuildContext context);
}

abstract class StatefulWidget extends Widget {
  const StatefulWidget({super.key});
  State<StatefulWidget> createState();
}

abstract class State<T extends StatefulWidget> {
  T get widget => throw UnimplementedError();
  BuildContext get context => throw UnimplementedError();
  bool get mounted => true;
  void initState() {}
  void didChangeDependencies() {}
  void didUpdateWidget(covariant T oldWidget) {}
  void dispose() {}
  void setState(void Function() fn) {}
  Widget build(BuildContext context);
}

abstract class InheritedWidget extends Widget {
  const InheritedWidget({super.key, required this.child});
  final Widget child;
  bool updateShouldNotify(covariant InheritedWidget oldWidget);
}

class Text extends StatelessWidget {
  const Text(this.data, {super.key});
  final String data;
  @override
  Widget build(BuildContext context) => this;
}

class EdgeInsets {
  const EdgeInsets.only({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });
  final double left;
  final double top;
  final double right;
  final double bottom;
}

class Size {
  const Size(this.width, this.height);
  final double width;
  final double height;
}

class MediaQueryData {
  const MediaQueryData();
  Size get size => const Size(0, 0);
  EdgeInsets get padding => const EdgeInsets.only();
  MediaQueryData copyWith({
    Size? size,
    EdgeInsets? padding,
    EdgeInsets? viewPadding,
  }) => this;
}

class MediaQuery extends InheritedWidget {
  const MediaQuery({super.key, required this.data, required super.child});
  final MediaQueryData data;
  static MediaQueryData of(BuildContext context) => const MediaQueryData();
  @override
  bool updateShouldNotify(MediaQuery oldWidget) => true;
}

class Alignment {
  const Alignment(this.x, this.y);
  final double x;
  final double y;
  static const topCenter = Alignment(0, -1);
}

class Align extends StatelessWidget {
  const Align({super.key, required this.alignment, this.child});
  final Alignment alignment;
  final Widget? child;
  @override
  Widget build(BuildContext context) => this;
}

class SizedBox extends StatelessWidget {
  const SizedBox({super.key, this.height, this.child});
  const SizedBox.shrink({super.key}) : height = 0, child = null;
  final double? height;
  final Widget? child;
  @override
  Widget build(BuildContext context) => this;
}

abstract class ModalRoute<T> {
  static bool? isCurrentOf(BuildContext context) => null;
}

abstract class RouterDelegate<T> {
  Future<bool> popRoute();
}

class RouterConfig<T> {
  RouterConfig({required this.routerDelegate});
  final RouterDelegate<T> routerDelegate;
}

class PlatformDispatcher {
  Brightness get platformBrightness => Brightness.light;
}

class WidgetsBinding {
  static final instance = WidgetsBinding();
  final platformDispatcher = PlatformDispatcher();
  void addPostFrameCallback(FrameCallback callback) {}
}

abstract class Listenable {
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
}

class ChangeNotifier implements Listenable {
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}
''',
  'spring_boot_starter_flutter|lib/spring_boot_starter_flutter.dart': '''
import 'package:flutter/widgets.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

export 'package:spring_boot_dart/spring_boot_dart.dart';

abstract interface class FlutterAppCustomizer {
  void customize(FlutterAppSettings app);
}

final class FlutterAppSettings {
  TransitionBuilder? builder;
}

final class SpringColorScheme {
  Color get primary => const Color(0);
  Color get onPrimary => const Color(0);
  Color get surface => const Color(0);
}

final class ThemeBackgroundData {
  Color? get color => null;
}

final class SpringThemeData {
  SpringColorScheme get colorScheme => SpringColorScheme();
  ThemeBackgroundData? get background => null;
}

final class SpringThemes extends ChangeNotifier {
  static SpringThemes of(ApplicationContext context) => SpringThemes();
  SpringThemeData data(String name) => SpringThemeData();
  void applySource(String name, Map<String, String>? properties) {}
}

final class ThemeSelection extends ChangeNotifier {
  static ThemeSelection of(ApplicationContext context) => ThemeSelection();
  bool get followsSystem => true;
  String get systemLight => 'light';
  String get systemDark => 'dark';
  String current(Brightness platform) => systemLight;
  void select(String name) {}
}
''',
  'spring_boot_starter_flutter_navigation|lib/spring_boot_starter_flutter_navigation.dart':
      '''
import 'package:flutter/widgets.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show PathPattern;

export 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

enum PageTransition { theme, none }

final class RouteLocation {
  RouteLocation._();
  factory RouteLocation.parse(String location) => RouteLocation._();
}

final class ScreenRouteDefinition {
  ScreenRouteDefinition(this.pattern, {this.name});
  final PathPattern pattern;
  final String? name;
}

final class RouteTable {
  final List<ScreenRouteDefinition> screens = [];
  (ScreenRouteDefinition, Map<String, String>)? match(String path) => null;
}

final class ScreenEntry {}

final class Navigation extends ChangeNotifier {
  final table = RouteTable();
  ScreenEntry? get top => null;
  bool get canPop => false;
  bool pop([Object? result]) => false;
  Future<void> go(RouteLocation address, {PageTransition? transition}) async {}
  Future<T?> push<T extends Object?>(
    RouteLocation location, {
    PageTransition? transition,
  }) async => null;
}

class ScreenScope extends InheritedWidget {
  const ScreenScope({super.key, required this.notifier, required super.child});
  final ScreenEntry? notifier;
  @override
  bool updateShouldNotify(ScreenScope oldWidget) => true;
}
''',
};

const _stubPackages = [
  'flutter',
  'spring_boot_starter_flutter',
  'spring_boot_starter_flutter_navigation',
];

Future<PackageConfig> _packageConfig() async {
  final isolateConfig = await loadPackageConfigUri(
    (await Isolate.packageConfig)!,
  );
  return PackageConfig([
    for (final package in isolateConfig.packages)
      if (!_stubPackages.contains(package.name)) package,
    for (final name in _stubPackages)
      Package(
        name,
        Uri.parse('file:///$name/'),
        packageUriRoot: Uri.parse('file:///$name/lib/'),
      ),
  ]);
}

// The Flutter app: `SpringApplicationWidget` is imported from the starter.
const _flutterApp = """
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

@SpringBootApplication()
void main() {}
""";

// A screen of the app: the glue's widgets with the generated library's
// import alone.
const _screen = """
import 'package:flutter/widgets.dart';
import 'package:pkg/spring_gen/main.spring.dart';

class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) => MiniAppButtons(
    main: MainButton('Save', onPressed: () {}, progress: true, shine: true),
    secondary: SecondaryButton('Cancel', onPressed: () {}, enabled: false),
    child: const Text('Notes'),
  );
}
""";

const _miniApp = '''
spring:
  telegram:
    mini-app:
      enabled: true
''';

String _pubspec({bool navigation = true, bool web = false}) => '''
name: pkg
publish_to: none
dependencies:
  spring_boot_starter_flutter: any
  spring_boot_starter_telegram: any
${navigation ? '  spring_boot_starter_flutter_navigation: any\n' : ''}${web ? '  spring_boot_starter_web: any\n' : ''}''';

final _application = AssetId('pkg', 'lib/spring_gen/main.spring.dart');

Future<TestBuilderResult> _build(Map<String, String> files) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
      ..._stubs,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    packageConfig: await _packageConfig(),
    flattenOutput: true,
  );
}

// The generated library of the app (all its files, one text, normalized as
// [hasCode] reads it), after checking that it and [files]' `lib/src/`
// libraries compile with it.
Future<String> _generate(Map<String, String> files) async {
  final result = await _build(files);
  expect(result.errors, isEmpty);
  final output = moduleText(result, _application);
  final checked = [
    _application,
    for (final path in files.keys)
      if (path.startsWith('lib/src/')) AssetId('pkg', path),
  ];
  final errors = await resolveSources<List<String>>(
    {
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
      ...moduleSources(output),
      ..._stubs,
    },
    (resolver) async => [
      for (final id in checked)
        if (await moduleErrors(await resolver.libraryFor(id)) case ErrorsResult(
          :final diagnostics,
        ))
          for (final diagnostic in diagnostics)
            if (diagnostic.severity == Severity.error)
              '${id.path}: ${diagnostic.message}',
    ],
    rootPackage: 'pkg',
    resolverFor: 'pkg|${_application.path}',
    packageConfig: await _packageConfig(),
    readAllSourcesFromFilesystem: true,
  );
  expect(errors, isEmpty, reason: output);
  return normalize(output);
}

void main() {
  group('a Flutter app with the Mini App', () {
    late String code;

    setUpAll(() async {
      code = await _generate({
        'lib/main.dart': _flutterApp,
        'lib/src/notes_page.dart': _screen,
        'lib/resources/application.yml': _miniApp,
        'pubspec.yaml': _pubspec(),
      });
    });

    test('gets the customizer bean of the client module and the themes', () {
      expect(
        code,
        hasCode(
          'BeanDefinition<TelegramMiniAppCustomizer>('
          "name: r'telegramMiniAppCustomizer', "
          "source: r'${_application.uri}#TelegramMiniAppCustomizer', "
          'types: const [TelegramMiniAppCustomizer, FlutterAppCustomizer],',
        ),
      );
      expect(
        code,
        hasCode(
          'create: (r) => TelegramMiniAppCustomizer( '
          'app: r.optionalDependency<TelegramWebApp>(), '
          'start: r.optionalDependency<MiniAppStart>(), '
          'properties: r.optionalDependency<TelegramMiniAppProperties>(), '
          'navigation: r.optionalDependency<Navigation>(), '
          'router: r.optionalDependency<RouterConfig<Object>>(), '
          'themes: SpringThemes.of(r.dependency<ApplicationContext>()), '
          'selection: ThemeSelection.of(r.dependency<ApplicationContext>()))',
        ),
      );
      expect(code, hasCode('Dependency(TelegramWebApp, optional: true)'));
    });

    test('wraps the app the Flutter starter builds', () {
      expect(
        code,
        hasCode(
          'final class TelegramMiniAppCustomizer '
          'implements FlutterAppCustomizer, DisposableBean {',
        ),
      );
      expect(
        code,
        hasCode(
          'settings.builder = (context, child) => _TelegramMiniAppView( '
          'miniApp: miniApp, '
          'child: inner == null ? child! : inner(context, child))',
        ),
      );
      // ready() once the first frame is drawn (APP-9).
      expect(code, hasCode('start?.firstFrame();'));
      expect(
        code,
        hasCode('addPostFrameCallback((_) => widget.miniApp.firstFrame())'),
      );
    });

    test("makes Telegram's colors a theme of the Flutter starter", () {
      expect(code, hasCode("static const _theme = 'telegram';"));
      expect(code, hasCode('themes.applySource(_theme, {'));
      expect(
        code,
        hasCode(
          r"'$theme.extends': dark ? selection.systemDark : "
          'selection.systemLight,',
        ),
      );
      expect(code, hasCode("('colors.primary', colors.buttonColor),"));
      expect(code, hasCode("('colors.surface', colors.bgColor),"));
      expect(code, hasCode('app.themeChanged.listen((_) => _applyTheme())'));
      expect(code, hasCode('if (selection.followsSystem) {'));
      // The header, background and bottom bar follow the theme shown.
      expect(
        code,
        hasCode('..setHeaderColor(MiniAppColor.rgb(chrome.header))'),
      );
      expect(
        code,
        hasCode('..setBottomBarColor(MiniAppColor.rgb(chrome.bottomBar))'),
      );
    });

    test("puts Telegram's safe areas and stable height around the app", () {
      expect(code, hasCode('app.safeAreaChanged.listen(_relayout)'));
      expect(code, hasCode('app.contentSafeAreaChanged.listen(_relayout)'));
      expect(
        code,
        hasCode('app.viewportChanged.where((stable) => stable)'),
      );
      expect(
        code,
        hasCode('top: side(media.padding.top, safe.top + content.top),'),
      );
      expect(
        code,
        hasCode('size: fits ? Size(media.size.width, height) : null'),
      );
    });

    test('binds the back and settings buttons to the navigation', () {
      expect(code, hasCode('navigation.addListener(_followNavigation);'));
      expect(code, hasCode('app.backButton.show();'));
      expect(code, hasCode('router.routerDelegate.popRoute()'));
      expect(code, hasCode('app.settingsButton.show();'));
      expect(
        code,
        hasCode('navigation.push<Object?>(RouteLocation.parse(route))'),
      );
      expect(
        code,
        hasCode(
          'navigation.go(RouteLocation.parse(path), '
          'transition: PageTransition.none)',
        ),
      );
      expect(
        code,
        hasCode(
          'context.getInheritedWidgetOfExactType<ScreenScope>()?.notifier;',
        ),
      );
    });

    test('declares the bottom buttons as widgets', () {
      expect(code, hasCode('class MiniAppButtons extends StatefulWidget {'));
      expect(code, hasCode('sealed class MiniAppButton {'));
      expect(code, hasCode('final class MainButton extends MiniAppButton {'));
      expect(
        code,
        hasCode('final class SecondaryButton extends MiniAppButton {'),
      );
      expect(
        code,
        hasCode('this.position = MiniAppButtonPosition.left,'),
      );
      expect(
        code,
        hasCode(
          'app.mainButton.clicks.listen((_) => '
          '_shown?.main?.onPressed?.call())',
        ),
      );
      expect(code, hasCode('_miniApp?.withdraw(this);'));
    });

    test('leaves no mark of the template', () {
      expect(code, isNot(contains(RegExp(r'\{\{[#^/]?[A-Za-z]'))));
    });
  });

  test('without the navigation starter, no navigation', () async {
    final code = await _generate({
      'lib/main.dart': _flutterApp,
      'lib/src/notes_page.dart': _screen,
      'lib/resources/application.yml': _miniApp,
      'pubspec.yaml': _pubspec(navigation: false),
    });
    expect(code, hasCode('class MiniAppButtons extends StatefulWidget {'));
    expect(code, hasCode('Object? screenOf(BuildContext context) => null;'));
    expect(code, hasCode('bool _onTop(Object? screen) => true;'));
    for (final name in [
      'Navigation',
      'RouterConfig',
      'ScreenScope',
      'backButton',
      'settingsButton',
      'spring_boot_starter_flutter_navigation',
    ]) {
      expect(code, isNot(contains(name)));
    }
  });

  test('nothing without spring.telegram.mini-app.enabled', () async {
    final result = await _build({
      'lib/main.dart': _flutterApp,
      'pubspec.yaml': _pubspec(),
    });
    expect(result.errors, isEmpty);
    final code = moduleText(result, _application);
    expect(code, isNot(contains('TelegramMiniAppCustomizer')));
    expect(code, isNot(contains('MiniAppButtons')));
  });

  test('nothing for the server or a nested module of the package', () async {
    final result = await _build({
      'lib/main.dart': _flutterApp,
      'bin/main.dart': """
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
""",
      'lib/src/beans.dart': r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''',
      'lib/resources/application.yml': _miniApp,
      'pubspec.yaml': _pubspec(web: true),
    });
    expect(result.errors, isEmpty);
    expect(
      moduleText(result, _application),
      contains('TelegramMiniAppCustomizer'),
    );
    for (final module in [
      AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
      AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
    ]) {
      final code = moduleText(result, module);
      expect(
        code,
        isNot(contains('TelegramMiniAppCustomizer')),
        reason: '$module',
      );
      expect(code, isNot(contains('MiniAppButtons')), reason: '$module');
    }
  });

  test('a settings route without the navigation starter fails', () async {
    final result = await _build({
      'lib/main.dart': _flutterApp,
      'lib/resources/application.yml':
          '$_miniApp      settings-route: /settings\n',
      'pubspec.yaml': _pubspec(navigation: false),
    });
    expect(result.succeeded, isFalse);
    expect(
      result.errors.join('\n'),
      contains(
        'spring.telegram.mini-app.settings-route: /settings is opened by the '
        'navigation starter, and the application does not have it: add '
        'spring_boot_starter_flutter_navigation to its dependencies',
      ),
    );
  });
}
