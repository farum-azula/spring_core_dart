import 'package:build/build.dart' hide Resource;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';

/// The configuration files of an application as its start reads them: with
/// the profiles they activate themselves, or with one [profile] given from
/// outside, as `--spring.profiles.active=prod` or an environment variable
/// gives it (which replaces the one the files activate).
///
/// A build cannot read what a start does: the environment, and the profiles
/// active together (a Flutter app has its platform's and its mode's). What
/// a reading does not define itself is therefore unknown ([known]), not
/// missing.
///
/// ```dart
/// for (final reading in ConfigReading.all(documents)) {
///   for (final module in reading.find('spring.ffi.modules.*')) {
///     module['location']; // the text the files give, `${...}` included
///   }
/// }
/// ```
final class ConfigReading {
  ConfigReading._(this.profile, this._environment);

  /// The readings of the configuration [documents]: the one without a
  /// [profile], then one with each they name ([ConfigDocuments.profiles]).
  /// A reading that fails is left out: the start, and the build keys, report
  /// why.
  static List<ConfigReading> all(ConfigDocuments documents) {
    final config = StaticBuildConfig(documents.files, const {});
    ConfigReading? read(String? profile) {
      try {
        final environment = BuildConfigReading(
          documents.files,
          const {},
          config,
          profiles: const [],
          activeProfile: profile,
        ).read();
        return ConfigReading._(profile, environment);
      } on BuildConfigException catch (error) {
        log.fine('The configuration (${profile ?? 'no profile'}): $error');
        return null;
      }
    }

    return [
      ?read(null),
      for (final profile in documents.profiles) ?read(profile),
    ];
  }

  /// The profile given from outside; `null` without one.
  final String? profile;

  final StandardEnvironment _environment;

  // The files read, the first one winning; without the source that finds a
  // property by any spelling, which is over these.
  late final List<EnumerablePropertySource<Object>> _sources = [
    for (final source in _environment.propertySources)
      if (source is EnumerablePropertySource<Object> &&
          source is! ConfigurationPropertySourcesPropertySource)
        source,
  ];

  /// The text of the property [name] as the files give it, any `${...}`
  /// included; `null` when they do not.
  String? property(String name) =>
      ConfigNode._(ConfigurationPropertyName.adapt(name, '.'), _sources).text;

  /// The properties of the [pattern] (`spring.ffi.modules.*`,
  /// `spring.ai.a2ui.catalogs[*]`) with a value here or below: `*` is every
  /// key of a map, `[*]` every item of a list. As the binder reads them, a
  /// map has the keys of every file, a list the items of the first file
  /// that has the list.
  List<ConfigNode> find(String pattern) {
    var found = [ConfigNode._(ConfigurationPropertyName.empty, _sources)];
    for (final element in pattern.replaceAll('[*]', '.[*]').split('.')) {
      found = [
        for (final node in found)
          ...switch (element) {
            '*' => node._keys,
            '[*]' => node._items,
            _ => [ConfigNode._(node._name.append(element), node._sources)],
          },
      ];
    }
    return found;
  }

  /// [text] with its placeholders replaced by what the files read define;
  /// `null` when one is not defined there, even one with a default: it is
  /// written for the environment, or for a profile active beside this one,
  /// to say something else.
  String? known(String text) {
    final String resolved;
    try {
      resolved = _placeholders.replacePlaceholders(text, _definition);
    } on PlaceholderResolutionException {
      return null; // it refers to itself
    }
    return resolved.contains(r'${') ? null : resolved.trim();
  }

  // A placeholder is asked for as written, its default included.
  static final _placeholders = PropertyPlaceholderHelper(
    valueSeparator: null,
    ignoreUnresolvablePlaceholders: true,
  );

  String? _definition(String placeholder) {
    final colon = placeholder.indexOf(':');
    return _raw(placeholder) ??
        (colon == -1 ? null : _raw(placeholder.substring(0, colon)));
  }

  String? _raw(String key) {
    for (final source in _environment.propertySources) {
      if (source.getProperty(key) case final value?) {
        return '$value';
      }
    }
    return null;
  }
}

/// A property of a [ConfigReading], by its concrete name
/// (`spring.ffi.modules.greeter`).
final class ConfigNode {
  ConfigNode._(this._name, this._sources);

  final ConfigurationPropertyName _name;

  // The files it is read from; for an item of a list the one that has the
  // list.
  final List<EnumerablePropertySource<Object>> _sources;

  /// The plain text of the property itself; `null` when it has none.
  String? get text => _textOf(_name);

  /// The plain text of the property [child] below this one (`location`).
  String? operator [](String child) => _textOf(_name.append(child));

  String? _textOf(ConfigurationPropertyName name) {
    for (final source in _sources) {
      if (ConfigurationPropertySources.getProperty(source, name)
          case final value?) {
        return '$value';
      }
    }
    return null;
  }

  Iterable<ConfigurationPropertyName> _below(
    EnumerablePropertySource<Object> source,
  ) => ConfigurationPropertySources.propertyNames(
    source,
  ).keys.where(_name.isAncestorOf);

  Iterable<ConfigNode> get _keys => {
    for (final source in _sources)
      for (final name in _below(source)) name.chop(_depth + 1),
  }.map((name) => ConfigNode._(name, _sources));

  Iterable<ConfigNode> get _items {
    for (final source in _sources) {
      if (ConfigurationPropertySources.getProperty(source, _name) != null) {
        return const []; // the list as one value: an empty one
      }
      final items = {
        for (final name in _below(source))
          if (name.isNumericIndex(_depth)) name.chop(_depth + 1),
      };
      if (items.isNotEmpty) {
        return items.map((name) => ConfigNode._(name, [source]));
      }
    }
    return const [];
  }

  int get _depth => _name.numberOfElements;

  /// The name with its keys as the files spell them
  /// (`app.files[terms.pdf]`).
  @override
  String toString() => [
    for (var i = 0; i < _depth; i++) ...[
      if (_name.isIndexed(i))
        '[${_name.getElement(i)}]'
      else ...[
        if (i > 0) '.',
        _name.getElement(i),
      ],
    ],
  ].join();
}
