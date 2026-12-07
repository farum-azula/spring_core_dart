// The Mini App's Flutter glue (APP-9 to APP-12 of the Telegram starter):
// what the Telegram part writes into the generated library of a Flutter
// application with `spring.telegram.mini-app.enabled: true`. The starter
// has no Flutter and the Flutter starter knows nothing of Telegram, so the
// few lines that need both are the application's: a `FlutterAppCustomizer`
// bean that wraps the app (Telegram's theme as a theme of the Flutter
// starter, the safe areas and the stable height, the back and settings
// buttons on the navigation, `ready()` after the first frame) and the
// `MiniAppButtons` widget the screens declare their bottom buttons with.
import 'package:analyzer/dart/element/element.dart';
import 'package:code_builder/code_builder.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart_generator/src/core/beans/module_emitter.dart';
import 'package:spring_core_dart_generator/src/core/builder/generated_path.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_generation.dart';

const _async = 'dart:async';
const _widgets = 'package:flutter/widgets.dart';
const _flutterStarter =
    'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
const _navigationStarter =
    'package:spring_boot_starter_flutter_navigation/'
    'spring_boot_starter_flutter_navigation.dart';
const _telegramStarter =
    'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
const _springCore = 'package:spring_core_dart/spring_core_dart.dart';

/// The package whose libraries make a library a Flutter application's.
const _flutterStarterPackage = 'spring_boot_starter_flutter';

/// The package the back and settings buttons and the start parameter
/// navigate with.
const navigationStarterPackage = 'spring_boot_starter_flutter_navigation';

const _springBootApplication = TypeChecker.fromUrl(
  'package:spring_boot_dart/src/annotations.dart#SpringBootApplication',
);

// The library of each name the template refers to as `{{Name}}`.
const Map<String, String> _libraries = {
  'StreamSubscription': _async,
  'unawaited': _async,
  'Align': _widgets,
  'Alignment': _widgets,
  'BuildContext': _widgets,
  'Color': _widgets,
  'EdgeInsets': _widgets,
  'InheritedWidget': _widgets,
  'MediaQuery': _widgets,
  'ModalRoute': _widgets,
  'RouterConfig': _widgets,
  'Size': _widgets,
  'SizedBox': _widgets,
  'State': _widgets,
  'StatefulWidget': _widgets,
  'VoidCallback': _widgets,
  'Widget': _widgets,
  'WidgetsBinding': _widgets,
  'FlutterAppCustomizer': _flutterStarter,
  'FlutterAppSettings': _flutterStarter,
  'SpringThemeData': _flutterStarter,
  'SpringThemes': _flutterStarter,
  'ThemeSelection': _flutterStarter,
  'Navigation': _navigationStarter,
  'PageTransition': _navigationStarter,
  'RouteLocation': _navigationStarter,
  'RouteTable': _navigationStarter,
  'ScreenScope': _navigationStarter,
  'MiniAppBottomButtonParams': _telegramStarter,
  'MiniAppButtonPosition': _telegramStarter,
  'MiniAppColor': _telegramStarter,
  'MiniAppColorScheme': _telegramStarter,
  'MiniAppStart': _telegramStarter,
  'TelegramBottomButton': _telegramStarter,
  'TelegramMiniAppProperties': _telegramStarter,
  'TelegramWebApp': _telegramStarter,
  'DisposableBean': _springCore,
};

final _placeholder = RegExp(r'\{\{(\w+)\}\}');

// `{{#navigation}}...{{/navigation}}`: written with the navigation starter
// only; `{{^navigation}}...{{/navigation}}`: without it only.
final _section = RegExp(
  r'\{\{([#^])navigation\}\}\n?(.*?)\{\{/navigation\}\}\n?',
  dotAll: true,
);

/// The Flutter glue of a Mini App: written into the generated library of a
/// `@SpringBootApplication` that reaches `spring_boot_starter_flutter`
/// through its imports, when `spring.telegram.mini-app.enabled` is `true`.
///
/// - [beanDefinition]: the `telegramMiniAppCustomizer` bean, a
///   `FlutterAppCustomizer` of the beans of the Telegram starter's client
///   module (none outside a browser, where it does nothing) and of the
///   Flutter starter's themes.
/// - [declarations]: its class, which wraps the app `SpringApp` builds,
///   and `MiniAppButtons`, `MainButton` and `SecondaryButton`, public in
///   the generated library, so a screen uses them with the import of that
///   library alone.
///
/// ```dart
/// // Output (in main.spring.dart):
/// BeanDefinition<TelegramMiniAppCustomizer>(
///   name: r'telegramMiniAppCustomizer',
///   types: const [TelegramMiniAppCustomizer, FlutterAppCustomizer],
///   create: (r) => TelegramMiniAppCustomizer(
///     app: r.optionalDependency<TelegramWebApp>(), ...),
/// ),
/// ...
/// class MiniAppButtons extends StatefulWidget { ... }
/// ```
final class TelegramFlutterGlue {
  /// The glue of an application whose generated library is [source], with
  /// the back and settings buttons and the start parameter on the
  /// navigation starter when [navigation].
  const TelegramFlutterGlue({required this.source, required this.navigation});

  /// The glue of the module of [build] when it is a Flutter application's
  /// (`@SpringBootApplication` on a top-level function of a library whose
  /// imports reach `spring_boot_starter_flutter`); `null` otherwise, as for
  /// the server of the same package (`bin/main.dart`), which imports no
  /// Flutter.
  static Future<TelegramFlutterGlue?> of(ModuleBuild build) async {
    final library = await build.buildStep.inputLibrary;
    if (!library.topLevelFunctions.any(
          _springBootApplication.hasAnnotationOf,
        ) ||
        !_reachesFlutterStarter(library)) {
      return null;
    }
    final packages = build.importablePackages ?? build.dependencies;
    return TelegramFlutterGlue(
      source:
          '${generatedId(build.buildStep.inputId).uri}#'
          'TelegramMiniAppCustomizer',
      navigation: packages?.contains(navigationStarterPackage) ?? false,
    );
  }

  /// Where the bean's class is: the generated library.
  final String source;

  /// Whether the application has the navigation starter.
  final bool navigation;

  // Whether [library], through its imports and exports, reaches a library
  // of the Flutter starter: only the package's own libraries and the
  // Flutter starters' are followed, which is where the way goes.
  static bool _reachesFlutterStarter(LibraryElement library) {
    final root = library.uri.pathSegments.firstOrNull;
    final seen = <LibraryElement>{library};
    final pending = [library];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      for (final next in [
        for (final fragment in current.fragments) ...fragment.importedLibraries,
        ...current.exportedLibraries,
      ]) {
        final uri = next.uri;
        if (uri.scheme != 'package') {
          continue;
        }
        final package = uri.pathSegments.first;
        if (package == _flutterStarterPackage) {
          return true;
        }
        if ((package == root ||
                package.startsWith('${_flutterStarterPackage}_')) &&
            seen.add(next)) {
          pending.add(next);
        }
      }
    }
    return false;
  }

  /// The definition of the `telegramMiniAppCustomizer` bean: the beans of
  /// the client module are optional (a native build has none), the themes
  /// are those `SpringApp` shows.
  Expression beanDefinition(ModuleEmission emission) {
    final customizer = refer('TelegramMiniAppCustomizer');
    final context =
        refer(
              'r',
            )
            .property('dependency')
            .call([], {}, [emission.spring('ApplicationContext')]);
    Expression optional(Reference type) =>
        refer('r').property('optionalDependency').call([], {}, [type]);
    Expression dependency(Reference type, {bool optional = true}) => emission
        .spring('Dependency')
        .call([type], {if (optional) 'optional': literalTrue});
    final router = TypeReference(
      (t) => t
        ..symbol = 'RouterConfig'
        ..url = _widgets
        ..types.add(refer('Object')),
    );
    final optionals = {
      'app': refer('TelegramWebApp', _telegramStarter),
      'start': refer('MiniAppStart', _telegramStarter),
      'properties': refer('TelegramMiniAppProperties', _telegramStarter),
      if (navigation) ...{
        'navigation': refer('Navigation', _navigationStarter),
        'router': router,
      },
    };
    return emission
        .spring('BeanDefinition')
        .newInstance(
          [],
          {
            'name': emission.string('telegramMiniAppCustomizer'),
            'source': emission.string(source),
            'types': literalConstList([
              customizer,
              refer('FlutterAppCustomizer', _flutterStarter),
            ]),
            'dependencies': literalConstList([
              for (final type in optionals.values) dependency(type),
              dependency(
                emission.spring('ApplicationContext'),
                optional: false,
              ),
            ]),
            'create': emission.closure(
              ['r'],
              customizer.newInstance([], {
                for (final MapEntry(key: name, value: type)
                    in optionals.entries)
                  name: optional(type),
                'themes': refer(
                  'SpringThemes',
                  _flutterStarter,
                ).property('of').call([context]),
                'selection': refer(
                  'ThemeSelection',
                  _flutterStarter,
                ).property('of').call([context]),
              }).code,
              lambda: true,
            ),
          },
          [customizer],
        );
  }

  /// The classes of the glue, after the module getter.
  Spec declarations() {
    final source = _template.replaceAllMapped(
      _section,
      (match) => (match[1] == '#') == navigation ? match[2]! : '',
    );
    return Code.scope(
      (allocate) => source.replaceAllMapped(_placeholder, (match) {
        final name = match[1]!;
        final url =
            _libraries[name] ??
            (throw StateError('No library for {{$name}} in the glue.'));
        return allocate(refer(name, url));
      }),
    );
  }
}

// The generated code. `{{Name}}` is the name imported from its library in
// [_libraries]; the sections are written with the navigation starter
// (`{{#navigation}}`) or without it (`{{^navigation}}`).
const _template = r'''
/// Telegram's Mini App in this Flutter app
/// (`spring.telegram.mini-app.enabled`): Telegram's colors as the theme
/// `telegram` (shown while the app follows the system's theme), the header,
/// background and bottom bar in the colors of the theme shown, Telegram's
/// safe areas as the padding and its stable height as the app's height,
{{#navigation}}
/// the back button while a screen can be closed, the settings button on
/// `spring.telegram.mini-app.settings-route`, the start parameter's route,
{{/navigation}}
/// the main and secondary buttons of [MiniAppButtons], and `ready()` after
/// the first frame. Outside a browser there is no `TelegramWebApp` bean and
/// it does nothing.
final class TelegramMiniAppCustomizer
    implements {{FlutterAppCustomizer}}, {{DisposableBean}} {
  /// The glue of [app] and [start], with [properties], showing [themes] as
  /// [selection] chooses{{#navigation}}, on [navigation] and [router]{{/navigation}}.
  TelegramMiniAppCustomizer({
    required this.app,
    required this.start,
    required this.properties,
    required this.themes,
    required this.selection,
{{#navigation}}
    required this.navigation,
    required this.router,
{{/navigation}}
  });

  /// The page's `Telegram.WebApp`; `null` outside a browser.
  final {{TelegramWebApp}}? app;

  /// How the app starts in Telegram.
  final {{MiniAppStart}}? start;

  /// `spring.telegram.mini-app.*`.
  final {{TelegramMiniAppProperties}}? properties;

  /// The app's themes, Telegram's among them.
  final {{SpringThemes}} themes;

  /// Which theme is shown.
  final {{ThemeSelection}} selection;
{{#navigation}}

  /// The app's screens; `null` without any.
  final {{Navigation}}? navigation;

  /// The router the back button pops, as the system's back does.
  final {{RouterConfig}}<Object>? router;
{{/navigation}}

  _TelegramMiniApp? _miniApp;

  @override
  void customize({{FlutterAppSettings}} settings) {
    final app = this.app;
    if (app == null) {
      return;
    }
    final miniApp = _miniApp = _TelegramMiniApp(
      app,
      start: start,
      themes: themes,
      selection: selection,
{{#navigation}}
      settingsRoute: properties?.settingsRoute,
      navigation: navigation,
      router: router,
{{/navigation}}
    )..open();
    final inner = settings.builder;
    settings.builder = (context, child) => _TelegramMiniAppView(
      miniApp: miniApp,
      child: inner == null ? child! : inner(context, child),
    );
  }

  @override
  Future<void> destroy() async {
    await _miniApp?.close();
  }
}

/// The main and secondary buttons of Telegram's bottom bar, shown while the
/// screen that builds this widget is on top, as the widget says (text,
/// enabled, progress, shine, position, colors), and taken back when the
/// screen leaves or the widget goes away. Outside Telegram it only shows
/// [child].
///
/// ```dart
/// MiniAppButtons(
///   main: MainButton('Save', onPressed: save, progress: saving),
///   secondary: SecondaryButton('Cancel', onPressed: cancel),
///   child: const NoteForm(),
/// )
/// ```
class MiniAppButtons extends {{StatefulWidget}} {
  /// The [main] and [secondary] buttons of the screen, around [child].
  const MiniAppButtons({this.main, this.secondary, this.child, super.key});

  /// The main button; none when `null`.
  final MainButton? main;

  /// The secondary button; none when `null`.
  final SecondaryButton? secondary;

  /// What the widget shows; nothing when `null`.
  final {{Widget}}? child;

  @override
  {{State}}<MiniAppButtons> createState() => _MiniAppButtonsState();
}

/// A button of Telegram's bottom bar: [MainButton] or [SecondaryButton].
sealed class MiniAppButton {
  /// The button labelled [text].
  const MiniAppButton(
    this.text, {
    this.onPressed,
    this.enabled = true,
    this.progress = false,
    this.shine = false,
    this.color,
    this.textColor,
    this.iconCustomEmojiId,
  });

  /// The label, 1 to 64 characters.
  final String text;

  /// Called when the button is pressed; it cannot be pressed while this is
  /// `null`.
  final {{VoidCallback}}? onPressed;

  /// Whether the button can be pressed.
  final bool enabled;

  /// Whether the button shows a progress indicator; it cannot be pressed
  /// meanwhile.
  final bool progress;

  /// Whether the button shines (Bot API 7.10).
  final bool shine;

  /// The button's color; the theme's by default.
  final {{Color}}? color;

  /// The label's color; the theme's by default.
  final {{Color}}? textColor;

  /// The custom emoji before the label (Bot API 9.5); none when `null`.
  final String? iconCustomEmojiId;
}

/// The main button of Telegram's bottom bar, in the theme's primary colors
/// by default.
final class MainButton extends MiniAppButton {
  /// The main button labelled [text].
  const MainButton(
    super.text, {
    super.onPressed,
    super.enabled,
    super.progress,
    super.shine,
    super.color,
    super.textColor,
    super.iconCustomEmojiId,
  });
}

/// The secondary button of Telegram's bottom bar (Bot API 7.10), at
/// [position] beside the main one; by default the theme's surface with its
/// primary color as the label's.
final class SecondaryButton extends MiniAppButton {
  /// The secondary button labelled [text], at [position].
  const SecondaryButton(
    super.text, {
    this.position = {{MiniAppButtonPosition}}.left,
    super.onPressed,
    super.enabled,
    super.progress,
    super.shine,
    super.color,
    super.textColor,
    super.iconCustomEmojiId,
  });

  /// Where it stands beside the main button.
  final {{MiniAppButtonPosition}} position;
}

typedef _MiniAppButtonLook = ({
  String text,
  int color,
  int textColor,
  bool active,
  bool progress,
  bool shine,
  {{MiniAppButtonPosition}}? position,
  String? icon,
});

final class _TelegramMiniApp {
  _TelegramMiniApp(
    this.app, {
    required this.start,
    required this.themes,
    required this.selection,
{{#navigation}}
    required this.settingsRoute,
    required this.navigation,
    required this.router,
{{/navigation}}
  });

  static const _theme = 'telegram';

  final {{TelegramWebApp}} app;
  final {{MiniAppStart}}? start;
  final {{SpringThemes}} themes;
  final {{ThemeSelection}} selection;
{{#navigation}}
  final String? settingsRoute;
  final {{Navigation}}? navigation;
  final {{RouterConfig}}<Object>? router;
{{/navigation}}

  final _subscriptions = <{{StreamSubscription}}<Object?>>[];
  final _declared = <_MiniAppButtonsState>[];
  var _started = false;
  ({int header, int background, int bottomBar})? _chrome;
  _MiniAppButtonLook? _main;
  _MiniAppButtonLook? _secondary;
{{#navigation}}
  bool? _backShown;
{{/navigation}}

  void open() {
    _applyTheme();
    _followTheme();
    themes.addListener(_followTheme);
    selection.addListener(_followTheme);
    _subscriptions.addAll([
      app.themeChanged.listen((_) => _applyTheme()),
      app.mainButton.clicks.listen((_) => _shown?.main?.onPressed?.call()),
      app.secondaryButton.clicks.listen(
        (_) => _shown?.secondary?.onPressed?.call(),
      ),
    ]);
{{#navigation}}
    final navigation = this.navigation;
    if (navigation == null) {
      return;
    }
    navigation.addListener(_followNavigation);
    _followNavigation();
    _subscriptions.add(app.backButton.clicks.listen((_) => _back()));
    final route = settingsRoute;
    if (route != null && route.isNotEmpty) {
      app.settingsButton.show();
      _subscriptions.add(
        app.settingsButton.clicks.listen(
          (_) => {{unawaited}}(
            navigation.push<Object?>({{RouteLocation}}.parse(route)),
          ),
        ),
      );
    }
{{/navigation}}
  }

  void firstFrame() {
    if (_started) {
      return;
    }
    _started = true;
    start?.firstFrame();
{{#navigation}}
    final navigation = this.navigation;
    if (navigation == null) {
      return;
    }
    if (_startPath(navigation.table, app.startParam) case final path?) {
      {{unawaited}}(
        navigation.go(
          {{RouteLocation}}.parse(path),
          transition: {{PageTransition}}.none,
        ),
      );
    }
{{/navigation}}
  }

  Future<void> close() async {
    themes.removeListener(_followTheme);
    selection.removeListener(_followTheme);
{{#navigation}}
    navigation?.removeListener(_followNavigation);
{{/navigation}}
    final subscriptions = [..._subscriptions];
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  void _applyTheme() {
    final colors = app.themeParams;
    final dark = app.colorScheme == {{MiniAppColorScheme}}.dark;
    const theme = 'themes.$_theme';
    themes.applySource(_theme, {
      '$theme.extends': dark ? selection.systemDark : selection.systemLight,
      '$theme.brightness': dark ? 'dark' : 'light',
      for (final (key, color) in [
        ('seed-color', colors.buttonColor),
        ('colors.primary', colors.buttonColor),
        ('colors.on-primary', colors.buttonTextColor),
        ('colors.secondary', colors.accentTextColor),
        ('colors.tertiary', colors.linkColor),
        ('colors.error', colors.destructiveTextColor),
        ('colors.surface', colors.bgColor),
        ('colors.on-surface', colors.textColor),
        (
          'colors.on-surface-variant',
          colors.subtitleTextColor ?? colors.hintColor,
        ),
        ('colors.surface-container-low', colors.sectionBgColor),
        ('colors.surface-container', colors.secondaryBgColor),
        ('colors.outline', colors.hintColor),
        ('colors.outline-variant', colors.sectionSeparatorColor),
        ('background.color', colors.bgColor),
      ])
        if (color != null) '$theme.$key': {{MiniAppColor}}.hex(color),
    });
    if (selection.followsSystem) {
      selection.select(_theme);
    }
  }

  {{SpringThemeData}} get _shownTheme => themes.data(
    selection.current(
      {{WidgetsBinding}}.instance.platformDispatcher.platformBrightness,
    ),
  );

  void _followTheme() {
    final theme = _shownTheme;
    final surface = theme.colorScheme.surface.toARGB32();
    final chrome = (
      header: surface,
      background: theme.background?.color?.toARGB32() ?? surface,
      bottomBar: surface,
    );
    if (chrome != _chrome) {
      _chrome = chrome;
      app
        ..setHeaderColor({{MiniAppColor}}.rgb(chrome.header))
        ..setBackgroundColor({{MiniAppColor}}.rgb(chrome.background))
        ..setBottomBarColor({{MiniAppColor}}.rgb(chrome.bottomBar));
    }
    _applyButtons();
  }

  MiniAppButtons? get _shown {
    for (final buttons in _declared.reversed) {
      if (buttons.current && _onTop(buttons.screen)) {
        return buttons.widget;
      }
    }
    return null;
  }

  void declare(_MiniAppButtonsState buttons) {
    if (!_declared.contains(buttons)) {
      _declared.add(buttons);
    }
    _applyButtons();
  }

  void withdraw(_MiniAppButtonsState buttons) {
    if (_declared.remove(buttons)) {
      _applyButtons();
    }
  }

  void changed() => _applyButtons();

  void _applyButtons() {
    final shown = _shown;
    final scheme = _shownTheme.colorScheme;
    _main = _applyButton(
      app.mainButton,
      shown?.main,
      _main,
      color: scheme.primary,
      textColor: scheme.onPrimary,
    );
    _secondary = _applyButton(
      app.secondaryButton,
      shown?.secondary,
      _secondary,
      color: scheme.surface,
      textColor: scheme.primary,
    );
  }

  static _MiniAppButtonLook? _applyButton(
    {{TelegramBottomButton}} target,
    MiniAppButton? button,
    _MiniAppButtonLook? shown, {
    required {{Color}} color,
    required {{Color}} textColor,
  }) {
    final look = button == null
        ? null
        : (
            text: button.text,
            color: (button.color ?? color).toARGB32(),
            textColor: (button.textColor ?? textColor).toARGB32(),
            active:
                button.enabled && button.onPressed != null && !button.progress,
            progress: button.progress,
            shine: button.shine,
            position: button is SecondaryButton ? button.position : null,
            icon: button.iconCustomEmojiId,
          );
    if (look == shown) {
      return shown;
    }
    if (look == null) {
      target
        ..hideProgress()
        ..hide();
      return null;
    }
    if (look.progress) {
      target.showProgress();
    } else {
      target.hideProgress();
    }
    target.setParams(
      {{MiniAppBottomButtonParams}}(
        text: look.text,
        color: look.color,
        textColor: look.textColor,
        isActive: look.active,
        isVisible: true,
        hasShineEffect: look.shine,
        position: look.position,
        iconCustomEmojiId: look.icon ?? (shown?.icon == null ? null : ''),
      ),
    );
    return look;
  }
{{#navigation}}

  Object? screenOf({{BuildContext}} context) =>
      context.getInheritedWidgetOfExactType<{{ScreenScope}}>()?.notifier;

  bool _onTop(Object? screen) =>
      screen == null || identical(screen, navigation?.top);

  void _followNavigation() {
    final canPop = navigation?.canPop ?? false;
    if (canPop != _backShown) {
      _backShown = canPop;
      if (canPop) {
        app.backButton.show();
      } else {
        app.backButton.hide();
      }
    }
    _applyButtons();
  }

  void _back() {
    final router = this.router;
    if (router != null) {
      {{unawaited}}(router.routerDelegate.popRoute());
    } else {
      navigation?.pop();
    }
  }

  static String? _startPath({{RouteTable}} routes, String? parameter) {
    if (parameter == null || parameter.isEmpty) {
      return null;
    }
    for (final screen in routes.screens) {
      if (screen.name == parameter && screen.pattern.isLiteral) {
        return screen.pattern.pattern;
      }
    }
    final path = '/$parameter';
    return routes.match(path) == null ? null : path;
  }
{{/navigation}}
{{^navigation}}

  Object? screenOf({{BuildContext}} context) => null;

  bool _onTop(Object? screen) => true;
{{/navigation}}
}

class _TelegramMiniAppScope extends {{InheritedWidget}} {
  const _TelegramMiniAppScope({required this.miniApp, required super.child});

  final _TelegramMiniApp miniApp;

  static _TelegramMiniApp? maybeOf({{BuildContext}} context) => context
      .dependOnInheritedWidgetOfExactType<_TelegramMiniAppScope>()
      ?.miniApp;

  @override
  bool updateShouldNotify(_TelegramMiniAppScope oldWidget) =>
      !identical(miniApp, oldWidget.miniApp);
}

class _TelegramMiniAppView extends {{StatefulWidget}} {
  const _TelegramMiniAppView({required this.miniApp, required this.child});

  final _TelegramMiniApp miniApp;
  final {{Widget}} child;

  @override
  {{State}}<_TelegramMiniAppView> createState() => _TelegramMiniAppViewState();
}

class _TelegramMiniAppViewState extends {{State}}<_TelegramMiniAppView> {
  final _subscriptions = <{{StreamSubscription}}<Object?>>[];

  @override
  void initState() {
    super.initState();
    final app = widget.miniApp.app;
    _subscriptions.addAll([
      app.safeAreaChanged.listen(_relayout),
      app.contentSafeAreaChanged.listen(_relayout),
      app.viewportChanged.where((stable) => stable).listen(_relayout),
    ]);
    {{WidgetsBinding}}.instance.addPostFrameCallback(
      (_) => widget.miniApp.firstFrame(),
    );
  }

  void _relayout(Object? _) {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      {{unawaited}}(subscription.cancel());
    }
    super.dispose();
  }

  @override
  {{Widget}} build({{BuildContext}} context) {
    final app = widget.miniApp.app;
    final media = {{MediaQuery}}.of(context);
    final safe = app.safeAreaInset;
    final content = app.contentSafeAreaInset;
    double side(double platform, double telegram) =>
        platform > telegram ? platform : telegram;
    final padding = {{EdgeInsets}}.only(
      left: side(media.padding.left, safe.left + content.left),
      top: side(media.padding.top, safe.top + content.top),
      right: side(media.padding.right, safe.right + content.right),
      bottom: side(media.padding.bottom, safe.bottom + content.bottom),
    );
    final height = app.viewportStableHeight;
    final fits = height > 0 && height < media.size.height;
    {{Widget}} child = {{MediaQuery}}(
      data: media.copyWith(
        padding: padding,
        viewPadding: padding,
        size: fits ? {{Size}}(media.size.width, height) : null,
      ),
      child: _TelegramMiniAppScope(
        miniApp: widget.miniApp,
        child: widget.child,
      ),
    );
    if (fits) {
      child = {{Align}}(
        alignment: {{Alignment}}.topCenter,
        child: {{SizedBox}}(height: height, child: child),
      );
    }
    return child;
  }
}

class _MiniAppButtonsState extends {{State}}<MiniAppButtons> {
  _TelegramMiniApp? _miniApp;
  Object? screen;
  bool current = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final miniApp = _TelegramMiniAppScope.maybeOf(context);
    if (!identical(miniApp, _miniApp)) {
      _miniApp?.withdraw(this);
      _miniApp = miniApp;
    }
    current = {{ModalRoute}}.isCurrentOf(context) ?? true;
    screen = miniApp?.screenOf(context);
    miniApp?.declare(this);
  }

  @override
  void didUpdateWidget(MiniAppButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    _miniApp?.changed();
  }

  @override
  void dispose() {
    _miniApp?.withdraw(this);
    super.dispose();
  }

  @override
  {{Widget}} build({{BuildContext}} context) =>
      widget.child ?? const {{SizedBox}}.shrink();
}
''';
