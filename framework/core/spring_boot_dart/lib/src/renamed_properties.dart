// Rows of Markdown tables in documentation cannot wrap.
// ignore_for_file: lines_longer_than_80_chars
import 'package:spring_boot_dart/src/environment_post_processor.dart';
import 'package:spring_boot_dart/src/spring_application.dart';
import 'package:spring_core_dart/spring_core_dart.dart';

/// Stops the start when a property still has the name Spring Boot gives it
/// and this project has renamed.
///
/// Some of Spring Boot's property names carry Java history that means
/// nothing in Dart (servlet, Jackson, Spring Cloud, Logback, Flyway), so
/// the properties are named after what they configure instead. An old name
/// that is silently ignored does harm: a forgotten
/// `server.servlet.session.*` would leave the sessions on their defaults.
/// [SpringApplication] always runs this post-processor, after the config
/// files are read, so applications and starters never create or register
/// it. Every key under an old prefix, in any property source (a config
/// file, the command line, `--dart-define`, an environment variable in its
/// relaxed form such as `SPRING_JACKSON_TIME_ZONE`), makes the start fail
/// with a [RenamedPropertiesException], which the failure report explains:
///
/// ```text
/// Description:
///
/// These properties have been renamed:
///
///   - SPRING_JACKSON_TIMEZONE is now SPRING_JSON_TIMEZONE
///   - spring.jackson.default-property-inclusion is now
///     spring.json.default-property-inclusion
/// ```
///
/// The tables of the renames are [renamed] (whole prefixes) and
/// [renamedKeys] (single keys, also those Spring Boot itself removed or
/// deprecated in favour of another), the only places that list them; they
/// also hold the keys of starters this package does not depend on. A new
/// name that merely looks like an old one (`spring.json.*`,
/// `server.session.*`, `management.endpoint.health.probes.enabled`) is not
/// reported.
///
/// Spring (Java): `spring-boot-properties-migrator`
/// (`PropertiesMigrationListener`), which only logs a warning and keeps
/// reading the old name; here the start fails.
final class RenamedPropertiesEnvironmentPostProcessor
    implements EnvironmentPostProcessor, Ordered {
  /// The post-processor; it has no settings.
  const RenamedPropertiesEnvironmentPostProcessor();

  /// The renamed properties: the old prefix (Spring Boot's name) and the
  /// prefix that replaces it. A key is renamed when it is below the old
  /// prefix at any depth; the rest of the key stays as it is.
  ///
  /// | Spring Boot | Here |
  /// |---|---|
  /// | `spring.jackson` | `spring.json` |
  /// | `spring.servlet.multipart` | `spring.web.multipart` |
  /// | `server.servlet` | `server` |
  /// | `logging.logback.rollingpolicy` | `logging.file.rolling-policy` |
  /// | `spring.flyway` | `spring.sql.migration` |
  static const Map<String, String> renamed = {
    'spring.jackson': 'spring.json',
    'spring.servlet.multipart': 'spring.web.multipart',
    'server.servlet': 'server',
    'logging.logback.rollingpolicy': 'logging.file.rolling-policy',
    'spring.flyway': 'spring.sql.migration',
  };

  /// The renamed single keys: the old key and the key that replaces it.
  /// A key is renamed when it has the old key's shape, a `*` standing for
  /// any one element (an endpoint id, kept in the new key), or is below it
  /// (an item of a list, `trusted-proxies[0]`):
  /// `management.endpoint.*.enabled` covers
  /// `management.endpoint.health.enabled`, not
  /// `management.endpoint.health.probes.enabled`. Spring Boot 4.2 still
  /// reads some of its own renamed keys, deprecated; this project has no
  /// deprecations, so the old key stops the start.
  ///
  /// | Spring Boot | Here |
  /// |---|---|
  /// | `server.forward-headers-strategy` (Boot 4.2: deprecated) | `server.request.header.forwarded.strategy` |
  /// | `server.forward-headers.trusted-proxies` (this project's own) | `server.request.header.forwarded.trusted-proxies` |
  /// | `management.endpoints.enabled-by-default` (Boot 3.4: `access.default`) | `management.endpoints.access.default` |
  /// | `management.endpoint.<id>.enabled` (Boot 3.4: `<id>.access`) | `management.endpoint.<id>.access` |
  /// | `logging.file.max-size` (removed from Spring Boot) | `logging.file.rolling-policy.max-file-size` |
  /// | `logging.file.max-history` | `logging.file.rolling-policy.max-history` |
  /// | `logging.file.total-size-cap` | `logging.file.rolling-policy.total-size-cap` |
  /// | `logging.file.clean-history-on-start` | `logging.file.rolling-policy.clean-history-on-start` |
  ///
  /// The actuator's keys take other values: `true` is `unrestricted`,
  /// `false` is `none`.
  static const Map<String, String> renamedKeys = {
    'server.forward-headers-strategy':
        'server.request.header.forwarded.strategy',
    'server.forward-headers.trusted-proxies':
        'server.request.header.forwarded.trusted-proxies',
    'management.endpoints.enabled-by-default':
        'management.endpoints.access.default',
    'management.endpoint.*.enabled': 'management.endpoint.*.access',
    'logging.file.max-size': 'logging.file.rolling-policy.max-file-size',
    'logging.file.max-history': 'logging.file.rolling-policy.max-history',
    'logging.file.total-size-cap': 'logging.file.rolling-policy.total-size-cap',
    'logging.file.clean-history-on-start':
        'logging.file.rolling-policy.clean-history-on-start',
  };

  @override
  int get order => EnvironmentPostProcessor.configDataOrder + 10;

  @override
  void postProcessEnvironment(
    ConfigurableEnvironment environment,
    SpringApplication application,
  ) {
    final found = findRenamedProperties(environment.propertySources);
    if (found.isNotEmpty) {
      throw RenamedPropertiesException(found);
    }
  }

  /// The keys of [sources] that are under an old prefix of [renamed], or
  /// have the shape of (or are below) an old key of [renamedKeys], each as
  /// written in its source, with the key it is now (in the same style: an
  /// environment variable stays an environment variable). Sorted by the
  /// old key.
  ///
  /// ```dart
  /// findRenamedProperties(environment.propertySources);
  /// // {'spring.jackson.time-zone': 'spring.json.time-zone'}
  /// ```
  static Map<String, String> findRenamedProperties(
    Iterable<AbstractPropertySource<Object>> sources,
  ) {
    final prefixes = [
      for (final MapEntry(:key, :value) in renamed.entries)
        (old: key, name: ConfigurationPropertyName.of(key), current: value),
    ];
    final keyRenames = [
      for (final MapEntry(:key, :value) in renamedKeys.entries)
        (old: key.split('.'), current: value.split('.')),
    ];
    final found = <String, String>{};
    for (final source in sources) {
      if (source is! EnumerablePropertySource<Object>) {
        continue;
      }
      final names = ConfigurationPropertySources.propertyNames(source);
      for (final MapEntry(key: name, value: keys) in names.entries) {
        for (final rename in keyRenames) {
          final current = _renamedKey(name, rename.old, rename.current);
          if (current == null) {
            continue;
          }
          for (final key in keys) {
            found[key] ??= key.contains('.')
                ? current
                : _variable(current).replaceAllMapped(
                    RegExp(r'\[([^\]]*)\]'),
                    (index) => '_${index[1]}_',
                  );
          }
        }
        for (final prefix in prefixes) {
          if (!prefix.name.isAncestorOf(name)) {
            continue;
          }
          for (final key in keys) {
            found[key] ??= _rename(
              key,
              name,
              prefix.old,
              prefix.name,
              prefix.current,
            );
          }
        }
      }
    }
    return Map.fromEntries(
      found.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  // The new spelling of [key] (which [name] reads as a property below
  // [old]): the prefix replaced as it is written, in a canonical key or in
  // an environment variable; else the canonical spelling.
  static String _rename(
    String key,
    ConfigurationPropertyName name,
    String old,
    ConfigurationPropertyName oldName,
    String current,
  ) {
    if (key == old) {
      return current;
    }
    if (!key.contains('.') && key.toUpperCase() == _variable(old)) {
      return _variable(current);
    }
    if (key.startsWith(old) && key.length > old.length) {
      final next = key[old.length];
      if (next == '.' || next == '[') {
        return '$current${key.substring(old.length)}';
      }
    }
    final oldVariable = _variable(old);
    if (!key.contains('.') && key.toUpperCase().startsWith('${oldVariable}_')) {
      return '${_variable(current)}${key.substring(oldVariable.length)}';
    }
    final rest = StringBuffer(current);
    for (var i = oldName.numberOfElements; i < name.numberOfElements; i++) {
      final element = name.getElement(i);
      rest.write(name.isIndexed(i) ? '[$element]' : '.$element');
    }
    return '$rest';
  }

  // The key [name] is now, when it has the shape of [old] (`*` for any one
  // element) or is below it: [current] with the elements of the `*`s
  // filled in, and the rest of [name] after it.
  static String? _renamedKey(
    ConfigurationPropertyName name,
    List<String> old,
    List<String> current,
  ) {
    if (name.numberOfElements < old.length) {
      return null;
    }
    final wildcards = <String>[];
    for (var i = 0; i < old.length; i++) {
      if (old[i] == '*') {
        if (name.isIndexed(i)) {
          return null;
        }
        wildcards.add(
          name.getElement(i, form: ConfigurationPropertyNameForm.dashed),
        );
      } else if (name.getElement(
            i,
            form: ConfigurationPropertyNameForm.uniform,
          ) !=
          old[i].replaceAll('-', '')) {
        return null;
      }
    }
    var next = 0;
    final renamed = StringBuffer(
      [
        for (final element in current)
          if (element == '*') wildcards[next++] else element,
      ].join('.'),
    );
    for (var i = old.length; i < name.numberOfElements; i++) {
      final element = name.getElement(i);
      renamed.write(name.isIndexed(i) ? '[$element]' : '.$element');
    }
    return '$renamed';
  }

  // `logging.file.rolling-policy` as an environment variable prefix:
  // `LOGGING_FILE_ROLLINGPOLICY`.
  static String _variable(String prefix) => prefix
      .split('.')
      .map((element) => element.replaceAll('-', ''))
      .join('_')
      .toUpperCase();
}

/// The start failed because properties still have a name that was renamed
/// (see [RenamedPropertiesEnvironmentPostProcessor.renamed]).
///
/// `SpringApplication` explains it in the `APPLICATION FAILED TO START`
/// report, one line per key.
final class RenamedPropertiesException implements Exception {
  /// An error for [properties], each old key with the key it is now.
  RenamedPropertiesException(Map<String, String> properties)
    : properties = Map.unmodifiable(properties);

  /// The old keys as the sources spell them, each with its new name.
  final Map<String, String> properties;

  /// The lines of the report: `<old> is now <new>`, one per key.
  String get description => [
    for (final MapEntry(:key, :value) in properties.entries)
      '  - $key is now $value',
  ].join('\n');

  @override
  String toString() =>
      'RenamedPropertiesException: the properties below were renamed:\n'
      '$description';
}
