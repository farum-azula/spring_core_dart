// Whether code is in the build, by a property of the application's
// configuration read when the generator runs: an auto-configuration module
// with `AutoConfigurationModule(build: AutoConfigurationBuild(...))`, and a
// package's part of the module build with `PackageGeneration.build`. Both
// read the property here, so they decide alike and say the same.
import 'package:analyzer/dart/constant/value.dart';
import 'package:build/build.dart' show log;
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';

/// Where code decided by a build key goes: in every build, in debug
/// builds only, or in none. The generator's side of `BuildInclusion`
/// (`spring_boot_dart`), whose values it mirrors.
enum BuildInclusion {
  /// In every build.
  always,

  /// In debug builds only; a profile or a release build compiles it away
  /// ([debugOnlyCondition]), so it ships none of its code. A profile
  /// build gets it only from a switch set to `true`.
  debugOnly,

  /// In no build: the generator writes none of its code.
  never,
}

/// The constant the code of debug builds only is under: a release build
/// (`dart.vm.product`) and a profile build (`dart.vm.profile`, Flutter's
/// `kProfileMode`) compile it away, with everything only that code
/// reaches.
const debugOnlyCondition =
    "!const bool.fromEnvironment('dart.vm.product') && "
    "!const bool.fromEnvironment('dart.vm.profile')";

/// A build switch: where code goes by [property] of the application's
/// configuration (`true`: in every build; `false`: in none; not set:
/// [whenMissing]), or, with [name], by whether the list [property] names
/// [name] or holds `*`; and only as far as every one of [parents] lets it
/// in. The generator's side of `AutoConfigurationBuild` (`spring_boot_dart`)
/// and of `PackageGeneration.build`.
///
/// ```dart
/// const BuildSwitch(
///   'spring.flutter.debug.flutter-tools.enabled',
///   parents: [BuildSwitch('spring.flutter.debug.enabled')],
/// ); // never with `spring.flutter.debug.enabled: false`
/// ```
class BuildSwitch {
  /// The switch [property]; [whenMissing] when it is not set; within
  /// [parents].
  const BuildSwitch(
    this.property, {
    this.whenMissing = BuildInclusion.debugOnly,
    this.parents = const [],
    this.anyProfile = false,
  }) : name = null;

  /// The switch by the list [property]: in when it names [name] or holds
  /// `*`, out when it is set without either, [whenMissing] when it is not
  /// set; within [parents].
  const BuildSwitch.named(
    this.property,
    String this.name, {
    required this.whenMissing,
    this.parents = const [],
    this.anyProfile = false,
  });

  /// The switch an `AutoConfigurationBuild` ([build], the value of an
  /// `AutoConfigurationModule`'s `build`) declares, its parents included.
  factory BuildSwitch.fromAnnotation(ConstantReader build) {
    final property = build.read('property').stringValue;
    final whenMissing = switch (build
        .read('whenMissing')
        .objectValue
        .variable
        ?.name) {
      'always' => BuildInclusion.always,
      'never' => BuildInclusion.never,
      _ => BuildInclusion.debugOnly,
    };
    final parents = [
      for (final parent
          in build.peek('parents')?.listValue ?? const <DartObject>[])
        BuildSwitch.fromAnnotation(ConstantReader(parent)),
    ];
    final anyProfile = build.peek('anyProfile')?.boolValue ?? false;
    return switch (build.peek('name')) {
      final name? when !name.isNull => BuildSwitch.named(
        property,
        name.stringValue,
        whenMissing: whenMissing,
        parents: parents,
        anyProfile: anyProfile,
      ),
      _ => BuildSwitch(
        property,
        whenMissing: whenMissing,
        parents: parents,
        anyProfile: anyProfile,
      ),
    };
  }

  /// The property that decides.
  final String property;

  /// The item of the list [property] that lets the code in; `null`: the
  /// property is `true` or `false`.
  final String? name;

  /// Where the code goes when [property] is not set.
  final BuildInclusion whenMissing;

  /// The switches the code is inside: each must let it in too.
  final List<BuildSwitch> parents;

  /// Whether every profile's configuration decides too ([BuildKeys]): a
  /// profile's file or document that turns the code on puts it in the
  /// build, and the running application's conditions choose.
  final bool anyProfile;

  /// This switch as the configuration alone decides it: a property that is
  /// not set lets nothing in, here and in every parent. Whether the
  /// application asks for the code, rather than gets it by default.
  BuildSwitch get configured {
    final parents = [for (final parent in this.parents) parent.configured];
    return switch (name) {
      final name? => BuildSwitch.named(
        property,
        name,
        whenMissing: BuildInclusion.never,
        parents: parents,
        anyProfile: anyProfile,
      ),
      null => BuildSwitch(
        property,
        whenMissing: BuildInclusion.never,
        parents: parents,
        anyProfile: anyProfile,
      ),
    };
  }
}

/// The narrowest of [inclusions]: in no build when one says so, else in
/// debug builds only when one says so, else in every build.
BuildInclusion narrowestInclusion(Iterable<BuildInclusion> inclusions) =>
    inclusions.contains(BuildInclusion.never)
    ? BuildInclusion.never
    : inclusions.contains(BuildInclusion.debugOnly)
    ? BuildInclusion.debugOnly
    : BuildInclusion.always;

/// The widest of [inclusions]: in every build when one says so, else in
/// debug builds only when one says so, else in none.
BuildInclusion widestInclusion(Iterable<BuildInclusion> inclusions) =>
    inclusions.contains(BuildInclusion.always)
    ? BuildInclusion.always
    : inclusions.contains(BuildInclusion.debugOnly)
    ? BuildInclusion.debugOnly
    : BuildInclusion.never;

/// The build keys of one build against the application's configuration:
/// `application.yml` and `application.properties` with what they import, as
/// a start without a profile reads them; for a switch of
/// [BuildSwitch.anyProfile], with every value a start may read
/// ([ConfigDocuments.read]). Read once, when a key is first asked for: a
/// build without keys does not read it at all.
///
/// ```dart
/// final keys = BuildKeys(ConfigDocuments(texts));
/// keys.decide(
///   'spring.flutter.debug.enabled',
///   whenMissing: BuildInclusion.debugOnly,
///   subject: 'spring_boot_starter_flutter.debugAutoConfiguration',
/// ); // BuildInclusion.never with `enabled: false`
/// ```
final class BuildKeys {
  /// The keys the configuration [documents] set. Without [warn] the warnings
  /// about a key are left out: another builder that decides the same keys
  /// (the metadata's) leaves them to the main one.
  BuildKeys(this.documents, {this.warn = true});

  /// The configuration.
  final ConfigDocuments documents;

  /// Whether a key that only some starts set, or that is set to a value
  /// other than `true` or `false`, is warned about.
  final bool warn;

  /// The value of [key] in the configuration without a profile, trimmed
  /// and in lower case; `null` when it is not set. Throws what the reading
  /// of the configuration throws (a placeholder without a default, a file
  /// that does not parse).
  String? property(String key) =>
      _withoutProfile.getProperty(key)?.trim().toLowerCase();

  // The configuration without a profile, read when a key is first asked
  // for.
  late final StandardEnvironment _withoutProfile = readPlatformEnvironment(
    documents.withoutProfiles,
    profiles: const [],
  );

  // The texts of [key] in the configuration without a profile, as written:
  // one for a value, one for each item of a list (`isList`); `null` when it
  // is not set. The first source that has the key gives them all.
  ({List<String> texts, bool isList})? _written(String key) {
    final name = ConfigurationPropertyName.adapt(key, '.');
    for (final source in _withoutProfile.propertySources) {
      if (source is ConfigurationPropertySourcesPropertySource) {
        continue;
      }
      String? textOf(ConfigurationPropertyName name) =>
          switch (ConfigurationPropertySources.getProperty(source, name)) {
            final value? => '$value',
            null => null,
          };
      if (textOf(name) case final value?) {
        return (texts: [value], isList: false);
      }
      final items = <String>[];
      for (
        String? item;
        (item = textOf(name.append('[${items.length}]'))) != null;
      ) {
        items.add(item!);
      }
      if (items.isNotEmpty) {
        return (texts: items, isList: true);
      }
    }
    return null;
  }

  // What the configuration without a profile gives [key], and with
  // [anyProfile] every value that some start may read; a placeholder that
  // only the files of a profile give a value leaves the first out.
  Set<String?> _values(String key, {required bool anyProfile}) {
    final possible = {
      if (anyProfile)
        for (final value in _possible(key, unknown: 'true'))
          value.trim().toLowerCase(),
    };
    try {
      return {property(key), ...possible};
    } on PlaceholderResolutionException {
      if (possible.isEmpty) {
        rethrow;
      }
      return possible;
    }
  }

  // Every value of [key] that some start may read, for a switch of every
  // profile: what any document says, whatever its expression (`!debug`,
  // `prod & eu`) and those that win over it, as a profile's import may
  // change their order. A document that not every start reads may have a
  // placeholder for what only its starts define (`${LOCKS}` in
  // `application-prod.yml`): its value is [unknown], one that turns the
  // switch on, and the condition of the code decides at the start.
  Set<String> _possible(String key, {required String unknown}) => {
    for (final document in documents.read)
      for (final text in document.valuesOf(key))
        ..._resolutionsIn(document, text, unknown: unknown),
  };

  Iterable<String> _resolutionsIn(
    ConfigDocument document,
    String text, {
    required String unknown,
  }) {
    try {
      return {..._resolutions(text)};
    } on BuildConfigException {
      if (documents.ofSomeStarts.contains(document)) {
        return {unknown};
      }
      rethrow;
    }
  }

  // A placeholder without another one in it, its name and default.
  static final _placeholder = RegExp(r'(?<!\\)\$\{([^{}:]*)(?::([^{}]*))?\}');

  // Every text that the placeholders of [text] may make of it: each with all
  // the values its property has in the documents, or its default. Those
  // [resolving] are the ones whose value [text] is.
  Iterable<String> _resolutions(
    String text, [
    Set<ConfigurationPropertyName> resolving = const {},
  ]) sync* {
    final match = _placeholder.firstMatch(text);
    if (match == null) {
      yield text;
      return;
    }
    final name = ConfigurationPropertyName.adapt(match[1]!.trim(), '.');
    final values = {
      if (!resolving.contains(name))
        for (final document in documents.read)
          for (final value in document.valuesOf('$name'))
            ..._resolutions(value, {...resolving, name}),
      ?match[2],
    };
    if (values.isEmpty) {
      throw BuildConfigException('nothing gives ${match[0]} a value');
    }
    for (final value in values) {
      yield* _resolutions(
        text.replaceRange(match.start, match.end, value),
        resolving,
      );
    }
  }

  // The first document that sets [key] though not every start reads it, by
  // its name in a message.
  String? _documentSetting(String key, {bool blank = true}) => [
    for (final document in documents.ofSomeStarts)
      if (document
          .valuesOf(key)
          .any((value) => blank || value.trim().isNotEmpty))
        document.name,
  ].firstOrNull;

  /// The cloud platform `spring.main.cloud-platform` gives every profile:
  /// set in the configuration without a profile, and in no document that
  /// only some starts read (which could give another). `null` when the
  /// build cannot be sure: not set there, set by a profile too, a
  /// placeholder only the running app resolves, a value that names no
  /// platform, a configuration the build cannot read. The running app
  /// decides then, as ever.
  ///
  /// ```dart
  /// keys.cloudPlatform(); // CloudPlatform.supabase
  /// ```
  CloudPlatform? cloudPlatform() {
    const key = CloudPlatform.propertyName;
    final String? value;
    try {
      value = property(key);
    } on Object {
      return null;
    }
    if (value == null || value.isEmpty || _documentSetting(key) != null) {
      return null;
    }
    return CloudPlatform.parse(value);
  }

  /// Where the code [key] decides goes: `true` in every build, `false` in
  /// none, not set (or neither) as [whenMissing] says. [subject] names
  /// what is decided in the messages (`package.variable` for a module) and
  /// [noun] says what it is (`module`).
  ///
  /// With [anyProfile] every value that some start may read decides too:
  /// the widest of what each says (`true` in one profile's file, or in a
  /// document for `!debug`, puts the code in every build).
  ///
  /// A key the build cannot read fails the build; one that only a document
  /// of a profile sets, which the build does not read (without
  /// [anyProfile]), and a value other than `true` or `false` are warned
  /// about.
  BuildInclusion decide(
    String key, {
    required BuildInclusion whenMissing,
    required String subject,
    String noun = 'module',
    bool anyProfile = false,
  }) {
    final Set<String?> values;
    try {
      values = _values(key, anyProfile: anyProfile);
    } on Object catch (error) {
      throw InvalidGenerationSourceError(
        '$subject: the build reads $key to decide whether the $noun is '
        'built, and could not: $error',
        todo:
            'Give $key a value the build can read in application.yml or '
            'application.properties, or a placeholder with a default '
            r'(${FLAG:true}): '
            'environment variables and --dart-define values do not exist '
            'at build time.',
      );
    }
    return widestInclusion([
      for (final value in values)
        _decided(
          key,
          value,
          whenMissing: whenMissing,
          subject: subject,
          noun: noun,
          anyProfile: anyProfile,
        ),
    ]);
  }

  // What one reading's [value] of [key] says ([decide]).
  BuildInclusion _decided(
    String key,
    String? value, {
    required BuildInclusion whenMissing,
    required String subject,
    required String noun,
    required bool anyProfile,
  }) {
    // Spring's StringToBooleanConverter reads these as true and false.
    switch (value) {
      case 'true' || 'yes' || 'on' || '1':
        return BuildInclusion.always;
      case 'false' || 'no' || 'off' || '0':
        return BuildInclusion.never;
      case null || '':
        if (_profileOnly(key, anyProfile: anyProfile) case final file?) {
          // Not set, a debug build only: what the profile's file sets has
          // nothing to act on in a profile-mode or a release build.
          final release = whenMissing == BuildInclusion.debugOnly
              ? ': in debug builds only, so in a profile-mode or a release '
                    'build what $file sets has no code to act on. Set $key: '
                    'true without a profile to keep the $noun in every build'
              : '';
          log.warning(
            '$subject: $key is set only in $file, which the build does not '
            'read: it decides by application.yml or application.properties '
            'without a profile. The $noun is built as when it is not '
            'set$release.',
          );
        }
        return whenMissing;
      default:
        if (warn) {
          log.warning(
            "$subject: $key is '$value', not true or false; the $noun is "
            'built as when it is not set.',
          );
        }
        return whenMissing;
    }
  }

  /// Where the code [buildSwitch] decides goes: its own key as [decide]
  /// (or [decideNamed] for a list) says, narrowed by each of its parents,
  /// so code inside a feature leaves the build with the feature.
  BuildInclusion decideSwitch(
    BuildSwitch buildSwitch, {
    required String subject,
    String noun = 'module',
  }) {
    final own = switch (buildSwitch.name) {
      null => decide(
        buildSwitch.property,
        whenMissing: buildSwitch.whenMissing,
        subject: subject,
        noun: noun,
        anyProfile: buildSwitch.anyProfile,
      ),
      final name => decideNamed(
        buildSwitch.property,
        name,
        whenMissing: buildSwitch.whenMissing,
        subject: subject,
        noun: noun,
        anyProfile: buildSwitch.anyProfile,
      ),
    };
    if (own == BuildInclusion.never) {
      return own;
    }
    return narrowestInclusion([
      own,
      for (final parent in buildSwitch.parents)
        decideSwitch(parent, subject: subject, noun: noun),
    ]);
  }

  /// Where the code goes that the list [key] lets in by [name]: in every
  /// build when the list names it (in any letter case, as the conditions of
  /// the start compare) or holds `*`, in none when it is set without either,
  /// [whenMissing] when it is not set. [subject] and [noun] as for [decide];
  /// with [anyProfile], in when the list of some start names it.
  BuildInclusion decideNamed(
    String key,
    String name, {
    required BuildInclusion whenMissing,
    required String subject,
    String noun = 'module',
    bool anyProfile = false,
  }) {
    final List<String>? items;
    final Set<String> possible;
    try {
      possible = {
        if (anyProfile)
          for (final value in _possible(key, unknown: '*')) ..._itemsOf(value),
      };
      items = _listOr(possible, key);
    } on Object catch (error) {
      throw InvalidGenerationSourceError(
        '$subject: the build reads $key to decide whether the $noun is '
        'built, and could not: $error',
        todo:
            'Give $key a value the build can read in application.yml or '
            'application.properties.',
      );
    }
    final wanted = {name.toLowerCase(), '*'};
    if (possible
        .followedBy(items ?? const [])
        .any((item) => wanted.contains(item.toLowerCase()))) {
      return BuildInclusion.always;
    }
    if (items != null) {
      return BuildInclusion.never;
    }
    if (_profileOnly(key, anyProfile: anyProfile) case final file?) {
      log.warning(
        '$subject: $key is set only in $file, which the build does not '
        'read: it decides by application.yml or application.properties '
        'without a profile. The $noun is built as when it is not set.',
      );
    }
    return whenMissing;
  }

  // The document of a profile that alone sets [key], to warn about; `null`
  // when none does, the keys do not [warn], or the switch reads every
  // profile ([anyProfile]).
  String? _profileOnly(String key, {bool anyProfile = false}) =>
      warn && !anyProfile ? _documentSetting(key, blank: false) : null;

  // [list], or [possible] when a placeholder of it has a value in the files
  // of a profile only.
  List<String>? _listOr(Set<String> possible, String key) {
    try {
      return list(key);
    } on PlaceholderResolutionException {
      if (possible.isEmpty) {
        rethrow;
      }
      return [...possible];
    }
  }

  /// The list [key] in the configuration without a profile, its items
  /// trimmed: a YAML list (`key[0]`, `key[1]`...), whose items stay whole
  /// (`images/*.{png,jpg}`), or one value split at its commas (`fps,
  /// filter`), as the start binds them; empty for an empty list; `null` when
  /// it is not set.
  List<String>? list(String key) {
    final written = _written(key);
    if (written == null) {
      return null;
    }
    final texts = written.texts.map(
      _withoutProfile.resolveRequiredPlaceholders,
    );
    return written.isList
        ? [
            for (final text in texts)
              if (text.trim() case final item when item.isNotEmpty) item,
          ]
        : [..._itemsOf(texts.single)];
  }

  static Iterable<String> _itemsOf(String value) => value
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty);
}
