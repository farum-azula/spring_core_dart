import 'package:spring_boot_dart/spring_boot_dart.dart';

/// An API key property a module reads: its [property] name, its [value]
/// (`null` when not set) and what whoever has a client application that
/// holds it can do with it ([consequence]).
final class AiApiKey {
  /// The key [property] set to [value].
  const AiApiKey(this.property, this.value, {required this.consequence});

  /// The property's name, such as `spring.ai.anthropic.api-key`.
  final String property;

  /// The key; `null` or blank when not set.
  final String? value;

  /// What whoever has the application can do with the key.
  final String consequence;

  /// Whether the key is set.
  bool get isSet => value?.trim().isNotEmpty ?? false;
}

/// Tells the start-up check (the bean `aiApiKeyStartup`) about the API key
/// properties of a module: each provider's module declares one, so the
/// warning of a key comes with the module that reads it and is in no
/// other build.
///
/// A module of the application's own, with a key of its own provider:
///
/// ```dart
/// @ConfigurationProperties('weather.ai')
/// class WeatherAiProperties {
///   String? apiKey;
/// }
///
/// @Configuration()
/// class WeatherAiConfiguration {
///   @Bean()
///   AiApiKeyContributor weatherAiApiKeys(WeatherAiProperties properties) =>
///       AiApiKeyContributor.of([
///         AiApiKey(
///           'weather.ai.api-key',
///           properties.apiKey,
///           consequence:
///               'whoever has the app can call the weather model on your '
///               'account and spend its quota',
///         ),
///       ]);
/// }
/// ```
///
/// Spring AI (Java): no counterpart; Spring AI runs on servers.
abstract interface class AiApiKeyContributor {
  /// The contributor of [keys].
  const factory AiApiKeyContributor.of(Iterable<AiApiKey> keys) =
      _FixedContributor;

  /// The module's key properties.
  Iterable<AiApiKey> apiKeys();
}

final class _FixedContributor implements AiApiKeyContributor {
  const _FixedContributor(this._keys);

  final Iterable<AiApiKey> _keys;

  @override
  Iterable<AiApiKey> apiKeys() => _keys;
}

/// What the starter says once, when a client application (Flutter) starts
/// with AI keys in it (the bean `aiApiKeyStartup`).
///
/// Each key property that is set is warned about, once, saying what
/// whoever has the app can do with it: a key in a client application can
/// be read out of it. The keys are those of the modules' contributors and
/// any other property under `spring.ai` whose name ends in `api-key` (a
/// key of a module that is not in the build still ships in the
/// configuration). Nothing is refused: an admin app or an internal tool
/// may hold its own key; an app for everyone calls its own server, which
/// holds the key.
///
/// On a server nothing is checked.
///
/// Spring AI (Java): no counterpart; Spring AI runs on servers.
final class AiApiKeyStartup {
  /// Checks the keys of [contributors] and the key properties of
  /// [environment]; [isClientApplication] is whether the code runs in a
  /// client application (Flutter) rather than on a server.
  AiApiKeyStartup(
    Iterable<AiApiKeyContributor> contributors, {
    PropertyResolver? environment,
    bool isClientApplication = const bool.fromEnvironment('dart.library.ui'),
    SpringLog log = const SpringLog('spring.ai'),
  }) {
    if (!isClientApplication) {
      return;
    }
    final described = <String>{};
    for (final contributor in contributors) {
      for (final key in contributor.apiKeys()) {
        if (described.add(_canonical(key.property)) && key.isSet) {
          _warn(key.property, key.consequence, log);
        }
      }
    }
    if (environment is! ConfigurableEnvironment) {
      return;
    }
    for (final source in environment.propertySources) {
      if (source is! EnumerablePropertySource<Object>) {
        continue;
      }
      for (final name in source.propertyNames) {
        final canonical = _canonical(name);
        if (!canonical.startsWith('springai') ||
            !canonical.endsWith('apikey') ||
            !described.add(canonical)) {
          continue;
        }
        if (environment.getProperty(name)?.trim().isNotEmpty ?? false) {
          _warn(name, _otherKey, log);
        }
      }
    }
  }

  static const _otherKey =
      'whoever has the app has this key and can call its AI service on '
      'your account, billed to you';

  /// What was warned about, for tests and the actuator.
  final List<String> warnings = [];

  void _warn(String property, String consequence, SpringLog log) {
    final warning = '$property ships in this application: $consequence';
    warnings.add(warning);
    log.warning(warning);
  }

  // A property's name in one form whatever way it is written
  // (`spring.ai.openai.api-key`, `SPRING_AI_OPENAI_API_KEY`).
  static String _canonical(String name) =>
      name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
}
