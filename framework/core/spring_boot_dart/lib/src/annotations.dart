import 'package:spring_core_dart/spring_core_dart.dart';

// Moved to spring_core_dart so its own settings can be described the same
// way; still available from this library.
export 'package:spring_core_dart/spring_core_dart.dart'
    show ConfigurationProperties, Name, PropertyValues, Range, WarnValues;

/// Marks the `main` function of an application, so that the generator
/// writes everything needed to start it.
///
/// This is the one annotation every application has. When
/// `dart run build_runner build` sees it, `spring_core_dart_generator`
/// scans the whole package (`lib/` and the directory of `main`) for beans
/// and writes `main.spring.dart` next to `main`. That file holds the bean
/// definitions, the files of `lib/resources/`, the auto-configuration of
/// every dependency that is a starter, and the functions that start the
/// application: `runApplication(args)`, `runApplicationAsync(args)` (which
/// waits for the runners and reads Flutter assets), and the hot reload
/// helpers. No `@ComponentScan` and no list of modules is needed.
///
/// ```dart
/// // bin/main.dart (lib/main.dart in Flutter)
/// import 'package:spring_boot_dart/spring_boot_dart.dart';
///
/// import 'spring_gen/main.spring.dart'; // generated
///
/// @SpringBootApplication()
/// void main(List<String> args) => runApplication(args);
/// ```
///
/// Spring (Java):
/// ```java
/// @SpringBootApplication
/// public class App {
///   public static void main(String[] args) {
///     SpringApplication.run(App.class, args);
///   }
/// }
/// ```
///
/// [exclude] and [excludeName] switch off auto-configuration that a
/// starter would add, for example to replace it completely. The property
/// `spring.autoconfigure.exclude` (a comma list or a YAML list) adds more
/// names without a rebuild. An excluded auto-configuration is removed
/// before its conditions are checked.
class SpringBootApplication {
  /// Marks `main`; both lists are empty by default.
  const SpringBootApplication({
    this.exclude = const [],
    this.excludeName = const [],
  });

  /// `@AutoConfiguration` classes whose beans are not registered, such as
  /// `[CacheAutoConfiguration]`. A type that is not an auto-configuration
  /// class fails the start.
  final List<Type> exclude;

  /// Auto-configuration to leave out, by name: the name of an
  /// `@AutoConfiguration` class (`'CacheAutoConfiguration'`), or of a
  /// whole module (`'springBootStarterCacheAutoConfiguration'`), which
  /// removes everything the starter adds. Unknown names are ignored, so a
  /// name can stay after the starter is removed.
  final List<String> excludeName;
}

/// The value a constructor parameter of a `@ConfigurationProperties` class
/// takes when its property is not set.
///
/// It is written as a property value would be, so it is converted the
/// same way: `@DefaultValue('10s')` for a `Duration`. `${...}`
/// placeholders in it are resolved from the environment first
/// (`@DefaultValue(r'${shop.timeout:10s}')`), unresolvable ones kept as
/// they are, as in a property value. Use a `String` for
/// a single value and a `List<String>` for a collection. Without an
/// argument it gives an empty collection, or a nested object created with
/// its own defaults rather than `null`. A Dart default value
/// (`{this.port = 8080}`) does the same for values that can be `const`.
///
/// ```dart
/// @ConfigurationProperties('app')
/// class AppProperties {
///   AppProperties(
///     @DefaultValue('8080') this.port,
///     @DefaultValue(['a', 'b']) this.hosts,
///     @DefaultValue() this.pool,
///   );
///   final int port;
///   final List<String> hosts;
///   final Pool pool;
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// public record AppProperties(@DefaultValue("8080") int port,
///     @DefaultValue({"a", "b"}) List<String> hosts,
///     @DefaultValue Pool pool) {}
/// ```
class DefaultValue {
  /// A default of [value]: a `String`, a `List<String>`, or nothing for an
  /// empty collection or a nested object with its own defaults.
  const DefaultValue([this.value = const <String>[]]);

  /// The default as written: a `String` or a `List<String>`, converted to
  /// the parameter's type like a property value.
  final Object value;
}

/// Marks a class of a library (a "starter") whose `@Bean` methods give
/// applications default beans, unless an application declares its own.
///
/// A library that wants to add beans to every application using it (a
/// cache, an HTTP client, a log setup) writes them as `@Bean` methods of
/// an `@AutoConfiguration` class, usually guarded by conditions such as
/// `@ConditionalOnMissingBean()`. Its module is registered after the
/// application's own beans, so the application can replace any of them
/// by declaring its own bean. Applications themselves use
/// `@Configuration()`.
///
/// Its `@Bean` methods are not intercepted (`proxyBeanMethods: false`):
/// a method that needs another bean takes it as a parameter rather than
/// calling the other method.
///
/// ```dart
/// // lib/src/cache.dart of the starter `neon_cache`
/// @AutoConfiguration()
/// class CacheAutoConfiguration {
///   @Bean()
///   @ConditionalOnMissingBean() // the application's own Cache wins
///   Cache cache(@Value(r'${neon.cache.size:100}') int size) =>
///       InMemoryCache(size);
/// }
/// ```
///
/// The module that holds the class is marked with
/// [AutoConfigurationModule].
///
/// Spring (Java):
/// ```java
/// @AutoConfiguration
/// public class CacheAutoConfiguration {
///   @Bean @ConditionalOnMissingBean
///   Cache cache(@Value("${neon.cache.size:100}") int size) {
///     return new InMemoryCache(size);
///   }
/// }
/// ```
class AutoConfiguration extends Configuration {
  /// Marks an auto-configuration class; [name] sets its bean name instead
  /// of the one derived from the class.
  const AutoConfiguration([String? name])
    : super(name: name, proxyBeanMethods: false);
}

/// Marks the module of beans a library (a "starter") adds to every
/// application that depends on it.
///
/// This is what makes a starter work without any code in the
/// application: adding the package to `pubspec.yaml` and rebuilding is
/// enough. The annotation goes on a public top-level `BeanModule` variable
/// in the library's `lib/spring_auto_configuration.dart` (the file name is
/// fixed). When an application with `@SpringBootApplication()` is built,
/// the generator walks every package it depends on, directly or not,
/// finds these modules and passes them to the generated
/// `springApplication`. They are registered after the application's own
/// beans.
///
/// ```dart
/// // lib/spring_auto_configuration.dart of package `neon_cache`
/// import 'package:spring_boot_dart/spring_boot_dart.dart';
/// import 'spring_gen/src/cache.spring.dart';
///
/// @AutoConfigurationModule(requires: '^0.4.0')
/// final BeanModule neonCacheAutoConfiguration = $neonCacheBeans;
/// ```
///
/// When starters depend on each other's beans, [order], [before] and
/// [after] set the order in which their modules are registered. The
/// modules are sorted by [order], then by name, then [before] and [after]
/// move them; a cycle among those fails the start. A module is named after
/// its `BeanModule` (by convention the variable name); an
/// `@AutoConfiguration` class inside it can be named too.
///
/// [requires] is the range of `spring_boot_dart` versions the starter
/// works with, in pub syntax (`^0.4.0`, `'>=0.4.0 <0.6.0'`). The generator
/// checks it against the version in use and stops the build with an
/// explanation when they do not match: the job Spring Boot's BOM and
/// Spring Cloud's compatibility verifier do in Java.
///
/// [build] lets the application's configuration decide, when the
/// generator runs, whether the module is in the application at all: a
/// module left out is no code in the build, as if the starter had none.
/// For a feature only developers use (a debug panel), so a release does
/// not ship it.
///
/// [platform] keeps the module to where its code works: a module of
/// [ModulePlatform.native] (a web server, isolates) is compiled away in a
/// browser build with everything only it reaches, one of
/// [ModulePlatform.web] in every other build, and one of
/// [ModulePlatform.server] (what must never ship in an app, as an API that
/// needs a secret key) in a browser build and in a Flutter app.
///
/// Spring (Java): the `META-INF/spring/...AutoConfiguration.imports` file
/// of a starter, plus `@AutoConfigureOrder` and
/// `@AutoConfiguration(before = ..., after = ...)`. Spring Boot reads the
/// file from the class path at startup; here the generator reads it at
/// build time, so a new starter needs a rebuild.
class AutoConfigurationModule {
  /// Marks the module variable; by default it has order `0`, no
  /// constraints and no version check.
  const AutoConfigurationModule({
    this.order = 0,
    this.requires,
    this.before = const [],
    this.after = const [],
    this.build,
    this.platform,
    this.factories = const [],
  });

  /// The position among the auto-configuration modules, lower first;
  /// `0` by default. [before] and [after] are applied afterwards. Spring
  /// Boot's `@AutoConfigureOrder`.
  final int order;

  /// Modules, or `@AutoConfiguration` classes by their short name, that
  /// must be registered after this one, so their conditions see its beans.
  /// Unknown names are ignored.
  final List<String> before;

  /// Modules, or `@AutoConfiguration` classes by their short name, that
  /// must be registered before this one, so its conditions see their
  /// beans: `['springBootAutoConfiguration']`. Unknown names are ignored.
  final List<String> after;

  /// The `spring_boot_dart` versions this starter works with, as a pub
  /// version range; `null` (the default) accepts any version.
  final String? requires;

  /// Whether the build puts the module into the application, by a property
  /// of its configuration; `null` (the default): always.
  final AutoConfigurationBuild? build;

  /// Where the module's code works; `null` (the default): everywhere. On
  /// another platform the compiler drops the module and all only it
  /// reaches, so a browser build carries no server code and a server no
  /// browser code. A program that runs it on the other platform on purpose
  /// (server code checked as minified JavaScript under Node) is compiled
  /// with `-DSPRING_ALL_PLATFORMS=true`, which keeps every module.
  final ModulePlatform? platform;

  /// What the starter adds to an application before its beans exist:
  /// constant objects the application finds by their type with
  /// `SpringApplication.factories.load<T>()` (and the `springFactories`
  /// bean), in the order of the modules. Empty by default.
  ///
  /// For what must work while the environment is prepared or a splash
  /// shows: a bean cannot, since no bean exists yet. Each is a constant: a
  /// `const` constructor call with literal arguments, a top-level `const`
  /// variable or a `static const` field.
  ///
  /// ```dart
  /// @AutoConfigurationModule(factories: [OceanThemeDesign()])
  /// final BeanModule oceanAutoConfiguration = $oceanBeans;
  /// ```
  ///
  /// Spring (Java): the entries of a starter's `META-INF/spring.factories`,
  /// which `SpringFactoriesLoader.loadFactories(type, classLoader)` finds
  /// on the class path. Here the generator copies them into the generated
  /// application.
  final List<Object> factories;
}

/// The platforms an [AutoConfigurationModule] can be kept to.
///
/// The generated application lists such a module under a constant the
/// compiler knows (`dart.library.io`, `dart.library.js_interop`,
/// `dart.library.ui`), so the other platform's build has none of its code.
enum ModulePlatform {
  /// Where `dart:io` exists: the Dart VM, an AOT executable, a Flutter app
  /// on a phone or a desktop. Not a browser.
  native,

  /// A browser, compiled to JavaScript or WebAssembly.
  web,

  /// A server: the Dart VM or an AOT executable (`dart compile exe`), where
  /// `dart:io` exists and Flutter's `dart:ui` does not. Never a Flutter app
  /// on a phone or a desktop, never a browser.
  ///
  /// For code that must not ship in an app at all, since anyone can read
  /// what an app carries: an API that needs a secret key, as the admin API
  /// of Supabase Auth with the project's service-role key. A Flutter app
  /// compiles such a module away with everything only it reaches, so its
  /// binary holds no line of that code.
  server,
}

/// When the generator puts an [AutoConfigurationModule] into the
/// application: by [property] of the application's configuration
/// (`application.yml` and `application.properties` without a profile),
/// read when `build_runner` runs.
///
/// - `true`: in every build;
/// - `false`: in none, so the module is no code at all;
/// - not set: [whenMissing].
///
/// [AutoConfigurationBuild.named] decides by a list instead: the module
/// is in the build when the list names it or holds `*`.
///
/// With [anyProfile] every profile's configuration counts too (a profile's
/// file, a document with `spring.config.activate.on-profile`): the module
/// is in the build when one of them turns it on, and a condition on the
/// same property decides when the application starts. For a choice each
/// profile makes for itself, as the registry of the locks of `@Scheduled`
/// (`memory` in a debug profile, `jdbc` without one).
///
/// A feature that only works inside another one lists that one's switch
/// in [parents]: the module is in a build only as far as its own switch
/// and every parent's let it in (the narrowest of them wins), so a tab of
/// the debug panel leaves with the panel even when its own switch is not
/// set.
///
/// ```dart
/// @AutoConfigurationModule(
///   build: AutoConfigurationBuild('spring.flutter.debug.enabled'),
/// )
/// final BeanModule debugAutoConfiguration = BeanModule(...);
///
/// @AutoConfigurationModule(
///   build: AutoConfigurationBuild(
///     'spring.flutter.debug.flutter-tools.enabled',
///     parents: [AutoConfigurationBuild('spring.flutter.debug.enabled')],
///   ),
/// )
/// final BeanModule flutterToolsAutoConfiguration = BeanModule(...);
/// ```
///
/// Spring has no counterpart: Spring decides at run time
/// (`@ConditionalOnProperty`), and the class path is what the build left
/// in.
class AutoConfigurationBuild {
  /// The module by [property]; [whenMissing] when it is not set; and
  /// only as far as each of [parents] lets it in.
  const AutoConfigurationBuild(
    this.property, {
    this.whenMissing = BuildInclusion.debugOnly,
    this.parents = const [],
    this.anyProfile = false,
  }) : name = null;

  /// The module by the list [property]: in every build when the list
  /// names [name] or holds `*`, in none when it is set without either,
  /// [whenMissing] when it is not set (so [whenMissing] says whether the
  /// list's default names it); and only as far as each of [parents] lets
  /// it in.
  ///
  /// ```dart
  /// // In the build when spring.flutter.debug.console.segments names it.
  /// AutoConfigurationBuild.named(
  ///   'spring.flutter.debug.console.segments',
  ///   'isolates',
  ///   whenMissing: BuildInclusion.never,
  /// )
  /// ```
  const AutoConfigurationBuild.named(
    this.property,
    String this.name, {
    required this.whenMissing,
    this.parents = const [],
    this.anyProfile = false,
  });

  /// The property that decides (`spring.flutter.debug.enabled`).
  final String property;

  /// For a list [property]: the item that puts the module in; `null`: the
  /// property is `true` or `false`.
  final String? name;

  /// What the build does when the configuration does not set [property].
  final BuildInclusion whenMissing;

  /// The switches of the features the module works inside: each must let
  /// it in too.
  final List<AutoConfigurationBuild> parents;

  /// Whether every profile's configuration decides too, not only the one
  /// without a profile: `true` puts the module in the build when a
  /// profile's file or document turns it on (names it, for a list), so the
  /// module's beans must check [property] themselves when the application
  /// starts. `false` (the default): a profile alone does not, and the build
  /// warns about it.
  final bool anyProfile;
}

/// Where an [AutoConfigurationBuild] module goes when its property is not
/// set.
enum BuildInclusion {
  /// In every build.
  always,

  /// In debug builds only: a profile or release build compiles it away
  /// (`dart.vm.profile`, `dart.vm.product`), so it ships none of its code
  /// and a profile measures the app without it.
  debugOnly,

  /// In no build.
  never,
}

/// The unit of a `Duration` property written as a plain number.
///
/// A `Duration` property can be written with a unit (`30s`, `5m`) or in
/// ISO-8601 (`PT30S`). A plain number such as `60` is read as
/// milliseconds unless the field carries this annotation, which makes
/// properties that are naturally in seconds or minutes easy to write.
/// Values with a unit or in ISO-8601 are not affected.
///
/// ```dart
/// @ConfigurationProperties('app')
/// class AppProperties {
///   @DurationUnit(ChronoUnit.seconds)
///   Duration timeout = const Duration(seconds: 30); // app.timeout=60 → 60 s
/// }
/// ```
///
/// Spring (Java):
/// `@DurationUnit(ChronoUnit.SECONDS) private Duration timeout;`
class DurationUnit {
  /// Plain numbers of the field are read in [value].
  const DurationUnit(this.value);

  /// The unit a plain number is read in.
  final ChronoUnit value;
}

/// Marks a string property whose value is bound as written, without
/// resolving `${...}` placeholders.
///
/// For text that has placeholders of its own, such as a log pattern
/// (`%d ${PID:-?} %m`), which the receiver resolves itself.
///
/// ```dart
/// @ConfigurationProperties('app')
/// class AppProperties {
///   @RawValue()
///   String? template; // app.template=Hello ${name:-you} stays as written
/// }
/// ```
class RawValue {
  /// Marks a field.
  const RawValue();
}

/// The unit of a `DataSize` property written as a plain number.
///
/// A `DataSize` property can be written with a unit (`10MB`, `512KB`). A
/// plain number such as `4` is read as bytes unless the field carries this
/// annotation. Values with a unit are not affected.
///
/// ```dart
/// @ConfigurationProperties('app')
/// class AppProperties {
///   @DataSizeUnit(DataUnit.megabytes)
///   DataSize bufferSize = DataSize.ofMegabytes(2); // app.buffer-size=4 → 4 MB
/// }
/// ```
///
/// Spring (Java):
/// `@DataSizeUnit(DataUnit.MEGABYTES) private DataSize bufferSize;`
class DataSizeUnit {
  /// Plain numbers of the field are read in [value].
  const DataSizeUnit(this.value);

  /// The unit a plain number is read in.
  final DataUnit value;
}
