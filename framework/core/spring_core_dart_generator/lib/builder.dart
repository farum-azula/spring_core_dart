/// The `build_runner` entry points of `spring_core_dart_generator`.
///
/// `build_runner` finds the factories here through the package's
/// `build.yaml`; applications do not import this library. The generator
/// turns annotated Dart classes into plain Dart code at build time, because
/// Dart AOT and Flutter have no `dart:mirrors` to discover them at runtime:
///
/// - A library with a `@ComponentScan()` variable gets a sibling
///   `*.spring.dart` file with a `BeanModule`: one `BeanDefinition` per bean
///   found in its directory, plus the `@Configurable` configurers; beside it,
///   each when the module has some, `*.spring.introspection.dart` (the
///   descriptions of the classes it uses), `*.spring.properties.dart` (the
///   binding of its `@ConfigurationProperties` classes),
///   `*.spring.proxies.dart` (its AOP proxy classes, a part of the module's
///   library), `*.spring.spel.dart` (a function per distinct compiled
///   SpEL expression, a part of the module's library),
///   `*.spring.signals.dart` (the subclasses its beans on signals are made
///   as, a part of the module's library), and
///   `*.spring.sqlite_native.dart` with `*.spring.sqlite_web.dart` (the
///   SQLite driver, for a package that lists `sqlite3` beside the data
///   starter: the module imports the second on the web and the first
///   elsewhere).
/// - A `main` annotated with `@SpringBootApplication()` (from
///   `spring_boot_dart`) gets the same for the whole package, plus
///   `springApplication` and `runApplication(args)`, and
///   `*.spring.debug.dart`: what only debug builds use (the fingerprint
///   of the generated code and `reloadApplication`, for hot reload), a
///   part the library refers to only under `!dart.vm.product` and
///   `!dart.vm.profile`, so a profile or a release build leaves it out;
///   and `*.spring.env.dart`, a part with
///   the constant map of the `--dart-define` flags it may read
///   (`String.fromEnvironment` of each property and environment variable),
///   which `springApplication` passes as `dartDefines`.
/// - A test file with `@SpringBootTest` classes gets a
///   `test/spring_gen/<name>.test.spring.dart` file with `runSpringTests()`.
/// - A Flutter app with `spring.flutter.theme.*` properties or message
///   files in `lib/resources/` gets `lib/spring_gen/theme.spring.keys.dart` and
///   `lib/spring_gen/messages.spring.keys.dart`, parts of the `@ComponentScan`
///   library's `.spring.dart` with the typed `context.theme` and
///   `context.messages`.
/// - Every source root (`lib/`, `bin/`, `test/`, `example/`) with `@Log`
///   classes gets `<root>/spring_gen/log.spring.dart`: for each class a
///   class `<Class>Log` with its logger as a constant and an extension with
///   the `log` getter of its instances, whatever scans the class.
/// - Every package with Spring code gets `lib/spring_gen/spring_metadata.json`:
///   properties, beans, profiles and hints for editors.
/// - A Flutter app with `spring.flutter.web.*` properties in
///   `lib/resources/` gets a `web_dev_config.yaml`, which sets the host,
///   port, headers and proxy of `flutter run` on the web.
///
/// Setup, in the application's package:
///
/// ```yaml
/// # pubspec.yaml
/// dependencies:
///   spring_core_dart: any
/// dev_dependencies:
///   build_runner: any
///   spring_core_dart_generator: any
/// ```
///
/// ```dart
/// // lib/src/beans.dart
/// import 'package:spring_core_dart/spring_core_dart.dart';
/// import 'package:my_app/spring_gen/src/beans.spring.dart';
///
/// // Every bean class under lib/src/ ends up in this module.
/// @ComponentScan()
/// final BeanModule appBeans = $appBeans;
/// ```
///
/// Then run `dart run build_runner build` and pass `appBeans` to the
/// application context, for example `ApplicationContext.run([appBeans])`.
///
/// Spring (Java):
///
/// ```java
/// // Spring discovers beans at runtime: ClassPathBeanDefinitionScanner
/// // reads class files, ConfigurationClassPostProcessor parses @Bean
/// // methods and reflection creates the instances.
/// var context = new AnnotationConfigApplicationContext();
/// context.scan("com.example.app");
/// context.refresh();
/// // Spring 6 AOT (BeanFactoryInitializationAotProcessor) can instead
/// // generate Java source at build time, which is what this builder
/// // always does for Dart.
/// ```
library;

import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/core/introspection/json_schemas/json_schema_classes.dart';
import 'package:spring_core_dart_generator/src/core/log/log_builder.dart';
import 'package:spring_core_dart_generator/src/core/metadata/spring_metadata_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/flutter_keys_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/web_dev_config_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader_builder.dart';
import 'package:spring_core_dart_generator/src/navigation/deep_links_builder.dart';
import 'package:spring_core_dart_generator/src/navigation/seo_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:spring_core_dart_generator/src/search/prefetch_builder.dart';
import 'package:spring_core_dart_generator/src/search/search_index_builder.dart';
import 'package:spring_core_dart_generator/src/test/test_builder.dart';

/// Creates the main builder ([SpringBuilder]), which writes the
/// `*.spring.dart` files and the files beside them; `build.yaml` names it
/// in `builder_factories`.
///
/// Two options tune it, set in the `build.yaml` of the application's
/// package. They only change how much code is generated: a bean without
/// matching advice is never wrapped at runtime either way.
///
/// - `aop_proxies` (see [ProxyMode]): `all` (the default) generates a proxy
///   class for every bean that can be implemented, `interfaces` proxies
///   only the abstract supertypes of a bean (a bean without one gets no
///   proxy), `none` no proxies at all. Any other value throws an
///   [ArgumentError].
/// - `aop_prune` (`true` by default; anything but a `bool` throws an
///   [ArgumentError]): the `@SpringBootApplication` output leaves out the
///   proxy classes of beans that no pointcut of the application can match.
///   `@ComponentScan` modules are never pruned, because any other module
///   may import them and bring aspects the build cannot see.
/// - `aop_defer` (`false` by default; anything but a `bool` throws an
///   [ArgumentError]): the `lib/` modules of a library package leave to
///   the application the proxy classes only its aspects can match, as a
///   starter's (a package with `lib/spring_auto_configuration.dart`) always
///   do. For a library whose modules a starter's auto-configuration imports
///   (`spring_boot_actuator`); the application finds them through it.
/// - `dart_defines_exclude` (a list of property name prefixes, empty by
///   default; anything but a list of strings, a blank entry or a `*`
///   wildcard throws an [ArgumentError]): the properties under them, in
///   both their forms (`spring.flutter.theme` and `SPRING_FLUTTER_THEME`),
///   are not offered to `--dart-define`. A prefix matches whole segments
///   with relaxed binding (`spring.dataSource`, `spring.data-source` and
///   `SPRING_DATASOURCE` are the same prefix).
///   `springApplication.dartDefines` is shorter; such properties are still
///   read from config files, the environment and the arguments.
/// - `dart_defines_secrets` (a list of property name prefixes, empty by
///   default, checked as `dart_defines_exclude`): in a Flutter app the
///   names that look like a secret (`SecretNames.looksSecret`) are not
///   offered to `--dart-define`, with a warning, since a define the code
///   names is compiled into the app; those under these prefixes (and the
///   public ones of the starters, `spring.flutter`, `spring.supabase.url`,
///   `spring.supabase.anon-key`) are.
///
/// ```yaml
/// targets:
///   $default:
///     builders:
///       spring_core_dart_generator:spring_core_dart:
///         options:
///           # Smaller output: only beans with an abstract supertype can
///           # be advised, through that type.
///           aop_proxies: interfaces
/// ```
///
/// Spring (Java):
///
/// ```java
/// // The closest Spring switch decides between JDK interface proxies and
/// // CGLIB class proxies for AnnotationAwareAspectJAutoProxyCreator:
/// @EnableAspectJAutoProxy(proxyTargetClass = false) // interfaces only
/// @Configuration
/// class AopConfig {}
/// ```
Builder springCoreDartBuilder(BuilderOptions options) {
  final mode = options.config['aop_proxies'] as String? ?? 'all';
  final prune = options.config['aop_prune'] ?? true;
  if (prune is! bool) {
    throw ArgumentError.value(prune, 'aop_prune', 'Expected true or false');
  }
  final defer = options.config['aop_defer'] ?? false;
  if (defer is! bool) {
    throw ArgumentError.value(defer, 'aop_defer', 'Expected true or false');
  }
  return SpringBuilder(
    generations: packageGenerations,
    pruneProxies: prune,
    deferProxies: defer,
    dartDefinesExclude: _dartDefinesExclude(
      options.config['dart_defines_exclude'],
    ),
    dartDefinesSecrets: _dartDefinesExclude(
      options.config['dart_defines_secrets'],
      name: 'dart_defines_secrets',
    ),
    proxyMode: ProxyMode.values.firstWhere(
      (m) => m.name == mode,
      orElse: () => throw ArgumentError.value(
        mode,
        'aop_proxies',
        'Expected all, interfaces or none',
      ),
    ),
  );
}

// The `dart_defines_exclude` prefixes: a list of property names, each
// trimmed and without a trailing `.` or `[` (`spring.datasource.` is
// `spring.datasource`). A blank entry or a `*` wildcard throws, rather than
// silently leaving out nothing (or everything): a prefix already covers
// every name under it.
List<String> _dartDefinesExclude(
  Object? option, {
  String name = 'dart_defines_exclude',
}) {
  if (option == null) {
    return const [];
  }
  if (option is! List) {
    throw ArgumentError.value(
      option,
      name,
      'Expected a list of property name prefixes',
    );
  }
  return [
    for (final entry in option)
      if (entry is! String)
        throw ArgumentError.value(
          entry,
          name,
          'Expected a property name prefix (a string)',
        )
      else
        _dartDefinesPrefix(entry, name),
  ];
}

String _dartDefinesPrefix(String entry, String name) {
  if (entry.contains('*')) {
    throw ArgumentError.value(
      entry,
      name,
      'Wildcards are not supported: a prefix already covers every property '
      'under it (write spring.datasource, not spring.datasource.*)',
    );
  }
  var prefix = entry.trim();
  while (prefix.endsWith('.') || prefix.endsWith('[')) {
    prefix = prefix.substring(0, prefix.length - 1).trimRight();
  }
  if (prefix.isEmpty) {
    throw ArgumentError.value(
      entry,
      name,
      'Expected a property name prefix, not a blank entry',
    );
  }
  if (!RegExp(r'^[A-Za-z0-9_.\-\[\]]+$').hasMatch(prefix)) {
    throw ArgumentError.value(
      entry,
      name,
      'Expected a property name prefix: letters, digits, _ . - [ and ]',
    );
  }
  return prefix;
}

/// Creates the main builder for the `lib/` of a package whose example
/// imports what it writes ([SpringPropertiesBuilder]); `build.yaml` names
/// it `spring_properties`. It takes the options of [springCoreDartBuilder].
Builder springPropertiesBuilder(BuilderOptions options) {
  final builder = springCoreDartBuilder(options) as SpringBuilder;
  return SpringPropertiesBuilder(
    proxyMode: builder.proxyMode,
    pruneProxies: builder.pruneProxies,
    deferProxies: builder.deferProxies,
    dartDefinesExclude: builder.dartDefinesExclude,
    generations: builder.generations,
  );
}

/// Creates the test builder ([SpringTestBuilder]), registered in
/// `build.yaml` as `spring_test`.
///
/// For every `test/<name>_test.dart` that declares `@SpringBootTest`
/// classes it writes `test/spring_gen/<name>.test.spring.dart` with a
/// `runSpringTests()` function, which the test's `main` calls to register
/// the tests of those classes. It takes no options.
Builder springTestBuilder(BuilderOptions options) => SpringTestBuilder();

/// Creates the builder of the loggers of `@Log` classes ([LogBuilder]),
/// registered in `build.yaml` as `spring_log`.
///
/// It writes `<root>/spring_gen/log.spring.dart` for each source root
/// (`lib/`, `bin/`, `test/`, `example/`) that declares `@Log` classes: for
/// each class a class `<Class>Log` whose constant is its logger, for static
/// code, and an extension with a getter of the same name for its
/// instances. The file that declares a class decides which file holds its
/// logger, so `lib/` code imports its own whatever the entry point. It
/// runs before the main builder, so the libraries that builder resolves
/// see the loggers. It takes no options.
///
/// ```dart
/// import 'package:my_app/spring_gen/log.spring.dart';
///
/// @Log()
/// class Checkout {
///   void pay() => log.info('paid'); // the logger my_app.Checkout
///   static void audit() => CheckoutLog.log.info('audited'); // the same one
/// }
/// ```
Builder springLogBuilder(BuilderOptions options) => LogBuilder();

/// Creates the builder of `web_dev_config.yaml` ([WebDevConfigBuilder]),
/// registered in `build.yaml` as `spring_flutter_web`.
///
/// It writes the Flutter web dev server's config file from the
/// `spring.flutter.web.*` properties of `lib/resources/` (read with the
/// `web` profile), so `flutter run -d chrome` serves the app on a fixed
/// port without flags. Without those properties it writes nothing, and it
/// never changes or deletes a hand-written `web_dev_config.yaml`. It takes
/// no options.
///
/// ```yaml
/// # lib/resources/application-web.yaml
/// spring:
///   flutter:
///     web:
///       port: 5050
/// ```
Builder springFlutterWebBuilder(BuilderOptions options) =>
    WebDevConfigBuilder();

/// Creates the builder of the site's pages ([SeoBuilder]), registered in
/// `build.yaml` as `spring_flutter_seo`.
///
/// For a Flutter web app with `spring.flutter.web.seo.enabled: true` it
/// writes, into `web/`, a page per route and Markdown file with its
/// `<head>` and its text for search engines, link previews and models,
/// plus `sitemap.xml`, `robots.txt`, `llms.txt` and `llms-full.txt`. It
/// takes no options.
Builder springFlutterSeoBuilder(BuilderOptions options) => SeoBuilder();

/// Creates the builder of the deep links ([DeepLinksBuilder]), registered
/// in `build.yaml` as `spring_flutter_deep_links`.
///
/// For an app with `spring.flutter.navigation.deep-links.*`
/// (`spring_boot_starter_flutter_navigation`) it writes the scheme and the
/// domains into `Info.plist`, `Runner.entitlements` and
/// `AndroidManifest.xml` between `spring:deep-links` markers, and the
/// files the domains serve (`apple-app-site-association`,
/// `assetlinks.json`). It takes no options.
///
/// ```yaml
/// # lib/resources/application.yaml
/// spring.flutter.navigation.deep-links:
///   scheme: neonbooks
///   domains: [books.example.com]
/// ```
Builder springFlutterDeepLinksBuilder(BuilderOptions options) =>
    DeepLinksBuilder();

/// Creates the builder of the page loader ([WebPageLoaderBuilder]),
/// registered in `build.yaml` as `spring_flutter_page_loader`.
///
/// For an app that depends on `spring_boot_starter_flutter` and has a
/// `web/index.html` it writes the page loader of the `splash` of the active
/// theme between `<!-- spring:loader:start -->` and
/// `<!-- spring:loader:end -->`, so the browser shows the app's look from
/// the first byte; the Flutter splash takes over without a jump. Into
/// `web/_headers` (Cloudflare Pages) it writes the headers of
/// `spring.flutter.web.headers.*` and
/// `spring.flutter.web.content-security-policy` and the cache rules of
/// `spring.web.resources.cache.cachecontrol.*`, inside the app's own rule
/// of a pattern when it has one, between `# spring:headers:start` and
/// `# spring:headers:end`. It takes no options.
///
/// ```yaml
/// # lib/resources/application.yaml
/// spring.flutter.theme:
///   splash: { title: NEON, loader: dots }
///   loaders: { dots: { kind: dots } }
/// ```
Builder springFlutterPageLoaderBuilder(BuilderOptions options) =>
    WebPageLoaderBuilder();

/// Creates the builder of the typed keys, `lib/spring_gen/theme.spring.keys.dart`
/// and `lib/spring_gen/messages.spring.keys.dart` ([FlutterKeysBuilder]),
/// registered in `build.yaml` as `spring_flutter_keys`.
///
/// For an app that depends on `spring_boot_starter_flutter` it writes the
/// typed keys of the configuration: `context.theme.colors.surface`,
/// `context.theme.spacing.m`, `context.messages.basket.total(price)`. A key
/// renamed in `lib/resources/` is then a compile error in the widgets that
/// use it. The files are parts of the `.spring.dart` of the package's
/// `@ComponentScan` library, which a widget imports. It takes no options.
///
/// ```dart
/// import 'package:my_app/spring_gen/main.spring.dart';
///
/// Padding(
///   padding: EdgeInsets.all(context.theme.spacing.m),
///   child: Text(context.messages.basket.empty),
/// );
/// ```
Builder springFlutterKeysBuilder(BuilderOptions options) =>
    FlutterKeysBuilder();

/// The builder of `lib/spring_gen/json_schemas.spring.classes.dart`: the classes
/// of the JSON Schemas of `spring.json.schemas` ([JsonSchemasBuilder]).
Builder springJsonSchemasBuilder(BuilderOptions options) =>
    JsonSchemasBuilder();

/// Creates the builder of `lib/spring_gen/spring_metadata.json`
/// ([SpringMetadataBuilder]), registered in `build.yaml` as
/// `spring_metadata`.
///
/// For a package with Spring code it writes the configuration properties
/// (`@ConfigurationProperties` classes with their `///` descriptions and
/// literal defaults), the beans (with types, conditions, injection points
/// and the members SpEL can reach), the profiles, value hints (enum
/// constants, `@Range`, `@WarnValues` and `@PropertyValues`) and, for
/// `spring_boot_starter_flutter`, the theme schema. The language server reads the file, and `tool/spring_schema.dart` makes a
/// JSON Schema for `application.yml` from it. It takes no options.
///
/// ```json
/// {
///   "version": 1,
///   "package": "my_app",
///   "properties": [{"name": "api.host", "type": "String"}]
/// }
/// ```
Builder springMetadataBuilder(BuilderOptions options) =>
    SpringMetadataBuilder(generations: packageGenerations);

/// Creates the builder of the search index ([SearchIndexBuilder]),
/// registered in `build.yaml` as `spring_search_index`: a file per language
/// of `spring.search.markdown` in `lib/resources/spring_gen/search/`. It
/// takes no options.
Builder springSearchIndexBuilder(BuilderOptions options) =>
    SearchIndexBuilder();

/// Creates the builder of `spring.resources.prefetch` ([PrefetchBuilder]),
/// registered in `build.yaml` as `spring_prefetch`: the files of its
/// locations in one file, `lib/resources/spring_gen/prefetch/
/// resources.json`. It takes no options.
Builder springPrefetchBuilder(BuilderOptions options) => PrefetchBuilder();
