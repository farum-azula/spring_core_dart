# spring_boot_starter_flutter

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-boot-starter-flutter](https://farum-azula.org/components/spring-boot-starter-flutter)

Spring Boot for Flutter apps. It gives a Flutter app one place for its
state and services, and a way to hand them to widgets without passing
them through constructors.

You write your services and your app state as plain classes and mark
them `@Component()`. The framework creates one object of each, called a
**bean**, and connects them: a bean that needs another one simply asks
for it in its constructor. All beans live in the **application context**,
which starts when the app starts. This package puts that context into the
widget tree, so any widget can get the beans it needs, and widgets that
show a bean's state rebuild when it changes.

The rest comes with it:

- The app widget (`MaterialApp`, `CupertinoApp` or `WidgetsApp`), its
  themes, fonts and languages are set in configuration files
  (`application.properties` or `application.yml`), not in code.
- The platform is a *profile*: a file such as
  `application-ios.properties`, or a bean marked `@Profile(['android'])`,
  is used on that platform only.
- When the app goes to the background, `@Scheduled` tasks and WebSocket
  connections stop; they start again when it comes back.
- A hot reload that changed beans restarts the context with the new code.

It is for Flutter developers who want dependency injection,
configuration files and the rest of the Spring model in an app, or who
share code and habits with a Spring (or Dart Spring) server. You do not
need to know Spring to use it.

```dart
import 'package:material_ui/material_ui.dart'; // with spring_boot_starter_flutter_material
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

import 'spring_gen/main.spring.dart'; // written by the generator

@SpringBootApplication()
void main() => runApp(
  SpringApplicationWidget(
    application: () => springApplication,
    // The app widget is built from spring.flutter.app.* in the
    // configuration files.
    home: const CounterPage(),
  ),
);

// The count is a bean, not a State: any widget or service can read and
// change it. The generated proxy notifies the listeners after every method.
@ChangeNotifierComponent()
class Counter {
  int value = 0;
  void increment() => value++;
}

// Lists the bean it needs in its type and gets it as `beans`.
class CounterPage extends SpringStatelessWidget<(Counter,)> {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (counter,) = beans;
    return Scaffold(
      body: const Center(child: CounterText()),
      // Only calls a method, so a tap does not rebuild the page.
      floatingActionButton: FloatingActionButton(
        onPressed: counter.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}

// Reads counter.value in build, so it rebuilds after every increment.
class CounterText extends SpringStatelessWidget<(Counter,)> {
  const CounterText({super.key});

  @override
  Widget build(BuildContext context) {
    final (counter,) = beans;
    return Text('${counter.value}');
  }
}
```

```properties
# lib/resources/application.properties
# Scaffold needs a MaterialApp: with spring_boot_starter_flutter_material,
# the one design starter, the app is one (spring.flutter.app.type not needed).
spring.flutter.app.title=Counter
```

A complete app: the [Flutter guide](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide),
a bookstore's app that uses everything the family offers a Flutter app,
explained chapter by chapter. And the
[theme examples](https://github.com/farum-azula/spring_core_dart/tree/main/example/themes):
a Material app, a Cupertino app and the NEON theme showcase, a custom design
system (an app of type `widgets`) built from the library
[`neon_ui`](https://github.com/farum-azula/themes/tree/main/packages/neon_ui).

*In the guides:* [app, 1. The application](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#1-the-application), [2. State in beans](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#2-state-in-beans), [3. Themes](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#3-themes).

## Contents

- [Setup](#setup)
- [`SpringApplicationWidget`](#springapplicationwidget)
- [The app widget from configuration](#the-app-widget-from-configuration)
- [Beans in widgets](#beans-in-widgets)
- [State beans: `@ChangeNotifierComponent`, `@NotifyListeners`](#state-beans-changenotifiercomponent-notifylisteners)
- [Themes from properties](#themes-from-properties)
- [Messages and languages](#messages-and-languages)
- [The app lifecycle](#the-app-lifecycle)
- [Platform profiles](#platform-profiles)
- [Assets](#assets)
- [Files of the app](#files-of-the-app)
- [Resources from the network](#resources-from-the-network)
- [SQLite databases](#sqlite-databases)
- [Desktop window](#desktop-window)
- [The splash, shortcuts and the debug panel](#the-splash-shortcuts-and-the-debug-panel)
- [The page magnifier](#the-page-magnifier)
- [Configuration at build time](#configuration-at-build-time)
- [The web version's port](#the-web-versions-port)
- [Headers of the web build](#headers-of-the-web-build)
- [Search engines and link previews](#search-engines-and-link-previews)
- [Hot reload](#hot-reload)
- [Tests](#tests)
- [Known limits](#known-limits)
- [Platforms](#platforms)

## Setup

```yaml
dependencies:
  flutter:
    sdk: flutter
  spring_boot_starter_flutter: ^0.12.4

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.4
  flutter_test:
    sdk: flutter
  spring_boot_starter_test: ^0.12.4   # springBootTest, BeanOverride
```

Then:

1. Put `@SpringBootApplication()` on `main` in `lib/main.dart`.
2. Run `dart run build_runner watch` (or `build`). The generator writes
   `lib/spring_gen/main.spring.dart`, with `springApplication`: the application,
   with every bean found under `lib/`. Keep `watch` running while you
   work.
3. Put configuration files and message files into `lib/resources/`. The
   generator embeds them into the generated code, so they need no
   `flutter: assets:` entry.

**One import.** The starter depends on `spring_core_dart`,
`spring_boot_dart` and `spring_boot_starter_logging` and exports them.
`import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';`
also gives `@Component`, `@Value`, `@ConfigurationProperties`,
`@SpringBootApplication`, events, validation and JSON.

One name is left out because Flutter has its own: Boot's startup
`Banner` (Flutter has a `Banner` widget). The validation constraint on a
length is the core's `Length` (Jakarta's `@Size`; `dart:ui` has a
`Size`):

```dart
// A title from the configuration must be 1 to 60 characters long.
@ConfigurationProperties('shop')
@Validated()
class ShopProperties {
  @Length(min: 1, max: 60)
  String title = 'Books';
}
```

**Logging is on from the start**, as in a Spring Boot app. `SpringLog`
lines go to the console (`flutter run`, the IDE) in Spring Boot's
format, and into an in-memory `LogBuffer` bean that a screen can show.
The levels and patterns come from `logging.*`:

```text
INFO 82749 --- [main] spring_boot_dart.SpringApplication : The following 2 profiles are active: "desktop", "macos"
INFO 82749 --- [main] counter.lifecycle                  : App inactive
```

```properties
logging.level.root=warn
logging.level.counter=debug
```

A class gets a logger with `@Log()`: the generator writes a `log` getter
for it into `lib/spring_gen/log.spring.dart`, which the class's library
imports, and the same logger as `<Class>Log.log` for static code. The
logger is named `<package>.<Class>`, or `topic:` when given. Java
developers know this as Lombok's `@Slf4j`.

```dart
// lib/lifecycle_log.dart
import 'package:counter/spring_gen/log.spring.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';

// Writes each change of the app's state to the log.
@Component()
@Log(topic: 'counter.lifecycle')
class LifecycleLog {
  @EventListener()
  void onState(AppLifecycleStateEvent event) =>
      log.info('App ${event.state.name}');
}
```

**The other starters stay separate**, as in Spring Boot: add
`spring_boot_starter_restclient`, `spring_boot_starter_scheduling`,
`spring_boot_starter_cache`, ... when the app uses them. An app that
logs its user in or keeps secrets lists
[`spring_boot_starter_flutter_security`](https://pub.dev/packages/spring_boot_starter_flutter_security)
instead of this package: it brings this one, the OAuth2 client and the
security core.

## `SpringApplicationWidget`

The root widget, passed to `runApp`. It starts the application: it
reads the configuration files, creates the beans and runs the
application's runners. Meanwhile it shows `splash`. When the start
fails, it shows `failure` and logs the failure report. Once the context
is ready, it gives it to every widget below.

```dart
SpringApplicationWidget(
  // A function, not the value: after a hot reload the widget calls it
  // again to get the new generated code.
  application: () => springApplication,
  splash: (context) => const ColoredBox(color: Colors.white),
  failure: (context, error) => ErrorScreen(error),
  home: const CounterPage(),
)
```

| Parameter | Default | Meaning |
|---|---|---|
| `application` | required | Returns the application to run, `() => springApplication` |
| `home` | — | The first page. The widget builds the app widget around it from the configuration (next section) |
| `child` | — | Your own app widget (`MaterialApp`, ...) instead. Give `home` or `child`, not both; with neither, the `SpringApp` runs on the application's router (`RouterConfig<Object>` bean, from `spring_boot_starter_flutter_navigation` or your own) |
| `splash` | the active theme's `splash`, else an empty box | What is shown while the application starts |
| `failure` | a plain screen with the error (a short note in release builds) | What is shown when the start fails |
| `args` | none | Command-line arguments (`--name=value`), read as properties; for desktop apps started with some |
| `rerunRunnersOnReload` | `false` | Whether `ApplicationRunner` and `CommandLineRunner` beans run again after a hot reload restarts the context |

Besides starting the application, it:

- adds the platform's profiles ([Platform profiles](#platform-profiles));
- does not read the OS environment variables
  ([Configuration at build time](#configuration-at-build-time));
- loads the font files among the app's assets
  ([Fonts](#fonts));
- checks that every bean a Spring widget needs exists, so a missing one
  fails the start instead of a later build;
- publishes the app's lifecycle and pauses the context in the background
  ([The app lifecycle](#the-app-lifecycle));
- restarts the context after a hot reload that changed beans
  ([Hot reload](#hot-reload));
- closes the context when it is removed from the tree (`@PreDestroy`
  methods run, lifecycle beans stop).

Spring (Java) has no widget. The nearest thing is the `main` method of a
Spring Boot app, `SpringApplication.run(App.class, args)`.

## The app widget from configuration

With `home:`, `SpringApplicationWidget` puts a `SpringApp` at the root:
a `WidgetsApp`, `MaterialApp` or `CupertinoApp` set up by properties
instead of code. The properties can differ per profile, so iPhones can
get a `CupertinoApp` while the other platforms get a `MaterialApp`.
With both design starters in the dependencies, as here, the type is set:

```properties
# lib/resources/application.properties
spring.flutter.app.type=material
spring.flutter.app.title=NEON Books
spring.flutter.app.debug-banner=false
spring.flutter.app.locales=en,ja
```

```properties
# lib/resources/application-ios.properties: the iOS look on iPhones
spring.flutter.app.type=cupertino
```

| Key | Default | Meaning |
|---|---|---|
| `spring.flutter.app.type` | not set: the one design starter's type (`material`, `cupertino`), else `widgets`; with several, required | `widgets` (a `WidgetsApp`, no Material or Cupertino design), `material` (needed by `Scaffold`, `AppBar` and the other Material widgets) or `cupertino` |
| `spring.flutter.app.title` | empty | The app's name for the OS: the task switcher, the browser tab |
| `spring.flutter.app.debug-banner` | `true` | Flutter's DEBUG banner in debug builds |
| `spring.flutter.app.locales` | the languages of the messages files | The locales the app supports, comma-separated (`en,ja,pt_BR`) |

**The type need not be set.** As Spring Boot deduces
`spring.main.web-application-type` from the class path, the application's
starters decide: with one design starter
(`spring_boot_starter_flutter_material` → `material`,
`spring_boot_starter_flutter_cupertino` → `cupertino`) or one
`SpringAppFactory` bean of the app's own type, the app is of that type;
with none, `widgets`. With app factories of several types (both design
starters, say) the start fails, naming the property and the types, and
asks to choose one, for every platform or per platform in a profile
(`spring.flutter.app.type=cupertino` in `application-ios.properties`).
Set, the property always wins: `widgets` keeps a `WidgetsApp` although a
design starter came in through another package.

- **Locales.** By default the app supports the languages it has texts
  for: `messages.properties` counts as English, and each
  `messages_<locale>.properties` adds its locale (`messages_ja` adds
  `ja`). So the app's locales and `context.message` agree. Flutter's own
  translations for the app type (the texts of its widgets, in every
  language) are added; `flutter_localizations` comes with the starter.
  Write `locales` as one comma-separated value, also in YAML
  (`locales: en, ja`): a YAML list is not read
  ([Known limits](#known-limits)).
- **Theme.** From `spring.flutter.theme.*`, see
  [Themes from properties](#themes-from-properties).
- **`NavigatorObserver` beans** become the app's navigator observers, in
  `@Order`.
- **`FlutterAppCustomizer` beans** change whatever no property covers: a
  `builder`, keyboard `shortcuts`, the `scrollBehavior`, the app's own
  localization delegates. Each one gets the `FlutterAppSettings` once,
  before the app widget is first built, in `@Order`:

  ```dart
  // The app's own translations, and text that never grows past 130 %.
  @Component()
  class AppLocalizations implements FlutterAppCustomizer {
    @override
    void customize(FlutterAppSettings app) {
      app.localizationsDelegates.add(LegalTerms.delegate);
      app.builder = (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: child!,
      );
    }
  }
  ```

  Spring Boot (Java) customizes its web server the same way, with a
  `WebServerFactoryCustomizer` bean.
- **Checked at the start.** The settings are made once per context, when
  the application starts. An invalid value (`type=swing`,
  `debug-banner=maybe`) fails the start with the failure report, naming
  the property.
- **With `child:`** you write your own app widget, and these keys are not
  used.

There are no route properties (`routes`, `onGenerateRoute`): `home` is
the first page, and the app navigates with `Navigator`. Without `home`
(and `child`), `SpringApp` builds `MaterialApp.router` (or the Cupertino
or widgets one) on the application's `RouterConfig<Object>` bean
(`SpringApp.routerOf`): the one
[`spring_boot_starter_flutter_navigation`](https://pub.dev/packages/spring_boot_starter_flutter_navigation)
adds, or the app's own. A start with neither a `home` nor a router fails
with a message saying what to add.

## Beans in widgets

Services get their beans through their constructors. Widgets cannot:
Flutter and your own code create them, so nothing is injected into them.
A widget gets beans in one of four ways.

**`context.bean<T>()`** returns any bean by type, or by name with
`qualifier:`. It works in every widget and callback, so it suits one-off
uses, such as a button that calls a service. It does not rebuild the
widget when the bean changes.

```dart
// Sends the order when tapped.
FilledButton(
  onPressed: () => context.bean<OrderService>().placeOrder(),
  child: const Text('Order'),
);
```

**Generated getters.** Mark a bean `@BuildContextAccess()` and the
generator writes a typed getter on `BuildContext`, named after the bean:
`context.basket`. Use it for the few beans many widgets need, deep in the
tree: a basket, a session, the current user. Only marked beans get one,
so the list stays short. `@BuildContextAccess(name: 'cart')` picks
another name. The getters are generated into `spring_gen/main.spring.dart`; import
it where you use them. Like `context.bean`, a getter does not rebuild the
widget when the bean changes.

```dart
@ChangeNotifierComponent()
@BuildContextAccess()
class Basket { ... }

// In a book's tile: put the book into the basket on a tap.
IconButton(
  onPressed: () => context.basket.add(book),
  icon: const Icon(Icons.add_shopping_cart),
);
```

**`SpringStatelessWidget<(...)>`** is the usual way for a widget that
shows or uses beans. The widget lists its beans in its type, as a record,
and reads them from `beans` in `build`. Compared with `context.bean`:

- the beans are typed and listed in one place;
- the generator sees every such widget, so a missing bean fails the
  start, not some later build;
- the widget rebuilds when a state bean it shows changes (see
  [State beans](#state-beans-changenotifiercomponent-notifylisteners)).

One bean stays in place (`<(Basket,)>`). For several, name the record
with a typedef named after the widget, one bean per line with a trailing
comma ([code style](https://github.com/farum-azula/spring_core_dart/blob/main/docs/style.md#beans-of-a-widget)):

```dart
/// The beans of [BasketBadge].
typedef BasketBadgeBeans = (
  Basket,
  Clock,
);

// The basket's icon with the number of books.
class BasketBadge extends SpringStatelessWidget<BasketBadgeBeans> {
  const BasketBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final (
      basket,
      clock,
    ) = beans;
    return Badge(
      label: Text('${basket.count}'),
      isLabelVisible: clock.now().hour < 22, // no badge at night
      child: const Icon(Icons.shopping_basket_outlined),
    );
  }
}
```

Read `beans` in `build` and in the callbacks made there (`onPressed`).
A widget is immutable, and one `const` instance may be built in several
places, so after `build` it holds the beans of its latest build. A widget
built under two application contexts at once (rare: two
`SpringScope` instances) takes them into locals in `build`, as above.

A record with named fields (`({Clock utc})`, read as `beans.utc`) works
too. When several beans have a field's type, the field's name picks one,
like a constructor parameter's name in Spring. A nullable field
(`Clock?`) is optional.

**`SpringStatefulWidget<(...)>`** with a **`SpringState<W, (...)>`** is
the same for a widget that also needs a `State`: a text controller, an
animation, or work started in `initState`. The `State` has the beans as
`beans`, available from `initState` on. Dart cannot take the record from
the widget, so it is written on both; the compiler checks that they
match, and a typedef keeps it in one place.

```dart
/// The beans of [BasketPage].
typedef BasketPageBeans = (
  Basket,
  Clock,
);

class BasketPage extends SpringStatefulWidget<BasketPageBeans> {
  const BasketPage({super.key});

  @override
  State<BasketPage> createState() => _BasketPageState();
}

class _BasketPageState extends SpringState<BasketPage, BasketPageBeans> {
  @override
  void initState() {
    super.initState();
    // Fetch the basket from the server once, when the page opens.
    final (
      basket,
      _,
    ) = beans;
    basket.load();
  }

  @override
  Widget build(BuildContext context) {
    final (
      basket,
      clock,
    ) = beans;
    return Text('${basket.count} books at ${clock.now()}');
  }
}
```

A `SpringState` that overrides `dispose` or `didChangeDependencies` must
call `super`.

**When Spring widgets rebuild.** A `SpringStatelessWidget` or
`SpringState` rebuilds when one of its beans that is a `Listenable`
notifies. For a `@ChangeNotifierComponent` or `@NotifyListeners` bean,
only when the widget's `build` read its state (see
[Reading is free](#reading-is-free)). Every widget that gets beans is
also built afresh when the context is replaced after a hot reload. With
`context.bean` and the getters, listen yourself, as usual in Flutter:
`ListenableBuilder` for a `Listenable`, `StreamBuilder` for a stream.

Spring has no counterpart: a Java bean is injected into a controller or a
view, never looked up from a UI tree.

## State beans: `@ChangeNotifierComponent`, `@NotifyListeners`

In Flutter, shared state is usually a `ChangeNotifier` whose methods end
with `notifyListeners()`; a forgotten call leaves the screen stale. Here
the bean's generated proxy (an object that wraps the bean and runs code
around its methods) makes that call.

**`@ChangeNotifierComponent()`** declares a state bean from a plain
class: no `extends ChangeNotifier`, no `notifyListeners()`. It is a
`@Component`, so the class becomes a bean. Its proxy is a
`ChangeNotifier` and notifies after every public method and setter,
except the ones named in `exclude`. Getters never notify.

```dart
// The basket, shared by the book screen, the badge and the Basket screen.
@ChangeNotifierComponent(exclude: ['peek'])
class Basket {
  Basket(this._api);

  final ShopApi _api;
  final _items = <String>[];

  int get count => _items.length;      // a getter: never notifies

  void add(String isbn) => _items.add(isbn);
  void clear() => _items.clear();
  String? peek() => _items.lastOrNull; // excluded: only reads

  Future<void> load() async {          // notifies when the Future completes
    _items.addAll(await _api.basket());
  }
}
```

The class itself is no `Listenable`, since generated code cannot give it
a superclass; the bean the container hands out is. So:

- `SpringStatelessWidget` and `SpringState` subscribe to it by
  themselves;
- elsewhere, `listenableOf(bean)` gives the `Listenable`:
  `ListenableBuilder(listenable: listenableOf(context.basket), builder: ...)`.
  It throws an `ArgumentError` for an object that is no `Listenable`,
  such as an instance created by hand.

The build fails when a name in `exclude` is not a method, setter or
field of the class, or when the class declares one of
`ChangeNotifier`'s own members (`addListener`, `dispose`, ...).

**`@NotifyListeners()`** does the same for a class that already extends
`ChangeNotifier`, for example because it also notifies from a stream
callback. On the class it notifies after every public method and setter
(except `exclude`); on a method or setter, after that one only.

```dart
// Notifies after `select`, `clear` and every write to `selected`.
@Component()
@NotifyListeners()
class Search extends ChangeNotifier {
  Book? selected;

  void select(Book book) => selected = book;
  void clear() => selected = null;
}

// Only `restock` notifies.
@Component()
class Stock extends ChangeNotifier {
  final _available = <String, int>{};

  @NotifyListeners()
  void restock(String isbn, int count) => _available[isbn] = count;
}
```

Either way the listeners are notified after the method returns, also
when it throws (the state may have changed before the error), and after
a returned `Future` completes. It works on the bean the container hands
out, not on an instance created by hand. Calls the bean makes on itself
(`this.add(...)`) notify only when its proxy is a subclass proxy (a class
with private members); otherwise only calls from outside notify.

Spring has no counterpart. It is advice around the bean's methods, like
`@Transactional`.

### Reading is free

A Spring widget listens to a `@ChangeNotifierComponent` bean, or to a
class marked `@NotifyListeners`, only when its `build` read the bean's
state: a getter or a field. Calling a method (`onPressed:
counter.increment`) costs no rebuilds. So a page can hold the counter for
its button while only the `Text` that shows the count rebuilds:

```dart
class CounterPage extends SpringStatelessWidget<(Counter,)> {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (counter,) = beans;
    return Scaffold(
      body: const CounterText(),                  // rebuilt after a tap
      floatingActionButton: FloatingActionButton( // the page is not
        onPressed: counter.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

The proxy sees the reads, so the rule follows what the widget actually
shows: a build that stops reading the bean stops listening, and the next
one that reads it listens again. The bean's reads of itself, inside its
own methods, do not count.

One case to know: a read outside the widget's own `build` (in a
`ListView.builder` item builder, a `Builder` below it, a callback,
`initState`, another bean) cannot be told apart from a read for the
screen. After one, every widget holding the bean keeps listening, so the
screen is never stale but may rebuild more than needed. Call methods
rather than reading state outside `build` when that matters.

Any other `Listenable` bean (a plain `ChangeNotifier`, or one with
`@NotifyListeners` on methods only) is listened to always.

## Themes from properties

The look of the app is configuration too: the part shared by every
theme, the standard `light` and `dark` themes, and any number of themes
of your own, in `.properties` or `.yml`, per profile, even loaded from a
server at run time. There is no `ThemeData` in the code, and every value
the properties leave out is Flutter's Material 3 default. Designers can
change the look in one file without touching widget code. The full
reference, one page per topic (colors, typography, components, states,
background, images, Cupertino), starts at
[Flutter themes in YAML](../../../docs/flutter/theme/index.md).

```yaml
# lib/resources/application.yml
spring:
  flutter:
    theme:
      active: system              # system | light | dark | a custom theme
      system-light: light         # what `system` shows in the device's light mode
      system-dark: dark           # ... and in its dark mode

      # Shared by every theme
      seed-color: deepPurple      # a Colors name or '#RRGGBB'
      scheme-variant: tonalSpot   # tonalSpot | fidelity | content | vibrant | expressive | ...
      contrast: 0                 # -1 … 1
      colors:                     # any ColorScheme role over the seed's palette
        error: '#B3261E'
        surface-container-low: grey.shade100
      typography:
        font-family: Inter
        font-family-fallback: [Noto Sans JP]
        defaults: { letter-spacing: 0.1 }
        display: { font-family: Playfair Display, weight: bold }   # display large/medium/small
        title-large: { weight: 600, size: 22, height: 1.3 }       # one of the 15 TextTheme styles
        code: { font-family: JetBrains Mono, size: 13 }           # SpringTheme.of(context).textStyle('code')
      shape: { medium: 16, large: 20 }        # the Material 3 scale: none … extra-large, full
      elevation: { level1: 2 }
      visual-density: compact                 # adaptive | standard | comfortable | compact
      tap-target-size: padded
      splash: sparkle                         # ripple | sparkle | none
      motion:
        page-transition: zoom                 # platform | fadeUpwards | zoom | cupertino | fade | content | none, or { type, duration, curve }
        durations:
          medium: 250ms
        curves:
          standard: '0.2, 0, 0, 1'
      spacing: { s: 8, m: 16 }                # SpringTheme.of(context).space('m')
      components:                             # values refer to the tokens above
        app-bar: { center-title: true, scrolled-under-elevation: level2, title-style: title-large }
        button: { shape: full, padding: '24, 10' }
        filled-button: { shape: medium }
        card: { shape: large, color: $colors.surface-container-low, elevation: level1 }
        input: { style: outline, shape: small }
        navigation-bar: { label-behavior: onlyShowSelected }
        snack-bar: { behavior: floating }
        checkbox:
          fill-color: { default: $colors.outline, selected: $colors.primary, error: $colors.error }
        filled-button:
          background-color: { default: $colors.primary, hovered: { color: $colors.primary, alpha: 90% }, disabled: { color: $colors.on-surface, alpha: 12% } }
          side: { focused: { color: $colors.secondary, width: 2 } }
      tokens:                                 # the app's own values, read through SpringTheme
        brand: { accent: '#FF6B00', hero-height: 240 }

      # Themes: only what differs from the shared part
      themes:
        dark:
          seed-color: deepPurple.shade200
        ocean:
          seed-color: teal
          shape: { large: 28 }
        ocean-night:
          extends: ocean                      # ocean's properties, then these
          brightness: dark
```

- **Standard and custom themes.** `light` and `dark` always exist, made
  from the shared part with Material's light and dark palettes. A custom
  theme is light unless it says `brightness: dark` or extends a dark one.
  `extends` builds a theme on another one; a cycle or an unknown name
  fails the start. Custom themes can live in files of their own:
  `spring.config.import: resources:themes/ocean.yml`.
- **Components** are Flutter's own; `components.*` only changes what
  differs from Material 3, and the app keeps using Flutter's widgets (the
  theme generates none). Every component theme of `ThemeData` can be set
  (48: `app-bar`, `badge`, `banner`, the buttons, `card`, `checkbox`,
  `chip`, `data-table`, `date-picker`, `dialog`, `drawer`, `dropdown-menu`,
  `input`, `list-tile`, the menus, the navigation bars and rail,
  `progress-indicator`, `radio`, `scrollbar`, the search bar and view,
  `slider`, `snack-bar`, `switch`, `tab-bar`, `time-picker`, `tooltip`, ...)
  and Cupertino's `CupertinoThemeData` under `cupertino.*`. A property is
  Flutter's own, in kebab case (`titleTextStyle` is `title-text-style`) and
  is read by the type of its value (color, shape, border side, insets, text
  style, number, enum, duration, ...), so coverage does not depend on a
  hand-written list. A changed shape value reaches the components that use
  it (`shape.medium` -> cards).
- **A value per state.** What Flutter models as a `WidgetStateProperty`
  (colors, borders, elevation, text styles, overlay, cursor, ...) takes one
  value, or a map per state: `background-color: { default: $colors.primary,
  hovered: { color: $colors.primary, alpha: 90% }, pressed: $colors.tertiary,
  disabled: { color: $colors.on-surface, alpha: 12% } }`.
  The strongest state wins: `disabled` > `error` > `pressed` > `dragged` >
  `hovered` > `focused` > `selected` > `scrolled-under` > `default`; a
  state with no value (and no `default`) keeps Flutter's. A color is a
  `Colors` name, hex, a reference to a role (`$colors.primary`) or an object
  `{ color, mix: { with, amount }, alpha }`. Every
  component, property and value type is listed in the
  [configuration reference](../../../docs/configuration.md#themes-every-property).
- **Checked at the start.** Every theme is read when the application
  starts. An invalid value (`seed-color: purpel`, `shape: hugee`) or a
  misspelled key (`seed-colour`, `typography.body.colour`, an unknown
  component or component property) fails the start, naming the property
  and the valid ones, with a "did you mean" for a typo.
- **Made once.** Each theme becomes a `SpringThemeData`, a Material
  `ThemeData` and a `CupertinoThemeData` once; switching only picks
  another one.
- **Switching at run time.** The `ThemeSelection` bean holds the choice:
  `select('ocean')`, or `select('system')` to follow the device's light
  or dark mode. The app follows at once, with Flutter's animation. The
  choice is kept between runs (`spring.flutter.theme.remember`, `true` by
  default): the `ThemeChoiceStore` bean writes it at each choice (the
  app's files, IndexedDB in a browser; a bean of your own keeps it
  elsewhere, an account's settings say), and it is shown again while the
  splash shows, so a reload does not flash the default theme. A kept
  theme that no longer exists is ignored; `remember: false` keeps nothing.

  ```dart
  /// The beans of [ThemeMenu].
  typedef ThemeMenuBeans = (
    ThemeSelection,
    SpringThemes,
  );

  // A menu of every theme; picking one changes the whole app at once.
  class ThemeMenu extends SpringStatelessWidget<ThemeMenuBeans> {
    const ThemeMenu({super.key});

    @override
    Widget build(BuildContext context) {
      final (
        selection,
        themes,
      ) = beans;
      return PopupMenuButton<String>(
        onSelected: selection.select,
        itemBuilder: (_) => [
          for (final name in ['system', ...themes.names])
            CheckedPopupMenuItem(
              value: name,
              checked: selection.active == name,
              child: Text(name),
            ),
        ],
      );
    }
  }
  ```
- **Themes from a server.** `SpringThemes.loadYaml(yaml)` (or
  `load(map)`) adds or changes themes at run time, over the files'
  properties. They are checked first, so an invalid one throws a
  `ThemePropertyException` and changes nothing. `unload()` drops them
  again; a selection showing a theme that is gone falls back to `system`.

  ```dart
  // A seasonal theme published on the shop's server, shown right away.
  themes.loadYaml(await http.read(Uri.parse('https://cdn.example.com/themes.yml')));
  selection.select('winter');
  ```
- **The app's own widgets** read the theme shown, whatever the app type,
  with `SpringTheme.of(context)`. It has what Material's `Theme` has no
  place for: `colorScheme`, `textStyle('code')`, `shape('large')`,
  `space('m')`, `durations['medium']`, `curve('standard')`,
  `tokenColor('brand.accent')`, `tokenNumber('brand.hero-height')`.

  ```dart
  // A banner sized and colored by the brand's tokens.
  final theme = SpringTheme.of(context);
  Container(
    height: theme.tokenNumber('brand.hero-height'),
    color: theme.tokenColor('brand.accent'),
    padding: EdgeInsets.all(theme.space('m')),
    child: Text('NEON Books', style: theme.textStyle('headlineMedium')),
  );
  ```
- **Cupertino and Widgets apps.** `type: cupertino` gets a
  `CupertinoThemeData` from the same theme (primary color, text styles,
  backgrounds where set; iOS's defaults otherwise). `type: widgets` gets
  the theme's text style and color.
- **Replacing a part in code.** A `ThemeData` bean named `theme` or
  `darkTheme` replaces the made `light` or `dark` Material theme, and a
  `CupertinoThemeData` bean the Cupertino ones. `ThemeCustomizer` and
  `CupertinoThemeCustomizer` beans adjust every made theme, in `@Order`,
  for what the properties do not cover:

  ```dart
  // Stadium-shaped chips in every theme.
  @Component()
  class RoundedChips implements ThemeCustomizer {
    @override
    ThemeData customize(ThemeData theme, SpringThemeData spring) =>
        theme.copyWith(
          chipTheme: theme.chipTheme.copyWith(shape: const StadiumBorder()),
        );
  }
  ```

Every theme property, step by step and as a reference:
[Configuration, 17. Reference: Flutter](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#17-reference-flutter).
A complete app with every theme feature and golden screenshots of each
theme: [the Flutter guide, 3. Themes](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#3-themes).

### Typed keys

`dart run build_runner build` also writes `lib/spring_gen/theme.spring.keys.dart` (a part of
`lib/spring_gen/main.spring.dart`: import that one in your widgets) with
`context.theme`: a getter for every colour, spacing, text style and token
that the properties declare under `spring.flutter.theme` (in any theme), and
`AppThemes` with the theme names:

```dart
Card(
  color: context.theme.colors.surfaceContainerLow,
  child: Padding(
    padding: EdgeInsets.all(context.theme.spacing.m),
    child: Text('isbn', style: context.theme.typography.code),
  ),
);
context.theme.tokens.brand.accent;        // Color; heroHeight is a double
selection.select(AppThemes.ocean);        // a ThemeSelection
```

The getters read the theme shown now (a `ThemeKeyReader` over
`SpringTheme.of(context)`), so a switched or reloaded theme changes them and
the widget rebuilds. A key renamed in the properties no longer compiles. The
Material roles computed from the seed stay in `Theme.of(context).colorScheme`,
and the string API (`space('m')`, `tokenColor('brand.accent')`) stays for keys
added at run time. See the
[configuration reference](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md)
for the naming rules.

### Fonts

Font files go into any directory under `flutter: assets:` and are listed
nowhere else. When the application starts (behind the splash screen),
the starter loads every `.ttf` and `.otf` file among the app's assets,
into the family the file itself names: `Inter-SemiBold.ttf` becomes a
weight of `Inter`. The theme then names families only. Families declared
under `flutter: fonts:` keep working. A family the theme names but
neither the assets nor `flutter: fonts:` have is logged as a warning (it
may still be one of the platform's own fonts, such as `.SF UI Text`). A
file whose family cannot be read, such as a `.ttc` collection, is
skipped with a warning.

```properties
# false: load no font file this way
spring.flutter.fonts.auto-load=true
# font files for other uses, such as PDFs
spring.flutter.fonts.exclude=assets/pdf/**
```

A family declared by name is loaded from the files it lists, in any
format the platform reads (`.woff2` on the web too), and one with
`languages` only when the app shows one of them: before the first frame
when the app starts in it, else when it switches to it. The other
languages never download it, and on the web the engine fetches no
fallback fonts of its own for the characters the main font lacks.

```yaml
spring:
  flutter:
    fonts:
      families:
        Noto Sans JP:
          files: [assets/fonts/NotoSansJP.woff2]
          languages: [ja]
    theme:
      typography:
        font-family-fallback: [Noto Sans JP]
```

### Themes from a URL

A theme can be a file read from a location, under the name you choose:

```yaml
spring:
  flutter:
    theme:
      active: brand
      themes:
        brand:
          location: github:neon/themes/ocean.yml@v3   # or an https URL
          sha256: 3f9a...                             # optional: refuse other content
          refresh: 1h                                 # optional: look again in the background
        brand-dark:
          extends: brand
          brightness: dark
```

The location is read through the core's `ResourceLocations` bean, as every
location of the configuration: `github:owner/repo/path@ref` is
`https://raw.githubusercontent.com/owner/repo/ref/path` (`HEAD` without
`@ref`), an address goes through the application's `UrlFetcher` (with the
RestClient starter, the headers and timeouts of the HTTP service group whose
`base-url` it starts with), and a `ProtocolResolver` bean adds a prefix of
your own (`supabase-storage:` with the Supabase starter). `http://` stops the
start naming the property, unless `spring.remote.allow-insecure=true`; so does
a prefix nothing reads, all of them at once. The file is written
like the theme part of `application.yml` (under `spring.flutter.theme`, or
its keys at the top, or one `themes.<any name>` block); it is shown under the
name **you** gave it. Only the theme's own keys are taken: any other key
(`spring.datasource.*`, `active`, `location`) is ignored with a warning, so a
remote file never changes the app's other settings. An answer whose
`Content-Type` is an HTML page (`text/html`, `application/xhtml+xml`: a Wi-Fi
sign-in portal, a proxy's block page, a static host's index page for a
misspelt path) is not the file: it is refused with a warning naming the URL,
the status, the type and the size, and the theme in use stays. Serve the file
as `text/plain`, `application/yaml` or with no type.

The theme is always cached in the app's directory (through
[`FileTemplate`](#files-of-the-app), place `support`,
`spring/themes/<sha256 of location and pin>/`) and the cache survives restarts:

- without `refresh` it is downloaded once, by the first start that has the
  network, and read from the cache for ever: no request on later starts;
- with `refresh` the cache is used at once, and when it is older than the
  interval the file is read again in the background (`If-None-Match` /
  `If-Modified-Since`, so an unchanged file costs a `304`); a new theme is
  shown as soon as it arrives, with no restart;
- the cache belongs to the location: another `location` or `sha256`
  downloads again (that is how a new version is picked up without
  `refresh`), and the folders of locations no longer configured are removed
  at start;
- the start never waits on the network when there is a cache. With none
  (the first start) the download may take 10 seconds at most and 1 MiB at
  most; offline, an error, a timeout, a wrong `sha256` or an invalid
  theme fall back to the theme the app's own files describe for that name
  (and the next start tries again).

The typed theme keys come from the build: a downloaded file changes values,
it does not add keys. The HTTP client is the application's `UrlFetcher`: the
RestClient starter's when it is there, else the platform's (`dart:io`, the
browser's `fetch`).

### Themes without Dart

New in 0.6.3: a whole design system in YAML, read through typed keys.
Everything below is under `spring.flutter.theme`.

```yaml
colors:
  primary: '#F5E000'
tokens:
  neon:
    yellow: $colors.primary                      # a reference
    badge-fill: { color: $colors.primary, alpha: 12% }        # a color object
    modal:
      width: 460                                 # tokens nest, any depth
      border: { colors: [$neon.yellow, $neon.pink] }
styles:
  neon-chip:                                     # states for your own widget
    fill: { default: transparent, hovered: $neon.badge-fill }
    transition: 120ms ease-out
motion:
  durations: { fast: 120ms }
animations:
  border-spin: { duration: 4s, curve: linear, repeat: loop }
background:
  color: $colors.surface
  image: { location: https://cdn.example.com/bg.jpg, refresh: 1d, fallback: assets/bg.jpg }
```

```dart
context.theme.tokens.neon.modal.border.colors;     // List<Color>
context.theme.motion.fast;                         // Duration; zero with reduced motion

ThemeStates(
  style: context.theme.styles.neonChip,
  onPressed: onPressed,                            // null: disabled
  builder: (context, s) => ColoredBox(color: s.fill, child: child),
);

ThemeAnimation(
  context.theme.animations.borderSpin,
  builder: (context, t) => Transform.rotate(angle: t * 2 * pi, child: child),
);

ThemeBackground.screen('login', child: const LoginForm()); // or ThemeBackground.none(...)
```

- **References:** `$colors.primary` is the value at that path of the same
  theme. It works as a whole value or inside a color object
  (`{ color: $colors.primary, alpha: 12% }`). A Material role or shape the theme does not
  declare works too (`$colors.outline`, `$shape.extra-small`). It is not
  `${...}`, which stays Spring's placeholder for properties.
- **`ThemeStates`** follows hover, focus, press and disabled, and blends the
  values over `transition`.
  `focused` shows with the keyboard, as Flutter's focus highlight; give a
  text input's frame `showFocusAlways: true` and it shows after a tap too.
- **`background`** goes under every screen, and the scaffolds become
  transparent. Opt out of it with `ThemeBackground.none`.
- **Images from a location** (`location`, `refresh`, `sha256`, `fallback`;
  a path without a prefix, or `asset:` and the path, is an asset) are read
  through the `ResourceLocations` bean, as a theme from a URL, and cached in
  the app's files. `http://` stops the start naming the property, unless
  `spring.remote.allow-insecure=true`, which logs a warning. A private
  address takes its headers (a token) and timeouts from an HTTP service
  group of the RestClient starter. The start never waits for the network.
  On the web the server needs CORS headers. Reduced motion on the device
  stops animations and sets durations to zero.

Every key, with more examples, is in
[Configuration, Themes without Dart](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#themes-without-dart-references-states-motion-background-images).

### Markdown

`MarkdownView` shows GitHub's Markdown with the theme: the headings,
text and links from its text styles and colors, code in the `code` text
style, colored by `styles.code` (`background`, `text`, `keyword`,
`string`, `comment`, `number`, `key`, `annotation`, `variable`, `type`,
`punctuation`; each falls back on the
color scheme) and the block's `padding`, `radius`, `border` and
`border-width`. The starter knows no language of code by itself: a
fenced block is colored by the theme's `syntax.<language>` (rules of
regular expressions; Dart, Java, YAML, properties, shell, JSON, XML, Rust,
TOML, HTTP requests, SQL, Markdown, GLSL, PowerShell, nginx and JavaScript
are in [farum-azula/themes](https://github.com/farum-azula/themes),
`location: github:farum-azula/themes/themes/code.yml@<tag>`), and a block in
a language no theme has is plain text. HTML written in the Markdown is
shown as text, and a front matter is left out.

- Every code block has a copy button (in the header of a block with
  `title="..."`, in the corner of the others; `styles.code.copy: false`
  for none).
- Headings take `styles.heading` (`color`, or `h1` ... `h6`); links
  `styles.link.color`; GitHub's callouts (`> [!NOTE]`, ...)
  `styles.callout.<kind>`.
- A table's column grows to `styles.table.cell-width` (280) and wraps
  there; a table wider than the view scrolls sideways, a narrower one
  widens to the view (`styles.table.fill`, `true` by default).
- `MarkdownView(outline: MarkdownOutline())` gives the page's headings for
  an "On this page" list; `MarkdownView.resource` shows `beans.ja.md` when
  the app's language is Japanese.
- In a `WidgetsApp` or `CupertinoApp` (no Material `Theme`) it takes the
  theme's text styles with Material's sizes, not Material's light
  fallback.

```yaml
styles:
  code:
    background: $colors.surface-container-low
    keyword: '#C678DD'
    string: '#98C379'
  heading:
    color: $colors.primary
  table:
    cell-width: 240
```

```dart
MarkdownView(text, onLink: (href) => launchUrl(Uri.parse(href)));
MarkdownView.resource('resources:content/docs/beans.md');
const MarkdownView.code('server:\n  port: 8080', language: 'yaml'); // one block
```

The navigation starter's `RouteContentView` shows a route's Markdown
(`@ScreenRoute(content: ...)`) with it. See
[Markdown and code](https://github.com/farum-azula/spring_core_dart/blob/main/docs/flutter/theme/styles-and-states.md#markdown-and-code-stylescode).

## Messages and languages

`context.message` returns a text from the application's message files
(`lib/resources/messages.properties`, `messages_ja.properties`, ...) in
the app's current language: the locale of `Localizations`, else the
device's. `args` fill the `{0}`, `{1}`, ... placeholders.

```properties
# lib/resources/messages.properties
basket.total=Total: {0}
# lib/resources/messages_ja.properties
basket.total=合計：{0}
```

```dart
Text(context.message('basket.total', args: [total]));
```

A missing code throws a `NoSuchMessageException`, unless you pass
`defaultMessage:` or set `spring.messages.use-code-as-default-message=true`
(then the code itself is shown).

### Typed messages

The generator (`spring_core_dart_generator`) writes `context.messages` from
the same files into `lib/spring_gen/messages.spring.keys.dart` (import `spring_gen/main.spring.dart`): a getter for a message without
arguments, a method for one with `{0}`, `{1}`, ... (`Object?` parameters,
formatted by the same message source, in the current language):

```dart
Text(context.messages.basket.total(sum));
Text(context.messages.basket.empty);
```

A key missing in a language is a build warning; different argument counts in
two languages fail the build. `context.message('...')` stays for keys built
at run time.

The app's locales are the languages of these files unless
`spring.flutter.app.locales` lists them
([The app widget from configuration](#the-app-widget-from-configuration)).
With other files than `messages*.properties`, set
`spring.messages.basename` as one comma-separated value with `/` as the
separator (`i18n/messages,i18n/errors`): the starter looks for the
locales of these files that way ([Known limits](#known-limits)).

## The app lifecycle

Each change of Flutter's `AppLifecycleState` is published as an
`AppLifecycleStateEvent`, so any bean can react without a widget in
between:

```dart
// An unsent draft is saved when the user leaves the app.
@EventListener()
void onLifecycle(AppLifecycleStateEvent event) {
  if (event.state == AppLifecycleState.paused) drafts.save();
}
```

When the app goes to the background (`hidden` or `paused`), the context
is paused: `@Scheduled` tasks, WebSocket connections and the other
pauseable `SmartLifecycle` beans stop, then a `ContextPausedEvent` is
published. Back in the foreground (`resumed`), they start again and a
`ContextRestartedEvent` follows. This saves battery and data; it is
the context's `pause()` and `restart()` of Spring Framework 7. To keep
them running in the background:

```properties
spring.flutter.lifecycle.pause-in-background=false
```

`@Scheduled` tasks are scheduled afresh when the app comes back, so the
runs missed in the background are not made up. Tasks a bean starts
itself with the `TaskScheduler` (`scheduleAtFixedRate`,
`scheduleWithFixedDelay`, ...) are not paused: they keep running while
the system lets the app run, and when it suspended the app, they catch
up on its return as Spring's scheduler does. A fixed-rate task then
starts every run missed meanwhile at once (a 1-second rate after a
minute away: about 60 runs back to back); a fixed-delay one runs once
and goes on. So give polls and UI ticks a fixed delay, or cancel them
when their screen goes away (or on `ContextPausedEvent`). The same holds
for `@Scheduled(fixedRate: ...)` with `pause-in-background=false`, and
for a browser tab whose timers are throttled while hidden.

## Platform profiles

A profile is a name that switches configuration files and beans on. The
platform the app runs on is an active profile:

| Platform | Profiles |
|---|---|
| Android | `mobile`, `android` |
| iOS | `mobile`, `ios` |
| macOS | `desktop`, `macos` |
| Windows | `desktop`, `windows` |
| Linux | `desktop`, `linux` |
| a browser | `web` |

So an app can configure and assemble itself per platform without code.
Profile files load by themselves, and the specific one wins over the
group (`application-ios.properties` over `application-mobile.properties`):

```text
lib/resources/application.properties          api.url=https://api.neon.books
lib/resources/application-mobile.properties   images.size=small
lib/resources/application-ios.properties      push.provider=apns
```

```dart
// Each platform gets its own push service.
@Component()
@Profile(['android'])
class FcmPushService implements PushService { ... }

@Component()
@Profile(['ios'])
class ApnsPushService implements PushService { ... }
```

The profiles follow Flutter's `defaultTargetPlatform`. In a widget test
the platform is Android unless the test changes it
(`debugDefaultTargetPlatformOverride`).

## Assets

A Flutter app has two places for files, as a Spring app has
`src/main/resources` and its static content:

| | `lib/resources/` | Flutter assets (`flutter: assets:` in `pubspec.yaml`) |
|---|---|---|
| for | config files, messages, small texts and templates | images, video, sound, large data |
| how | embedded into the generated code (up to 1 MB per file) | in the app's asset bundle, loaded when read |
| location | `resources:mail/welcome.txt` | `asset:assets/intro.mp4` |
| reading | synchronous or asynchronous | asynchronous |

Both are injected the same way, with `@Value` and a `Resource`. A bean
that reads a file then does not care where it comes from:

```dart
// The About screen's logo and text.
@Component()
class AboutContent {
  AboutContent(
    @Value('asset:assets/images/logo.png') this.logo,
    @Value('asset:assets/texts/about.md') this.text,
  );

  final Resource logo;
  final Resource text;

  Future<String> read() => text.readAsString();

  // Flutter's image, video and audio APIs take the asset key.
  ImageProvider get logoImage => AssetImage((logo as AssetResource).key);
}
```

`asset:` gives an `AssetResource` of `rootBundle`; an `AssetBundle` bean
replaces `rootBundle` (in tests, for example). `asset:/assets/x.png`
works too, and so does `context.getResource('asset:...')`. `exists()`
looks the key up in the app's asset manifest, which
`SpringApplicationWidget` loads before the start. (`@Resource` is not for
this: in Spring, and here, it injects a bean by name.)

Spring (Java): a `ClassPathResource` from `@Value("resources:...")`.

The generator checks every `@Value('asset:...')`. A missing file, or one
not declared in `pubspec.yaml` (under `assets:`, `fonts:`, `shaders:` or a
deferred component), fails the build with the lines to add, instead of the
app failing when it reads the asset:

```
@Value('asset:assets/sounds/tap.mp3') in ...#Sounds: assets/sounds/tap.mp3 is
not declared in pubspec.yaml, so the app would not contain it. Add it under
`flutter: assets:`:

flutter:
  assets:
    - assets/sounds/
```

A directory entry (`- assets/sounds/`) takes in the new files of that
directory, but not those of its subdirectories (as in Flutter). Another
package's asset (`asset:packages/<package>/<path>`) is looked up in that
package: it must be a dependency of the app, directly or not, have the
file and declare it in its own `pubspec.yaml`. Keys with placeholders
(`asset:${sound.file}`) are only known at run time and are not checked, and
an asset a build hook may make (`hook/build.dart`) is only a warning.

## Files of the app

`FileTemplate` is a bean for the app's own files, in the right directory of
every platform, shaped like `SecretTemplate`: a template over a replaceable
store.

```dart
@Service()
class Library {
  Library(this.files);
  final FileTemplate files;

  Future<void> save(List<Book> books) => files.write('catalog.json', books);

  Future<List<Book>> load() async =>
      await files.read<List<Book>>(
        'catalog.json',
        const ListType<Book>(ClassType<Book>()),
      ) ??
      [];

  Future<void> cacheCover(String id, Uint8List png) =>
      files.cache.write('covers/$id.png', png);   // the OS may clear it

  Future<void> export(String csv) =>
      files.documents.write('books.csv', csv);    // the user sees it
}
```

- `write` / `read<T>` take text (`String`), bytes (`Uint8List`) or objects
  (JSON through the application's `ObjectMapper`); `exists`, `delete` (a file
  or a folder), `list(prefix)` (a folder when it ends in `/`, else the start of
  a path) and `modifiedAt` complete them. A missing file reads as `null`.
- Places: `support` (the default: private, kept, backed up), `cache`
  (`files.cache`), `documents` (`files.documents`): the directories
  `path_provider` finds, the same ones the SQLite databases use (`support` on
  Windows is `%LOCALAPPDATA%\<company>\<product>`, the machine's own, not the
  roaming directory; `cache` there is its `cache` folder). On the web all are
  IndexedDB.
- Writes are atomic (a temporary file beside the target, then a rename); a
  path stays inside its place (`..` and absolute paths throw an
  `ArgumentError`).
- Temporary files have unique names in a folder of the run
  (`<system temp>/spring/<run id>/`):

  ```dart
  final small = await files.temp(suffix: '.jpg', (file) async {
    await file.writeAsBytes(photo);          // or File(file.path) for a real file
    return compress(File(file.path));
  });                                        // deleted here, also after an error
  await files.tempDir((dir) => unzip(archive, into: dir.path));
  final keep = await files.createTemp();     // yours to delete
  ```

  What a block or `createTemp` leaves is removed when the context closes,
  and the folders of runs that died at the next start. On the web temporary
  files are in memory: they have no `path`, and `tempDir` is unsupported.
- Replaceable: declare a `FileStore` bean (an encrypting one, a remote one)
  and `FileTemplate` and the theme cache follow; declare a `FileTemplate` to
  replace the template itself.

## Resources from the network

An `http:` or `https:` resource of the `ResourceLoader` (a `Resource` of
`@Value`, `getResource`, a `ResourceView`, a `ResourceImage`) is downloaded
once and kept in the files' `cache` place: read from the disk from then on,
across starts too, and asked again in the background past its age. The
downloads go through the application's `UrlFetcher`, as every address the
resource loader reads (with the RestClient starter, the headers and timeouts
of its HTTP service groups).

```yaml
spring:
  flutter:
    resources:
      cache:
        max-size: 300MB          # the kept resources, together
        max-age: 7d              # past it: used, and asked again
        max-entry-size: 50MB     # larger: read from the network each time
        locations:               # the first rule that matches
          - pattern: https://images.example.com/**
            max-age: 1d
          - pattern: https://api.example.com/**
            enabled: false
      view:
        fade: 200ms
```

```dart
// Any resource; an image now, a type of the app's own by a renderer bean.
ResourceView(book.coverUrl, width: 40, height: 40, fit: BoxFit.cover,
    shape: const CircleBorder(), placeholder: const AvatarPlaceholder())

// For Flutter's widgets that take an ImageProvider.
CircleAvatar(backgroundImage: ResourceImage(book.coverUrl))
```

Not everything is kept: an answer with `Cache-Control: no-store`, one larger
than `max-entry-size`, and an HTML page that answers for a file of another
kind (`shop.glb` from a host that sends its index page, or a sign-in portal)
are given to the reader only. A file that cannot go to the disk (larger than
`max-size` by itself, or the disk is full) is kept in memory while the app
runs, and downloaded again in the next run.

A kept file is used until its age is past. When what was read turns out to be
something else (a host that once answered 200 with an error), forget it, and
the next read asks the server: `evict()` of the `CachedResource`, or
`ResourceLocations.evict(location)` for a location of the configuration. A file
you keep rebuilding wants a rule with `enabled: false`, or a `sha256`.

A `ResourceRenderer` bean shows a media type of the app's own in a
`ResourceView` (a document, a video). The framework has no player: a kept
resource gives `playableUri()` (the kept file, a `blob:` in a browser, or its
address while it is still being kept) for the player the app chose. The kept
file is asked for again past its age, as by any other read; while the app
runs, a newer one is written beside the one the player has, not over it:

```dart
final clip = resources.getResource(url) as CachedResource;
final uri = await clip.playableUri();
final controller = uri.scheme == 'file'
    ? VideoPlayerController.file(File(uri.toFilePath()))
    : VideoPlayerController.networkUrl(uri);
```

## SQLite databases

With [`spring_boot_starter_data`](https://pub.dev/packages/spring_boot_starter_data)
and a SQL database in the properties (`spring.datasource.url`, or
`spring.datasources.<name>.url`), a relative `sqlite:file:books.db` is a
file in the app's own directory, and SQLite's synchronous calls run on an
isolate of their own, so a long query never holds the UI. Nothing to
write: before the application starts, the starter reads the app's
directories from
[`path_provider`](https://pub.dev/packages/path_provider) and, once the
configuration files are read, sets `spring.datasource.sqlite.base-directory`
and `spring.datasource.sqlite.isolate=true` with the lowest precedence of
all (a property of your own wins). `spring.datasource.sqlite.location`
chooses the directory: `support` (the default), `cache` (the system may
delete it) or `documents` (the user's folder); any other value stops the
start. The starters do not depend on each other: this one only sets the
properties the other reads. When the directory cannot be read and none was
asked for, only `isolate` is set, and a warning says that relative file
names stay relative to the working directory.

A loader override of the `sqlite3` package (`open.overrideFor(...)`) is per
isolate: the one you make in `main` does not reach the worker isolate, which
opens the database with the package's default loader, and the data starter
has no hook to run code there. If your platform needs an override, set
`spring.datasource.sqlite.isolate=false` (a property of your own wins) to
keep the calls on the UI isolate.

| Platform | `support` |
|---|---|
| Android | the app's `databases/` directory, as `Context.getDatabasePath` |
| iOS | `Library/Application Support` |
| macOS | the container's `Application Support/<bundle id>` |
| Windows | `%LOCALAPPDATA%\<company>\<product>` (not the roaming directory); `cache` is its `cache` folder, so the two never share a folder |
| Linux | `$XDG_DATA_HOME/<app id>` |

The directory is created when it is missing. Nothing is set on the web
(that version comes later), nor in a widget test, which has no
`path_provider` plugin (install a `PathProviderPlatform` fake to test the
directories). [Every key](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#sqlite-databases).

## Desktop window

On macOS, Windows and Linux the native window is set from properties,
before the first frame is shown:

```properties
# lib/resources/application-desktop.properties
spring.flutter.desktop.window.title=NEON Books        # the OS's title bar, Dock, taskbar
spring.flutter.desktop.window.title-bar=transparent   # default | transparent | hidden
spring.flutter.desktop.window.initial-size=1280x800   # logical pixels, centered
spring.flutter.desktop.window.min-size=800x600        # the user cannot drag smaller
spring.flutter.desktop.window.max-size=1920x1080      # ... or larger
```

- `transparent`: the content is drawn under a transparent title bar and the
  window buttons stay over it (macOS: `titlebarAppearsTransparent`, hidden
  title, `.fullSizeContentView`; Windows: the frame extended into the client
  area, the caption buttons are the system's; Linux: GTK cannot draw under a
  header bar, so it is a flat header bar of its own with no title).
- `hidden`: no title bar and no window buttons; the app draws its own.
- `title` is the window's title, shown by the OS in the title bar (not with
  `transparent` or `hidden`, which draw none) and in the Dock, taskbar and
  window switcher; a blank value is the same as none (the runner's title
  stays).
- `initial-size`, `min-size` and `max-size` are `<width>x<height>` in
  logical pixels. A malformed value, or sizes that contradict each other
  (min <= initial <= max), stops the start naming the values. Maximizing a
  window with a `max-size`: macOS zoom stops at it, Windows maximizes to the
  largest allowed size, and a Linux window manager may refuse to maximize
  past it.
- Phones and the web ignore the keys.

Two widgets for the title bar the app draws itself:

```dart
Widget build(BuildContext context) {
  // Room for the traffic lights (macOS, at the left) or the caption
  // buttons (Windows, at the right); zero with the default title bar.
  final insets = DesktopWindow.insetsOf(context);
  return WindowDragArea(
    child: Padding(
      padding: EdgeInsets.only(left: insets.left, right: insets.right),
      child: const SizedBox(height: 48, child: Text('NEON Books')),
    ),
  );
}
```

`WindowDragArea` starts the OS's window drag once the pointer moves with
the primary button down (so a click or a button inside it is not a drag),
and a double click maximizes or restores the window as the OS does
(`doubleClickMaximizes: false` leaves it alone). `DesktopWindow.of(context)`
also tells the title bar style that was applied.

The runners show the window with the first frame, so the starter holds the
first frame back until the plugin's native side has set the window (at most
five seconds): the window appears as set, with no flicker. An app without
these properties pays nothing but that frame waiting for the environment.

The platform code is this package's own (a Flutter plugin, no
`window_manager` or similar): Swift on macOS, C++ on Windows (the window
procedure must answer `WM_GETMINMAXINFO` at once), C on Linux (in a `.cc`
file). Not done yet: the position, and restoring the size and position the
user left.

## The splash, shortcuts and the debug panel

**The splash.** While the application starts, `SpringApplicationWidget`
shows its `splash`, or else the active theme's `splash` (logo, title and
a loader, see
[Loaders and the splash](https://github.com/farum-azula/spring_core_dart/blob/main/docs/flutter/theme/loaders.md)).
`SplashTask` beans run behind it once the beans exist, before the app
shows; their progress is the loader's last share
(`spring.flutter.splash.tasks.enabled`, `timeout` 5s, `share` 0.2). A task
that fails or hangs does not stop the start. The starter's own tasks:
the theme chosen in an earlier run (`themeChoiceRestore`), and, when
`spring.flutter.splash.warm-up.text.enabled=true`, `textWarmUp`, which
lays out the characters of the messages (and of `TextWarmUpSource`
beans) `chunk` (200) a frame, so on the web the Noto fonts for Japanese,
Chinese or emoji download then, not at the first change of language.

```dart
// Loads the latest articles before the first screen shows.
@Component()
class WarmCache extends SplashTask {
  WarmCache(this.articles);
  final ArticleRepository articles;

  @override
  Future<void> run(SplashTaskContext task) async {
    final ids = await articles.latest();
    for (final (i, id) in ids.indexed) {
      await articles.load(id);
      task.progress((i + 1) / ids.length);
    }
  }
}
```

**The page loader on the web.** Before Flutter runs, the browser shows
the page loader the generator writes into `web/index.html` from the same
splash. A zoom made over it (a pinch, ⌘ or Ctrl with the wheel, ⌘ or
Ctrl with + and -) would stay on the site after Flutter starts, and
Flutter takes those gestures, so the same gesture could not undo it. The
loader cancels them while it is in the page
(`spring.flutter.web.loader.zoom: locked`, the default), and nothing
after; ⌘0 or Ctrl+0 still resets. The page stays zoomable for
accessibility once the app shows, as Flutter keeps it (no
`user-scalable=no`). The build adds the hash of the loader's script, with
or without the lock, to the policies it writes.

```yaml
# lib/resources/application-web.yaml
spring.flutter.web.loader.zoom: allowed   # the browser zooms over the loader too
```

**Shortcuts.** An action's keys are configuration, its handler a bean
method; keys and taps are written the same way, on every platform:

```yaml
spring:
  flutter:
    shortcuts:
      search.open: primary+k            # ⌘K on Apple's platforms, Ctrl+K elsewhere
      help.show: char:?
      debug.open: [primary+shift+d, taps:4+hold:3s]   # four quick taps, a fifth held 3 s
```

```dart
@Component()
class SearchActions {
  @Shortcut('search.open', keys: ['primary+k']) // when the configuration has none
  void open(BuildContext context) => SearchDialog.show(context);
}
```

`ShortcutHandler` and `KeyedShortcutHandler` beans, a screen's own
`ShortcutHandlers`, `ShortcutLabel` (`⌘K`, `Ctrl+K`) and notations of your
own (`ShortcutNotation` beans): see
[Configuration, keyboard shortcuts](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#keyboard-shortcuts).

**The debug panel.** Logs, frames, configuration (secrets masked), beans,
themes and the start of the running app, a section each, opened by the
action `debug.open` (⌘⇧D / Ctrl+Shift+D, or `taps:4+hold:3s` on a
phone). The sections are listed in a menu under group headers (`Logs &
state`, `Performance`, `App`, `Tools`): on a screen 600 logical pixels
wide or more a side menu always open on the left, on a phone a drawer
opened by the button in the header. A `DebugPanelSection` bean adds a
section; a `GroupedDebugPanelSection` puts it under a group.
`spring.flutter.debug.enabled` is read by the generator: `true` puts the
panel in every build, `false` in none (no code of it in the app), not set
in debug builds only.

**Memory and size.** The Isolates tab (under Performance) opens with the
app's memory, large numbers with a chart of the last three minutes: the
process's resident memory and the Dart heap (used of capacity, from the
VM service in debug builds) natively, the JavaScript heap
(used, total, limit; Chromium) on the web, and Flutter's image cache
everywhere. On the web it shows what the page downloaded too, from
Resource Timing: the total transferred and decoded, by kind and the ten
heaviest. The console's `memory` segment (`mem 182 MB · img 34 MB`) is
in the build when `spring.flutter.debug.console.segments` names it.
Nothing is read while neither shows, and with
`spring.flutter.debug.isolates.enabled: false` none of it is in the app.

**The logs: select, pick, export.** The Logs tab's text selects across
records by mouse or touch and copies with ⌘C / Ctrl+C or its context
menu. A long press, or a click with ⇧ or ⌘, marks whole records: the tab
shows how many, Copy puts them on the clipboard in the console's pattern
without colours, Clear selection ends it. `Export .log` and `Export
.jsonl` write the marked records, or all the filter shows, to
`<app>-logs-<yyyyMMdd-HHmmss>.<ext>`: a browser download on the web, the
Downloads folder on a desktop, or the first available `DebugFileExport`
bean of the app's (a share sheet with `share_plus` in the app's pubspec;
`ClipboardDebugFileExport` registered by the app for the clipboard). On a
phone without one, nothing leaves the app and the tab says what to add. The file is made in 4 ms slices, so a
full buffer holds no frame. `spring.flutter.debug.logs.export.enabled`
is its build switch (not set: debug builds), and only with
the panel or the console in the build. The debug console's `logs` pane
selects the same way (a plain tap still reaches the app until a long
press or ⇧/⌘-click starts the selection), and with the `commands` pane
`export [log|jsonl]` exports from its input line; both come and go with
the `logs` pane. See
[Configuration, the log export](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-log-export).

**Flutter's own debug tools.** The panel's Flutter tab switches them in
the running app, since DevTools cannot be drawn inside it: the widget
inspector (tap the app to select a widget; the tab shows its type, size,
position and ancestors), the performance overlay, the semantics
debugger, paint size, baselines, layer borders, pointers, the repaint
rainbow, inverted oversized images, and slow animations (1x, 2x, 5x,
10x). A tool stays as it was left while the app runs, the panel closed or
not. The tab also shows `dart devtools <address>` with the VM service's
address, to copy. What a build cannot run shows why instead of its
switch: the inspector and the paint flags need a debug build, the web
has no performance overlay, and an app on the web cannot know DevTools'
address. `spring.flutter.debug.flutter-tools.enabled` is its build
switch (the same three states as the panel's), with the panel's own
switch as its parent: a build without the panel has none of its code,
whatever its own key says.

**The network.** With `spring.flutter.debug.network.enabled: true`, the
panel's Network tab lists what the app sent and received, newest first:
every request of an `HttpTransport` bean (`RestClient` and the HTTP
service clients, the OAuth2 client, Supabase, the themes and resources from a URL, the app's own)
and every WebSocket connection of a `WebSocketTransport` bean (the
WebSocket starter, Phoenix channels), each a row with its method (read
methods in one color, write methods in another), path, status (green,
amber or red), time and size, over its bar in a waterfall of the rows
shown (overlaps and slow requests at a glance); a WebSocket's row adds
its handshake time, uptime, last heartbeat round trip and reconnects.
Chips filter by method (one per method recorded, `WS` for the
WebSockets) and by status class, a
line by the address; Pause stops recording, Clear empties it. A tap
opens a request: its headers, its timings (the time to the first byte
of a streamed response, the total, and on the web the browser's DNS,
connection, TLS, waiting and download phases when it gives them), its
sizes, its error, and with `bodies: true` its bodies, JSON indented; a
WebSocket shows its handshake, uptime, reconnects, close code, reason
and time, its Phoenix heartbeat round trips, its frames each way with
their times (Phoenix joins and leaves named) and the channels joined.
A whole response (`send`) has its total only outside the browser: it
arrives whole, and sending it as a stream to time its headers would
change its timeouts. No client changes: a
post-processor wraps the transport beans, so a request and its answer
pass through as they were. Credentials never reach the list: the
`Authorization`, `Cookie`, `Set-Cookie` and token headers, the headers a
`RestClientBuilder` marks `sensitiveHeaders`, the secret query parameters and
the password of an address are `******`; bodies are off by default, and
with `bodies` on they are cut at `body-limit` (64 KB) with their secret
JSON keys and form parameters masked. A streamed body is counted, not
gathered: it goes to the caller chunk by chunk as it reads. The last
`max-entries` (200) are kept. The module is in the build only with its
key `true`, and only as far as the panel is (its parent switch): not
set, the app has none of its code. Its colors are the debug theme's
`method-read` and `method-write`. The debug console has a compact view
of the same journal: the `network` pane (a line per request, newest at
the bottom, `GET  /api/user  200  120 ms  1.2 KB`, sockets with their
uptime and last heartbeat; scrolled up it pauses, a tap shows one line)
and the `net` header segment (`net 2 in flight · 0 failed · 1 error ·
45 ms ws`: `failed` only what got no response, a `4xx`/`5xx` an error),
each in the build only when the console's `panes` (`segments`) names it
and the recorder's key is `true`, the panel not needed.

**The frame meter.** `spring.flutter.frame-meter.enabled=true` (with
`position`, `target-rate` 60) shows one short line over the app with the
frames a second it really draws, in the theme's primary color, and a 3D
scene's beside them (`60 (120 3D)`), over a strip with a bar per frame,
from Flutter's own timings, so a phone shows whether it keeps up. The
debug panel's Frames tab adds the build and raster times and the worst
frame. It is not shown or counted while the splash shows; its look
is the theme's `frame-meter`. Every key:
[Configuration, the app widget](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-app-widget).

**The debug console.** One overlay for what the app does while it runs,
shown and hidden by the action `debug.console`, as a game's console: the
key left of `1` (`backquote`, and `section` for the `§` there on a Mac's
ISO keyboard; whatever the layout, and not while a text field has the
focus), or `taps:3+hold:2s` (three quick taps and a fourth held). Top to
bottom:

- **the header**, a row of compact segments
  (`fps 60  3D 120  lost 0  logs all`): numbers in the debug theme's number
  color, states green, amber or red;
- **the shown panes**, in the order of `panes`, top to bottom. The
  built-in `logs` (in the build and shown by default) is the newest log
  records only, colored
  as the console colors them (the time faint, the level green, yellow or
  red, the logger cyan), by the filter of the debug panel's Logs tab, live
  (without the panel, by its own `filter`); long records wrap, a wheel, a
  trackpad or a drag scrolls back through the log buffer, and at the
  bottom it follows the newest again. The built-in `commands` is what the
  commands printed over an input line. `help` is the one
  command built in and lists every command, your `@ConsoleCommand` classes
  included; while the line has the focus nothing typed reaches the app, up
  and down go through the last `history` lines.

A divider between each two neighbours moves the room between them, the
handle on the lower edge stretches or shrinks the lowest, by mouse or
touch; every height stays while the app runs, a hidden pane's too. A
hidden pane is not built at all and the next one moves up; with none
shown the console is a strip, the header alone, without a handle. The
debug panel's Console tab switches each segment and pane of the build on
and off with a tap, and reorders the header's segments by dragging them
(a long press first on touch), live.

The panes **pass the pointer through** to the app or **interact**, all of
them, yours included, with nothing for a pane to do. Interacting (the
default, `interaction: interact`), the panes work: the records scroll and
select, the input line types, the graph pans. Passing it through, every
tap, scroll, hover and drag over a pane reaches the app, under a
background of `pass-through-opacity` (0.7 by default: the app seen, the
panes read); only the header (with `Select` and the rest a pane adds) and
the handles take one. The toggle at the right of
the header (`Pass-through` / `Interact`, finger-sized) switches it; on a
desktop ⌥ (Alt) held interacts while held. Starting the records'
selection or focusing the input line switches to interacting, and it stays
so until the toggle switches back. The state lives on the `debugConsole`
bean (`interaction`); the debug panel is always interactive.

The order of `panes` is the order on screen, for the built-in panes, a
starter's and yours alike: `[commands, logs]` puts the records at the
bottom, `[logs, cart, commands]` your pane between the two. The panes
`*` lets in without naming them come after the listed ones, by their
`@ConsolePane` order (`logs` 0, `commands` 10, `graph` 25, `network` 30).

```yaml
spring.flutter.debug.console:
  panes: [commands, logs]   # the commands on top, the records at the bottom
  shown-panes: ['*']
```

The list may come from code as any property does: over the config
files with the widget's `args` (or `--dart-define`), under them with
`springApplication.setDefaultProperties` when they do not set it, or
`springBootTest(properties: {...})` in a test. The build reads the files
for what is in it, so a list from code orders and picks among those
panes.

```dart
// The config files put both in the build: panes: [logs, commands].
SpringApplicationWidget(
  application: () => springApplication,
  args: const ['--spring.flutter.debug.console.panes=commands,logs'],
  home: const HomePage(),
);
```

`enabled` decides whether the console is in the build, as the panel's
switch: not set, in debug builds only (a release build has none of it);
`true`, in every build, a release build included; `false`, in none. The
build reads
`segments` and `panes` too: a segment or pane they do not name (without
`*`) is not in the app at all, neither its bean nor its code. `header` and
`shown-panes` say what shows at the start; a name in them that the build
list lacks fails the start.

```yaml
spring:
  flutter:
    debug:
      console:
        enabled: true        # every build; not set: debug builds only; false: none
        segments: [fps, scene-fps, frames-lost, filter]  # the rest: not built
        header: [fps, filter]  # shown at the start; not set: all of segments
        panes: [logs, commands]  # top to bottom; the rest: not built; default [logs]
        shown-panes: [logs]  # shown at the start; default [logs]; [] header only
        history: 50          # the commands pane's lines up and down go through
        position: top-left
        opacity: 0.9         # of its background, 0 to 1
        interaction: interact      # or pass-through: the app takes the pointer
        pass-through-opacity: 0.7  # the panes' background while passing through
        slide-duration: 220ms # its slide in and out; 0: at once
        max-lines: 12        # the logs pane's height at the start
        width: 1             # of a wide screen, 0.2 to 1; a phone: all
        filter:
          level: warning     # the start of the Logs tab's filter too
          text: http
```

Your own segment is a class with `@ConsoleSegment` that implements
`DebugConsoleSegment` (or extends `SampledDebugConsoleSegment`), a pane
one with `@ConsolePane` that extends `DebugConsolePane`, a command one with
`@ConsoleCommand` that extends `DebugConsoleCommand`; all are injected like
any bean. The name is the annotation's, else the class's optional `name`
getter (for one registered as a plain bean or made by hand); a getter that
disagrees with the annotation fails the build. A command's `usage` is only
what follows its word. The generator registers them only in the debug part
of the app (`main.spring.debug.dart`): a segment only with the console and
when `segments` names it or holds `*`, a pane when `panes` does, a command
only with the `commands` pane, so a build without them has none of their
code; a bean of the app that injects one fails the build.

```dart
@ConsoleSegment('ping', order: 50)
class PingSegment extends SampledDebugConsoleSegment {
  PingSegment(this.api);
  final Api api;

  @override
  DebugConsoleValue read() =>
      DebugConsoleValue('${api.lastPing.inMilliseconds}', label: 'ping');
}
```

A pane is built only while it shows; `start` runs while it shows and what
it returns runs when it hides, so a hidden pane costs nothing. Draw it at
most once a frame and take its colors and fonts from the debug theme. It
stands where `panes` names it; `order` places it only among the panes
`*` lets in:

```dart
@ConsolePane('cart', order: 20)   // with `*`: after `commands` (10)
class CartPane extends DebugConsolePane {
  CartPane(this.cart);
  final Cart cart;               // a ChangeNotifier

  @override
  String get title => 'Cart';    // the Console tab's switch

  @override
  double get initialHeight => DebugConsoleView.lineHeight * 4;

  @override
  Widget build(BuildContext context, DebugConsole console) {
    final style = DebugStyle.of(context);
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) => ListView(
        children: [
          for (final item in cart.items)
            Text('${item.name} × ${item.count}', style: style.code),
        ],
      ),
    );
  }
}
```

```yaml
spring.flutter.debug.console:
  enabled: true
  panes: [logs, cart, commands]   # top to bottom
  shown-panes: [logs, cart]
```

Every key, segment, pane and command:
[Configuration, the debug console](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-debug-console).

**The application graph.** The panel's **Graph** tab (under `App`) and
the console's `graph` pane draw the app as one graph of layers, each
layer a `DebugGraphLayer` bean in its own colour, each kind of node of a
layer in its own shape: the widgets layer (the application's widgets
as a tree from top to bottom, Flutter's wrappers folded in, a flash on
each rebuild, the hot branches outlined, a tap outlines the widget over
the app), the beans layer, and the signals layer
(`spring_boot_starter_flutter_signals`: fields, computed values,
effects, a lane per bean, and the widgets that read them, merged into the
widgets layer's nodes when it shows). Left to
right, a group a lane across all columns with its title at the left,
arrows on the edges; repeated nodes fold into one (`ReviewTile ×10`)
until tapped, a lane collapses by a tap on its title. "On screen" (the
default) keeps the widgets in the window and what they read, "All"
everything, "Live only" hides the quiet nodes; a group filter, a Fit
button, a legend. It fits and centres itself when it opens, when a
filter, a layer or a fold changes and on every resize; a wheel or a drag
pans, ⌘ or Ctrl with the wheel and a pinch zoom, and nothing around it
scrolls. A tap highlights the chain before and after a node and tells
it; the pointer shows a tooltip; a node that changes flashes in the
debug theme's `graph-flash` and a pulse runs along its edges. The
engine is in the build only with a layer, each layer by its own switch
(`spring.flutter.debug.graph.layers`), the tab by
`spring.flutter.debug.graph.enabled` inside the panel's, the pane by
`console.panes: [graph]`; it lays out only when what is shown changes,
paints at most once a frame, and a hidden graph costs nothing.

```yaml
spring:
  flutter:
    debug:
      graph:
        enabled: true          # the Graph tab (not set: debug builds)
        layers: [signals]      # the layers built in (not set: every one)
      console:
        panes: [logs, graph]   # the graph pane
```

A layer of your own, its nodes, edges, kinds and switch:
[Configuration, the application graph](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-application-graph).

**Debug themes.** Every color and font of the panel, the console and the
frame meter over the app comes from a debug theme. The built-in
`default` is a dark panel of its own, the same in every app whatever the
app's theme sets, each text color readable on it (4.5:1 or more). The
built-in `app` takes the app theme's colors (`surface`, `on-surface`,
`primary`) and replaces any that does not read on the panel, so an app
that sets `on-surface: white` on a light `surface` still gets readable
text. Declare your own under `spring.flutter.debug.themes.<name>` (colors:
`background`, `text`, `dim`, `accent`, `number`, `good`, `warning`, `bad`,
`error`, `line`, `level-error`, `level-warning`, `level-info`,
`level-debug`, `time`, `logger`, `command`, `argument`, `method-read`,
`method-write`, `graph-flash`; fonts:
`font-family`, `font-size`), select one with `spring.flutter.debug.theme`,
or build one in code as a `DebugTheme` bean. What a declared theme does
not set is the `default` theme's (on a dark background), and a color it
sets that does not read is logged as a warning at the start. The panel's
Theme tab switches them live, in a row under the app's themes. An unknown
key, a value that is not a color or a theme no one has fails the start,
naming the property. Debug themes come only with the panel or the
console: a build with neither has none of their code, the `default`
theme's palette included.

```yaml
spring:
  flutter:
    debug:
      theme: night
      themes:
        night:
          background: '#101820'
          text: '#F2AA4C'
          command: '#FF8C42'
          font-family: JetBrains Mono
```

Every key:
[Configuration, debug themes](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#debug-themes).

## The page magnifier

A pinch on a trackpad, or Ctrl and the wheel, magnifies the app about the
pointer as a browser magnifies a page; two fingers pan the magnified part
before they scroll, and another page starts at its own size. A browser
cannot magnify a Flutter page by itself.

```yaml
spring:
  flutter:
    magnifier:
      enabled: true
```

Without the starter's app widget: `builder: (context, child) =>
PageMagnifier(child: child)`. More:
[The page magnifier](https://farum-azula.org/components/spring-boot-starter-flutter/magnifier).

## Configuration at build time

A Flutter app has no command line, and on a phone the OS environment
variables are of no use. So `SpringApplicationWidget` does not read them.
On desktop, a build can turn them on with
`--dart-define=spring.flutter.scan-os-environment=true`.

Values for a build come from `--dart-define` instead. They go into a
property source that wins over the config files:

```sh
flutter run --dart-define=SPRING_PROFILES_ACTIVE=dev --dart-define=API_URL=http://localhost:8080
flutter build apk --dart-define-from-file=config/prod.json
```

A define is read like an environment variable in Spring Boot:
`API_URL` answers both `@Value(r'${API_URL}')` and `api.url`.

A compiled app can only read the defines whose names the generator wrote
into `spring_gen/main.spring.dart` (`String.fromEnvironment` needs a constant
name). It writes every name the app can read: the `${...}` placeholders
of annotations, the fields of `@ConfigurationProperties` classes, the
keys of the config files, and a few such as `spring.profiles.active`.
Each name is offered as it is (`api.url`) and in the environment form
(`API_URL`). A define for any other name is not seen.

Everything defined at build time ends up in the app and can be read from
it: no secrets there.

## The web version's port

`flutter run -d chrome` (or `-d web-server`) serves the web version on a
random port, such as `localhost:54385`. That breaks whatever needs a
fixed origin: the server's CORS list, the page an SSO login sends the
browser back to. Set the port in the app's config, and every
`flutter run` on the web uses it, from an editor or the command line:

```yaml
# lib/resources/application-web.yaml: only the web reads it
spring:
  flutter:
    web:
      dev-server:
        port: 5050
```

Since Flutter 3.38, `flutter run` on the web reads its dev server's
settings from `web_dev_config.yaml` in the project directory.
`spring_core_dart_generator` writes that file from the
`spring.flutter.web.dev-server.*` properties when `build_runner` runs. It reads them
as the app reads its config in a browser: `application.*`, then
`application-web.*` (the `web` platform profile), and the files of the
profiles `spring.profiles.active` names there. Environment variables and
`--dart-define` values do not count, because the file is written at
build time: a placeholder only they resolve (`${APP_PROFILE}` without a
default) leaves out the profile name it is in (`dev,${ENV}-eu` is read as
`dev`), the import location it is in, or the document whose
`spring.config.activate.*` guard has it, with a warning (in a
`spring.flutter.*` value it fails the build). A `--web-port` or
`--web-hostname` flag still wins over the file.

| Property | Default | Description |
|---|---|---|
| `spring.flutter.web.dev-server.host` | any address | The address to listen on (`localhost`, `0.0.0.0` for other devices on the LAN) |
| `spring.flutter.web.dev-server.port` | a free port | The port, from 0 to 65535 |
| `spring.flutter.web.dev-server.base-href` | `/` | The path the app is served under, starting and ending with `/` (`/shop/`) |
| `spring.flutter.web.dev-server.https.cert-path` | none (HTTP) | The TLS certificate (PEM); serves HTTPS together with `cert-key-path` |
| `spring.flutter.web.dev-server.https.cert-key-path` | none | Its private key (PEM) |
| `spring.flutter.web.dev-server.headers.<Name>` | the web build's headers | A header added to every response (`spring.flutter.web.dev-server.headers.Cross-Origin-Opener-Policy=same-origin`), in place of the web build's header of that name; an empty value leaves it out |
| `spring.flutter.web.dev-server.proxy[n].target` | none | The server that the requests matching the rule are forwarded to (`http://localhost:8080`) |
| `spring.flutter.web.dev-server.proxy[n].prefix` | none | The rule matches paths starting with it (`/api/`) |
| `spring.flutter.web.dev-server.proxy[n].regex` | none | Or the paths matching this pattern; set exactly one of `prefix` and `regex` |
| `spring.flutter.web.dev-server.proxy[n].replace` | the path unchanged | The forwarded path: the matched part replaced, `$1` for a group |
| `spring.flutter.web.dev-server.content-security-policy` | the web build's policy, else a ready policy in the security starter's spa mode | The page's `Content-Security-Policy` header, in place of the web build's |
| `spring.flutter.web.dev-server.content-security-policy-report-only` | the web build's, else `false` | `true` sends the policy as `Content-Security-Policy-Report-Only` (reported, not blocked). Only `true` or `false` |
| `spring.flutter.web.dev-server.content-security-policy-connect-src` | none | Origins added to the `connect-src` of spa mode's ready policy |

The proxy is the simplest way to talk to your own server during
development. With `/api/` forwarded to the server, the page and the API
have one origin: no CORS settings on the server, and a session cookie is
an ordinary first-party cookie, so a login with a session works in every
browser, including those that block third-party cookies.

```properties
# lib/resources/application-web.properties
spring.flutter.web.dev-server.port=5050
spring.flutter.web.dev-server.proxy[0].prefix=/api/
spring.flutter.web.dev-server.proxy[0].target=http://localhost:8080
# the app calls the API at its own origin: http://localhost:5050/api/...
```

The build fails, naming the property, for a port outside 0..65535 or not
a number, an empty host, a `base-href` without the slashes, only one of
the two HTTPS paths, or a proxy rule without `target` or without exactly
one of `prefix` and `regex`. A misspelt `spring.flutter.web.dev-server.*` name is a
warning.

The generated file starts with a `# GENERATED FILE - DO NOT MODIFY BY HAND.`
comment saying where its values come from; edit the properties, not the
file. Commit it with the other
generated files, so that `flutter run` works right after a checkout.
Without these properties nothing is written. A `web_dev_config.yaml` you
wrote yourself is never changed or deleted: with the properties set as
well, the build fails and asks you to remove one of the two (the headers
of the web build alone, next section, leave it as it is). After
deleting the file, run `dart run build_runner clean` or change a file of
`lib/resources/`: `build_runner` does not watch `web_dev_config.yaml`.

These settings are for `flutter run` only: `flutter build web` makes
files for your own web server, which has its own settings. The headers of
the next section are the exception: the build writes them for the host,
and the dev server sends them too.

## Headers of the web build

A web app should send a few headers with every file: `Strict-Transport-Security`
(the browser comes back over HTTPS only), `X-Content-Type-Options: nosniff`,
a `Referrer-Policy`, and a Content Security Policy, which tells the
browser which scripts, styles and connections the page may use, so a
script injected into it is refused. Cloudflare Pages reads the headers of
a site from the `_headers` file of the build, which `flutter build web`
copies from `web/_headers`. Set the headers in the app's config, and
`spring_core_dart_generator` writes them into that file when
`build_runner` runs:

```yaml
# lib/resources/application-web.yaml
spring:
  flutter:
    web:
      headers:
        Strict-Transport-Security: max-age=31536000; includeSubDomains
        X-Content-Type-Options: nosniff
        Referrer-Policy: strict-origin-when-cross-origin
      content-security-policy: >-
        default-src 'self';
        script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com;
        style-src 'self' 'unsafe-inline';
        img-src 'self' data: blob:;
        font-src 'self' https://fonts.gstatic.com;
        connect-src 'self' https://www.gstatic.com https://fonts.gstatic.com;
        worker-src 'self' blob:;
        object-src 'none'; base-uri 'self'; frame-ancestors 'none'
```

The same in a `.properties` file:

```properties
# lib/resources/application-web.properties
spring.flutter.web.headers.Strict-Transport-Security=max-age=31536000; includeSubDomains
spring.flutter.web.headers.X-Content-Type-Options=nosniff
spring.flutter.web.headers.Referrer-Policy=strict-origin-when-cross-origin
spring.flutter.web.content-security-policy=default-src 'self'; \
  script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com; \
  style-src 'self' 'unsafe-inline'; \
  img-src 'self' data: blob:; \
  font-src 'self' https://fonts.gstatic.com; \
  connect-src 'self' https://www.gstatic.com https://fonts.gstatic.com; \
  worker-src 'self' blob:; \
  object-src 'none'; base-uri 'self'; frame-ancestors 'none'
```

That policy is what Flutter's web engine needs and nothing more:
`'wasm-unsafe-eval'` compiles the WebAssembly of CanvasKit and Skwasm (no
`eval` of JavaScript), `https://www.gstatic.com` serves CanvasKit (a build
with `--no-web-resources-cdn` needs only `'self'`), the engine writes a
`<style>` element (`'unsafe-inline'` styles), fetches the fallback fonts
of `https://fonts.gstatic.com`, and runs Skwasm in `blob:` workers. Add
the origins your app calls to `connect-src`.

| Property | Default | Description |
|---|---|---|
| `spring.flutter.web.headers.<Name>` | none | A header sent with every file. The map merges across the config files, the more specific file winning per header; an empty value leaves the header out |
| `spring.flutter.web.content-security-policy` | none | The page's `Content-Security-Policy`, sent with every file, with the hashes of the build's scripts added (below). Setting it and `headers.Content-Security-Policy` both fails the build |
| `spring.flutter.web.content-security-policy-report-only` | `false` | `true` sends the policy as `Content-Security-Policy-Report-Only`: browsers report what it would block and block nothing, a way to try a policy on the live site first |

The keys are read as the app reads its config in a browser
(`application.*`, then `application-web.*` and the profiles named there),
at build time only: nothing of them is in the app, and a placeholder only
the running app resolves fails the build. Nothing is written while none
of them is set.

Cloudflare keeps one rule per path pattern: a second rule of `/*` takes
the place of the first, whose headers are then not sent. So the build
never writes a rule of a pattern your file has: its lines go into your
own rule, between two comment lines, which Cloudflare skips. A
`web/_headers` written by hand,

```text
/*
  X-Frame-Options: DENY
```

is, after a build with the keys above,

```text
/*
  X-Frame-Options: DENY
  # spring:headers:start
  # Generated from spring.flutter.web.headers.* and spring.flutter.web.content-security-policy on every build: change the configuration, not these lines.
  Strict-Transport-Security: max-age=31536000; includeSubDomains
  X-Content-Type-Options: nosniff
  Referrer-Policy: strict-origin-when-cross-origin
  Content-Security-Policy: default-src 'self'; script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' https://fonts.gstatic.com; connect-src 'self' https://www.gstatic.com https://fonts.gstatic.com; worker-src 'self' blob:; object-src 'none'; base-uri 'self'; frame-ancestors 'none'
  # spring:headers:end
```

A file without a rule of `/*` gets one between the same markers; a file
that does not exist is made. Every build replaces exactly the lines
between the markers, with the same bytes for the same file and keys, and
removes them when the keys go (the file too when nothing else is in it).
The rest of the file is yours, kept as it is. The build fails, naming the
line, and leaves the file as it is, when your rule of `/*` sets a header
the build writes there as well; keep one of the two.

The build adds what its own scripts in `web/index.html` need to the
policy's `script-src`: the page loader of the theme's splash (with the
zoom lock of `spring.flutter.web.loader.zoom` or without it), the script
of `spring.flutter.web.page.wasm-allow-list`, the blocks of
`swipe-to-close: false` and `max-pixel-ratio`, and a page part's script
(the Telegram starter's), each by the `'sha256-...'` hash of exactly its
text. A policy without `script-src` gets one made of its `default-src`
and these. A policy written as `headers.Content-Security-Policy` is sent
as written.

`flutter run` sends the same headers and policy, so development runs
under what production sends. Each `spring.flutter.web.dev-server.*` key
([The web version's port](#the-web-versions-port)) takes the place of
the production key of its name, and an empty value leaves a header out
(`Strict-Transport-Security` would make a browser that got it from the
dev server over HTTPS come back to `localhost` over HTTPS only):

```yaml
# lib/resources/application-web.yaml
spring:
  flutter:
    web:
      dev-server:
        headers:
          Strict-Transport-Security: ""
        # hot reload evaluates code, which the policy forbids
        content-security-policy-report-only: true
```

`spring.web.resources.cache.cachecontrol.*`, Spring Boot's browser cache
keys, write the cache rules of the build into the same file (the same
lines in your rules of `/*` and `/assets/*`, when you have them):
`no-cache` for the files without a hash in their names, the keys'
`Cache-Control` for the app's images and fonts. See
[the configuration reference](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-headers-of-the-web-build-web_headers)
for them and for the rules of the file. Another host needs these headers
from its own settings: `_headers` is Cloudflare's format.

## Search engines and link previews

A Flutter web app draws on a canvas, so its HTML has no text for a search
engine or a link preview. With `spring.flutter.web.seo.enabled`, the
generator writes a page per address into `web/`: a copy of `index.html`
with the page's title, description, `canonical` and `og:*` tags, and its
text as plain HTML under the page loader (never shown, never removed).
It also writes `sitemap.xml`, `robots.txt`, `llms.txt` and
`llms-full.txt`. The pages come from Markdown folders, from pages listed
in the properties, and, with `spring_boot_starter_flutter_navigation`,
from the app's routes (`from-routes: true`):

```yaml
# lib/resources/application-web.yml
spring:
  flutter:
    web:
      seo:
        enabled: true
        site-url: https://example.com
        from-routes: true
```

`seo.page-files` names the pages' files: `directory` (the default,
`<path>/index.html`, addresses ending in `/`) or `html` (`<path>.html`,
which Cloudflare Pages, GitHub Pages and Netlify serve at `<path>`).
`seo.exclude` lists globs of Markdown files that make no page
(`['**/contents*.md']`).

The build also fills `web/index.html` and `web/manifest.json` from
`spring.flutter.app.title`, `spring.flutter.app.description` and the
theme's colors, and writes the page settings of
`spring.flutter.web.page.*` and `spring.flutter.web.loader.*` into
`web/index.html`, all as a released app reads them in a browser
(`application-web.*` and `application-release.*` over `application.*`):

| Key | Default | Meaning |
|---|---|---|
| `spring.flutter.web.page.translate` | `true` | `false`: browsers and Google no longer offer to translate the page (Flutter's text is on a canvas) |
| `spring.flutter.web.page.max-pixel-ratio` | the screen's | The most pixels per point Flutter draws at: `2` on a 3x phone draws 2.25 times fewer pixels |
| `spring.flutter.web.page.swipe-to-close` | `true` | `false` keeps an app's own browser (a messenger's, a social app's) from closing the page on a swipe down |
| `spring.flutter.web.loader.zoom` | `locked` | `locked`: the page loader cancels the browser's zoom gestures while it shows, nothing after (⌘0 or Ctrl+0 still resets); `allowed`: the browser zooms over the loader too, and that zoom stays after Flutter starts. Another value fails the build |
 Every key, what is written where, and how to serve the
pages: [Configuration, the site's pages](https://github.com/farum-azula/spring_core_dart/blob/main/docs/configuration.md#the-sites-pages-springflutterwebseo).

## Hot reload

A hot reload (`r` in `flutter run`, saving in the IDE) puts the new code
into the running app without starting it again: `main` does not run, and
the objects in memory stay. For beans that is a problem. The application
context was built from the old generated code, so a new `@Component`
would be missing and a changed one would keep its old dependencies.

`SpringApplicationWidget` takes care of it, as Spring Boot DevTools'
*restart* does; it is on by default and needs no setup. Flutter calls the
root widget's `reassemble()` on every hot reload. There the widget
compares the fingerprint of the generated code (in
`lib/spring_gen/main.spring.debug.dart`, which only debug builds compile) with the one the running context was built from.

**Only method bodies changed: the context stays.** The fingerprint is the
same, so nothing restarts. Dart already runs the new method bodies, and
the beans keep their state.

```dart
@Component()
@BuildContextAccess()
class Counter extends ChangeNotifier {
  int value = 0;
  void increment() {
    value += 2;          // was `value++`: after `r` the next tap adds 2,
    notifyListeners();   // and the count reached so far is kept
  }
}
```

**Beans, annotations or `lib/resources/` changed: the context restarts.**
With `dart run build_runner watch` running, the generator rewrites
`spring_gen/main.spring.dart` a moment after you save. The next hot reload sees a
new fingerprint, and the widget:

1. closes the running context (`@PreDestroy` methods run, lifecycle
   beans stop, `ContextClosedEvent`);
2. starts the application again with the new beans and config files. The
   `ApplicationRunner` instances do not run again, unless
   `rerunRunnersOnReload: true`: the app did not really start again;
3. builds the widgets below it afresh, their `State` instances included, so no
   widget keeps a bean of the closed context. Navigation and scroll
   positions start over, as after a hot restart, but the app process
   (and anything outside the context) stays.

```dart
// Added while the app runs; `build_runner watch` regenerates, then `r`:
@Component()
class Clock {
  DateTime now() => DateTime.now();
}

// and in a widget:
Text('${context.bean<Clock>().now()}');   // found: the context restarted
```

```properties
# application.properties: no code changed, still a restart
counter.step=2
```

**What a hot reload cannot do.** Without `build_runner watch` the
generated code stays old: a new bean is not found until you run the
generator and reload again. A change Flutter itself cannot hot reload (a
changed `main`, an enum turned into a class, ...) needs a hot restart
(`R`), which starts everything from `main`. When the restart of the
context fails (a bean that throws, a bad property), the failure screen
shows the error; fix the code and reload again, and the widget starts
the application anew.

**Turning it off.** A context restart drops the state of every bean. To
keep the context as it is after every hot reload (and restart by hand
with `R` when beans changed), set Spring Boot DevTools' switch:

```properties
spring.devtools.restart.enabled=false
```

Release and profile builds have no hot reload, so none of this happens
there.

## Tests

`springBootTest` from `spring_boot_starter_test` works under
`flutter_test`. It starts the application once for the file's tests,
with test properties and fakes. Put the widget under a `SpringScope` with
the test's context, and under a `SpringApp` for the app widget, themes
and texts of the properties. Replace beans with `BeanOverride`:

```dart
void main() {
  final app = springBootTest(
    springApplication,
    properties: {'counter.step': 2},
    overrides: [BeanOverride<Clock>(FixedClock())],
  );

  setUp(app.markDirty); // a fresh Counter for every test

  testWidgets('a tap adds the step', (tester) async {
    await tester.pumpWidget(
      SpringScope(
        applicationContext: app.context,
        child: const SpringApp(home: CounterPage()),
      ),
    );
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
  });
}
```

The same as a `@SpringBootTest` class. A class has no widget tests yet:
`@WidgetTest` methods, which get a `WidgetTester`, are planned. Its
`@Test()` methods check the beans behind the widgets, with the same
properties and fakes:

```dart
// test/counter_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/main.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import 'spring_gen/counter.test.spring.dart'; // generated

@SpringBootTest(properties: {'counter.step': 2})
@DirtiesContext() // a fresh Counter for every test
class CounterTest {
  @TestBean()
  final Clock clock = FixedClock();

  @Autowired()
  late Counter counter;

  @Test()
  void incrementAddsTheStep() {
    counter.increment();
    expect(counter.value, 2);
  }
}

void main() {
  // No testWidgets in the file: set up Flutter's binding for the beans.
  TestWidgetsFlutterBinding.ensureInitialized();
  runSpringTests();
}
```

`springBootTest` adds no platform profile. To test the start itself
(splash, a failed start, the platform profiles), pump
`SpringApplicationWidget` as `runApp` does.

A `SpringStatelessWidget` can also be built with fakes and no
application, through `buildWith`:
`const BasketBadge().buildWith(context, (FakeBasket(), FakeClock()))`.

More, and the planned Flutter test starter:
[Flutter testing](https://github.com/farum-azula/spring_core_dart/blob/main/docs/flutter-testing.md).

## Known limits

- **`spring.flutter.app.locales` and `spring.messages.basename` are read
  as single values.** Write them comma-separated, also in YAML
  (`locales: en, ja`). A YAML list (`[en, ja]`) is not seen: the locales
  then come from the message files, and the starter looks for the
  locales of `messages*.properties` even when the application's
  `MessageSource` reads other files. Write the basename with `/`
  (`i18n/messages`): the `MessageSource` also accepts dots
  (`i18n.messages`), but the starter then finds no locale files.
- **`ThemeConfig` is not exported.** `SpringThemes.config` returns one
  and `SpringThemeData.of` takes one, but an app cannot name the type.
  Its values are readable (`themes.config.active`); to show a theme, use
  `SpringThemes.data(name)` and `ThemeSelection`.
- **Widgets with the same beans record share one binding.** The
  generator writes one binding per record type, and widgets find it by
  that type. When a bean is missing, the start fails naming one of the
  widgets that use the record, not each of them.
- **No route properties**: with `home` the app navigates with
  `Navigator`; for routes, leave `home` out and add a router
  (`spring_boot_starter_flutter_navigation`)
  ([The app widget from configuration](#the-app-widget-from-configuration)).
- **`SpringApplicationWidget` takes no bean overrides** for tests: a
  test that replaces beans and starts the whole app adds the overrides
  to a copy of `springApplication` itself (see the Flutter guide's
  `test/support/fake_server.dart`).

## Platforms

Android, iOS, macOS, Windows, Linux and the web. On Fuchsia the only
platform profile is `fuchsia`.

The starter's own platform code is the [desktop window](#desktop-window)
(macOS, Windows, Linux; none on the other platforms). The other plugin it
brings is `path_provider` (flutter.dev), for the directory of
[SQLite databases](#sqlite-databases). Logins and secrets (the Keychain, the Android Keystore, the
system's login window, widgets that follow the logged-in user) are
[`spring_boot_starter_flutter_security`](https://pub.dev/packages/spring_boot_starter_flutter_security),
which brings this package; an app without a login carries none of it.
