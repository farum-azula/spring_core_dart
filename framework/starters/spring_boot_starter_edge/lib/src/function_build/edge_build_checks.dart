import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_edge/src/edge_platform.dart';

/// What stops a build of a function before anything is compiled: the
/// configuration names another cloud platform than the build's, or a bean
/// that requires another platform (`@RequiresCloudPlatform`) would be in
/// the function. Every problem is in [problems], and [message] is the
/// whole report.
///
/// ```dart
/// try {
///   await EdgeBuild(platform: EdgePlatform.cloudflare).run();
/// } on EdgeBuildCheckException catch (error) {
///   stderr.writeln(error.message);
/// }
/// ```
///
/// Spring (Java): no counterpart; a Spring Boot application learns its
/// platform when it starts.
final class EdgeBuildCheckException implements Exception {
  /// The [problems] of a build for [platform].
  EdgeBuildCheckException(this.platform, List<String> problems)
    : problems = List.unmodifiable(problems);

  /// The platform of the build.
  final EdgePlatform platform;

  /// Each problem, a sentence naming what conflicts and what to change.
  final List<String> problems;

  /// The report: `The function cannot be built for <platform>:` and the
  /// problems, one per line.
  String get message => [
    'The function cannot be built for ${platform.name}:',
    for (final problem in problems) '- $problem',
  ].join('\n');

  @override
  String toString() => message;
}

/// The checks of a build of [application] for [platform] with the `-D`
/// [defines] the compiler gets (the platform's own among them), run
/// before it compiles: what the build knows of the function's platform
/// against the function's configuration and beans.
///
/// The configuration is what the function will read: the files below
/// `lib/resources/` and the [defines] (`SPRING_PROFILES_ACTIVE=prod`
/// activates that profile). The platform's variables are not known yet, so
/// a placeholder counts with its default. The beans are those of
/// `lib/spring_gen/spring_metadata.json` of the application and of the
/// dependencies whose auto-configuration modules its build keeps
/// (`autoConfigurations`).
final class EdgeBuildChecks {
  /// The checks of a build of [application] for [platform].
  EdgeBuildChecks({
    required this.platform,
    required this.application,
    this.defines = const {},
  });

  /// The platform of the build.
  final EdgePlatform platform;

  /// The application's directory.
  final Directory application;

  /// The definitions the compiler gets.
  final Map<String, String> defines;

  /// What stops the build, filled by [run].
  final List<String> problems = [];

  /// What the build could not check, filled by [run].
  final List<String> warnings = [];

  /// The name of the build's platform as a value of
  /// `spring.main.cloud-platform`.
  String get _platformValue => platform.cloudPlatform.propertyValue;

  /// Runs every check, adding to [problems] and [warnings].
  void run() {
    _checkDefines();
    final environment = _environment();
    if (environment == null) {
      return;
    }
    _checkConfiguration(environment);
    _checkBeans(environment);
  }

  // A definition of spring.main.cloud-platform (in any spelling,
  // SPRING_MAIN_CLOUDPLATFORM too) that names another platform.
  void _checkDefines() {
    for (final MapEntry(:key, :value) in defines.entries) {
      if (_lenient(key) != _lenient(CloudPlatform.propertyName) ||
          CloudPlatform.parse(value) == platform.cloudPlatform) {
        continue;
      }
      problems.add(
        '-D$key=$value names ${_platformOf(value)}, and the function is '
        'built for $_platformValue (--platform ${platform.name}, which '
        'compiles in ${CloudPlatform.propertyName}=$_platformValue): leave '
        'the definition out${_buildFor(CloudPlatform.parse(value))}.',
      );
    }
  }

  // The function's configuration, as it will read it; `null`, with a
  // warning, when it cannot be read.
  ConfigurableEnvironment? _environment() {
    final resources = Directory('${application.path}/lib/resources');
    final files = <String, String>{};
    if (resources.existsSync()) {
      for (final file in resources.listSync(recursive: true)) {
        if (file is File && _configFile.hasMatch(file.path)) {
          final path = file.path
              .substring(resources.path.length + 1)
              .replaceAll(r'\', '/');
          files[path] = file.readAsStringSync();
        }
      }
    }
    final environment = StandardEnvironment(systemEnvironment: const {});
    environment.propertySources.addFirst(
      SystemEnvironmentPropertySource(
        SpringApplication.dartDefinesPropertySourceName,
        Map.of(defines),
      ),
    );
    try {
      ConfigDataEnvironment(
        environment,
        // The function has its resources and no file system.
        resourceLoader: DefaultResourceLoader(
          protocolResolvers: [
            InMemoryProtocolResolver(Resources.prefix, files),
            InMemoryProtocolResolver('file:', const {}),
          ],
        ),
        defaultLocations: const [
          'optional:resources:/;optional:resources:/config/',
        ],
      ).processAndApplySync();
    } on Exception catch (error) {
      warnings.add(
        'The configuration below lib/resources/ was not checked against '
        'the platform, nor were the beans: it cannot be read without the '
        'platform ($error).',
      );
      return null;
    }
    ConfigurationPropertySources.attach(environment);
    return environment;
  }

  // spring.main.cloud-platform set in a config file of the function (or a
  // profile's the build activates) to another platform.
  void _checkConfiguration(ConfigurableEnvironment environment) {
    final name = ConfigurationPropertyName.of(CloudPlatform.propertyName);
    for (final source in environment.propertySources) {
      if (source is! EnumerablePropertySource<Object> ||
          _notConfigFiles.contains(source.name)) {
        continue;
      }
      final keys = ConfigurationPropertySources.propertyNames(source)[name];
      if (keys == null || keys.isEmpty) {
        continue;
      }
      final String value;
      try {
        value = environment.resolveRequiredPlaceholders(
          '${source.getProperty(keys.first)}',
        );
      } on Exception {
        return;
      }
      if (CloudPlatform.parse(value) != platform.cloudPlatform) {
        problems.add(
          "${CloudPlatform.propertyName} is '$value' in "
          '${_fileOf(source.name)}, and the function is built for '
          '$_platformValue (--platform ${platform.name}, which compiles in '
          '${CloudPlatform.propertyName}=$_platformValue): remove the '
          "setting from the function's configuration (or move it to a "
          'profile the build does not activate)'
          '${_buildFor(CloudPlatform.parse(value))}.',
        );
      }
      return;
    }
  }

  // The beans of the application and of its build's modules that require
  // another platform and that the configuration brings into the function.
  void _checkBeans(ConfigurableEnvironment environment) {
    final own = File(
      '${application.path}/lib/spring_gen/spring_metadata.json',
    );
    if (!own.existsSync()) {
      warnings.add(
        'No bean was checked against the platform: '
        'lib/spring_gen/spring_metadata.json is missing (run '
        "build_runner in the application, with the generator's metadata "
        'on).',
      );
      return;
    }
    final metadata = _read(own);
    for (final bean in _beans(metadata)) {
      _checkBean(bean, environment, module: null);
    }
    final kept = switch (metadata['autoConfigurations']) {
      final List<Object?> modules => modules.whereType<String>().toSet(),
      _ => null,
    };
    if (kept == null) {
      warnings.add(
        "The beans of the application's dependencies were not checked "
        'against the platform: lib/spring_gen/spring_metadata.json has no '
        'autoConfigurations (no @SpringBootApplication main in lib/ or '
        'bin/, or a build switch the generator could not decide).',
      );
      return;
    }
    final dependencies = _dependencyMetadata(own);
    if (dependencies == null) {
      warnings.add(
        "The beans of the application's dependencies were not checked "
        'against the platform: no .dart_tool/package_config.json above the '
        'application (run dart pub get).',
      );
      return;
    }
    for (final file in dependencies) {
      for (final bean in _beans(_read(file))) {
        final module = bean.modules.where(kept.contains).firstOrNull;
        if (module != null) {
          _checkBean(bean, environment, module: module);
        }
      }
    }
  }

  void _checkBean(
    _Bean bean,
    ConfigurableEnvironment environment, {
    required String? module,
  }) {
    final required = [
      for (final name in bean.platforms) ?CloudPlatform.parse(name),
    ];
    if (required.isEmpty || required.contains(platform.cloudPlatform)) {
      return;
    }
    final reasons = <String>[];
    final undecided = <String>[];
    if (bean.profiles.isNotEmpty) {
      if (!environment.matchesProfiles(bean.profiles)) {
        return;
      }
      reasons.add(
        "@Profile('${bean.profiles.join("', '")}') with the profiles "
        '${environment.activeProfiles.join(', ')} active',
      );
    }
    for (final text in bean.conditions) {
      final Condition? condition;
      try {
        condition = _ConfigurationCondition.parse(text);
      } on FormatException {
        undecided.add(text);
        continue;
      }
      if (condition == null) {
        continue;
      }
      try {
        if (!condition.matches(_EnvironmentConditionContext(environment))) {
          return;
        }
      } on Exception {
        undecided.add(text);
        continue;
      }
      reasons.addAll(_settings(condition, environment));
    }
    final platforms = required.map((p) => p.propertyValue).join(' or ');
    final what =
        "'${bean.name}' (${bean.location}) works only on $platforms "
        '(@RequiresCloudPlatform), and the function is built for '
        '$_platformValue (--platform ${platform.name})';
    final buildFor = _buildFor(required.first);
    if (undecided.isNotEmpty) {
      warnings.add(
        '$what; the build cannot tell whether it is in the function '
        '(${undecided.join(', ')} is not decided by the configuration '
        'alone). If it is, the function fails to start.',
      );
      return;
    }
    if (reasons.isNotEmpty) {
      problems.add(
        '$what, where ${reasons.join(' and ')} brings it in: change that '
        'for this build (in a profile of its own, say)$buildFor.',
      );
    } else if (module != null) {
      problems.add(
        '$what, where its module $module brings it in: leave the module '
        'out of this build (its build switch)$buildFor.',
      );
    } else {
      problems.add(
        '$what, where nothing leaves it out: put '
        '@ConditionalOnCloudPlatform(CloudPlatform.${required.first.name}) '
        'on it$buildFor.',
      );
    }
  }

  // The settings a condition that matched read: `app.mode=edge`,
  // `app.cache is not set`.
  static List<String> _settings(
    Condition condition,
    ConfigurableEnvironment environment,
  ) {
    final names = switch (condition) {
      ConditionalOnProperty(:final propertyNames) ||
      ConditionalOnBooleanProperty(:final propertyNames) => propertyNames,
      _ => const <String>[],
    };
    return [
      for (final name in names)
        switch (environment.getProperty(name)) {
          null => '$name is not set',
          final value => '$name=$value',
        },
    ];
  }

  // `, or build for supabase (--platform supabase)` when a platform of the
  // build is [cloudPlatform]; empty otherwise.
  static String _buildFor(CloudPlatform? cloudPlatform) {
    final platforms = [
      for (final edge in EdgePlatform.values)
        if (edge.cloudPlatform == cloudPlatform) '--platform ${edge.name}',
    ];
    return platforms.isEmpty
        ? ''
        : ', or build for ${cloudPlatform!.propertyValue} '
              '(${platforms.join(', ')})';
  }

  static String _platformOf(String value) {
    final named = CloudPlatform.parse(value);
    return named == null ? 'no cloud platform' : named.propertyValue;
  }

  // `lib/resources/application.yml` for the source
  // `Config resource 'resources:/application.yml' ...`.
  static String _fileOf(String source) {
    final match = RegExp("'${Resources.prefix}/?([^']+)'").firstMatch(source);
    return match == null ? source : 'lib/resources/${match.group(1)}';
  }

  static String _lenient(String name) =>
      name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  static final _configFile = RegExp(r'\.(ya?ml|properties)$');

  static const Set<String> _notConfigFiles = {
    ConfigurationPropertySources.attachedPropertySourceName,
    SpringApplication.dartDefinesPropertySourceName,
    SystemEnvironmentPropertySource.defaultName,
  };

  static Map<String, Object?> _read(File file) {
    try {
      return switch (jsonDecode(file.readAsStringSync())) {
        final Map<String, Object?> json => json,
        _ => const {},
      };
    } on FormatException {
      return const {};
    }
  }

  static List<_Bean> _beans(Map<String, Object?> metadata) => [
    if (metadata['beans'] case final List<Object?> beans)
      for (final bean in beans)
        if (bean case final Map<String, Object?> json) _Bean(json),
  ];

  // The metadata files of the packages of the application's
  // package_config.json (its own left out); `null` without that file.
  List<File>? _dependencyMetadata(File own) {
    var directory = application.absolute;
    while (true) {
      final config = File('${directory.path}/.dart_tool/package_config.json');
      if (config.existsSync()) {
        final packages = switch (_read(config)['packages']) {
          final List<Object?> list => list,
          _ => const <Object?>[],
        };
        final base = config.absolute.uri;
        final ownPath = own.absolute.uri.normalizePath().path;
        return [
          for (final package in packages)
            if (package case {
              'rootUri': final String root,
              'packageUri': final String lib,
            })
              if (_metadataOf(base, root, lib) case final file?
                  when file.uri.normalizePath().path != ownPath)
                file,
        ];
      }
      final parent = directory.parent;
      if (parent.path == directory.path) {
        return null;
      }
      directory = parent;
    }
  }

  static File? _metadataOf(Uri base, String root, String lib) {
    final rootUri = base.resolve(root.endsWith('/') ? root : '$root/');
    final file = File.fromUri(
      rootUri.resolve(lib).resolve('spring_gen/spring_metadata.json'),
    );
    return file.existsSync() ? file : null;
  }
}

/// A bean of `spring_metadata.json`, as far as the checks read it.
final class _Bean {
  _Bean(this._json);

  final Map<String, Object?> _json;

  String get name => '${_json['name']}';

  String get location => switch (_json['line']) {
    final int line => '${_json['source']}:$line',
    _ => '${_json['source']}',
  };

  List<String> get platforms => _strings('requiredCloudPlatforms');

  List<String> get profiles => _strings('profiles');

  List<String> get conditions => _strings('conditions');

  List<String> get modules => _strings('modules');

  List<String> _strings(String key) => switch (_json[key]) {
    final List<Object?> list => list.whereType<String>().toList(),
    _ => const [],
  };
}

/// The conditions of `spring_metadata.json` that only the configuration
/// decides, read back from their text.
abstract final class _ConfigurationCondition {
  static final _annotation = RegExp(
    r'^@(?:\w+\.)?(ConditionalOnProperty|ConditionalOnBooleanProperty|'
    r'ConditionalOnCloudPlatform)(\.names)?\s*\((.*)\)$',
    dotAll: true,
  );

  /// The condition of [text] (`@ConditionalOnProperty('a', havingValue:
  /// 'b')`); `null` for a condition the configuration alone does not
  /// decide (`@ConditionalOnMissingBean(...)`). Throws a [FormatException]
  /// for one of those whose arguments are not literals.
  static Condition? parse(String text) {
    final match = _annotation.firstMatch(text.trim());
    if (match == null) {
      return null;
    }
    final names = match.group(2) != null;
    final arguments = _Arguments(match.group(3)!)..read();
    final named = arguments.named;
    final first = arguments.positional.firstOrNull;
    if (arguments.positional.length != 1) {
      throw FormatException('One positional argument', text);
    }
    T? option<T>(String key) => switch (named[key]) {
      null => null,
      final T value => value,
      _ => throw FormatException('$key is no literal', text),
    };
    switch (match.group(1)) {
      case 'ConditionalOnCloudPlatform':
        final platform = CloudPlatform.values
            .where((p) => first is _Identifier && first.last == p.name)
            .firstOrNull;
        if (platform == null || named.isNotEmpty) {
          throw FormatException('No CloudPlatform constant', text);
        }
        return ConditionalOnCloudPlatform(platform);
      case 'ConditionalOnProperty':
        _only(named, const {'prefix', 'havingValue', 'matchIfMissing'}, text);
        final prefix = option<String>('prefix') ?? '';
        final havingValue = option<String>('havingValue');
        final matchIfMissing = option<bool>('matchIfMissing') ?? false;
        return names
            ? ConditionalOnProperty.names(
                _list(first, text),
                prefix: prefix,
                havingValue: havingValue,
                matchIfMissing: matchIfMissing,
              )
            : ConditionalOnProperty(
                _string(first, text),
                prefix: prefix,
                havingValue: havingValue,
                matchIfMissing: matchIfMissing,
              );
      default:
        _only(named, const {'prefix', 'havingValue', 'matchIfMissing'}, text);
        final prefix = option<String>('prefix') ?? '';
        final havingValue = option<bool>('havingValue') ?? true;
        final matchIfMissing = option<bool>('matchIfMissing') ?? false;
        return names
            ? ConditionalOnBooleanProperty.names(
                _list(first, text),
                prefix: prefix,
                havingValue: havingValue,
                matchIfMissing: matchIfMissing,
              )
            : ConditionalOnBooleanProperty(
                _string(first, text),
                prefix: prefix,
                havingValue: havingValue,
                matchIfMissing: matchIfMissing,
              );
    }
  }

  static void _only(Map<String, Object> named, Set<String> keys, String text) {
    for (final key in named.keys) {
      if (!keys.contains(key)) {
        throw FormatException('Unknown argument $key', text);
      }
    }
  }

  static String _string(Object? value, String text) => switch (value) {
    final String string => string,
    _ => throw FormatException('No string', text),
  };

  static List<String> _list(Object? value, String text) => switch (value) {
    final List<Object> list when list.every((e) => e is String) =>
      list.cast<String>(),
    _ => throw FormatException('No list of strings', text),
  };
}

/// A constant named in an annotation's arguments (`CloudPlatform.supabase`).
final class _Identifier {
  const _Identifier(this.name);

  final String name;

  String get last => name.substring(name.lastIndexOf('.') + 1);
}

/// The literal arguments of an annotation's text: strings (adjacent ones
/// joined, raw or not, without interpolation), booleans, lists of those
/// and dotted names; anything else is a [FormatException].
final class _Arguments {
  _Arguments(this._text);

  final String _text;
  var _at = 0;

  final List<Object> positional = [];
  final Map<String, Object> named = {};

  void read() {
    while (true) {
      _skip();
      if (_at >= _text.length) {
        return;
      }
      final key = RegExp(r'(\w+)\s*:(?!:)').matchAsPrefix(_text, _at);
      if (key != null) {
        _at = key.end;
        named[key.group(1)!] = _value();
      } else {
        positional.add(_value());
      }
      _skip();
      if (_at < _text.length) {
        _expect(',');
      }
    }
  }

  Object _value() {
    _skip();
    if (_text.startsWith('const', _at) &&
        RegExp(r'const\s*\[').matchAsPrefix(_text, _at) != null) {
      _at += 'const'.length;
      _skip();
    }
    if (_at >= _text.length) {
      throw FormatException('A value is missing', _text, _at);
    }
    if (_text[_at] == '[') {
      _at++;
      final list = <Object>[];
      while (true) {
        _skip();
        if (_at < _text.length && _text[_at] == ']') {
          _at++;
          return list;
        }
        list.add(_value());
        _skip();
        if (_at < _text.length && _text[_at] == ',') {
          _at++;
        } else {
          _expect(']');
          return list;
        }
      }
    }
    if (_quoteAhead()) {
      final buffer = StringBuffer();
      while (_quoteAhead()) {
        buffer.write(_string());
        _skip();
      }
      return buffer.toString();
    }
    final word = RegExp(r'[A-Za-z_$][\w$]*(\.[A-Za-z_$][\w$]*)*')
        .matchAsPrefix(_text, _at);
    if (word == null) {
      throw FormatException('No literal', _text, _at);
    }
    _at = word.end;
    return switch (word.group(0)!) {
      'true' => true,
      'false' => false,
      final name => _Identifier(name),
    };
  }

  bool _quoteAhead() {
    if (_at >= _text.length) {
      return false;
    }
    final char = _text[_at];
    return char == "'" ||
        char == '"' ||
        (char == 'r' &&
            _at + 1 < _text.length &&
            (_text[_at + 1] == "'" || _text[_at + 1] == '"'));
  }

  String _string() {
    final raw = _text[_at] == 'r';
    if (raw) {
      _at++;
    }
    final quote = _text[_at++];
    final buffer = StringBuffer();
    while (_at < _text.length && _text[_at] != quote) {
      final char = _text[_at++];
      if (!raw && char == r'$') {
        throw FormatException('An interpolation', _text, _at);
      }
      if (!raw && char == r'\' && _at < _text.length) {
        buffer.write(_text[_at++]);
      } else {
        buffer.write(char);
      }
    }
    _expect(quote);
    return buffer.toString();
  }

  void _skip() {
    while (_at < _text.length && _text[_at].trim().isEmpty) {
      _at++;
    }
  }

  void _expect(String char) {
    if (_at >= _text.length || _text[_at] != char) {
      throw FormatException('Expected $char', _text, _at);
    }
    _at++;
  }
}

/// The context of a condition the build decides: the configuration only;
/// the conditions it parses read nothing else.
final class _EnvironmentConditionContext implements ConditionContext {
  _EnvironmentConditionContext(this.environment);

  @override
  final Environment environment;

  @override
  BeanDefinition<Object>? get definition => null;

  @override
  BeanDefinitionRegistry get registry => throw UnsupportedError(_beansAbsent);

  @override
  ConfigurableListableBeanFactory get beanFactory =>
      throw UnsupportedError(_beansAbsent);

  @override
  ResourceLoader get resourceLoader => throw UnsupportedError(_beansAbsent);

  static const _beansAbsent = 'A build decides only property conditions';
}
