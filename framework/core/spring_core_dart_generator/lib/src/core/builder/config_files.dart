import 'dart:convert';

import 'package:build/build.dart' hide Resource;
import 'package:path/path.dart' as p;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_import.dart';
import 'package:spring_core_dart_generator/src/core/builder/location_rules.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';

/// The files of `lib/resources/` of a package with those of the packages it
/// reaches that they import (`spring.config.import:
/// resources:themes/neon.yml`): a library embeds its resources in its
/// auto-configuration, so the application finds them at run time.
///
/// ```dart
/// final files = await ConfigFiles.of(buildStep, texts, root: 'lib');
/// files.texts['themes/neon.yml']; // of the package neon
/// files.isRead('samples/theme.yml'); // false: nothing imports it
/// ```
final class ConfigFiles {
  /// The files [texts], by path below `lib/resources/`.
  ConfigFiles(Map<String, String> texts)
    : this._(ConfigDocuments(texts), own: {...texts.keys});

  ConfigFiles._(
    this.documents, {
    required this.own,
    ConfigDocuments? ofEveryProfile,
  }) : ofEveryProfile = ofEveryProfile ?? documents;

  /// The files [texts] of the package of [buildStep] (by path below
  /// `lib/resources/`) and what a start finds beside them in the packages it
  /// reaches ([SpringBuilder.resourcePackages], of the source root [root]):
  /// the files they import, and the `application` ones the package has none
  /// of that a library's auto-configuration embeds; each with its variants
  /// for the profiles the configuration knows
  /// ([ConfigDocuments.knownProfiles]).
  ///
  /// A file added to a package runs the build again when an import names it
  /// (`store.yml`) or it is the `application` file of an imported folder, and,
  /// in a package that has resources, when it is the variant of either for a
  /// profile the configuration knows. Any other is found in the packages'
  /// [directories] only when the build runs for another reason.
  static Future<ConfigFiles> of(
    BuildStep buildStep,
    Map<String, String> texts, {
    PackageDirectories? directories,
    String? root,
  }) async {
    final packages = _PackageResources(
      buildStep,
      PackageFiles(directories ?? PackageDirectories.current),
      all: await SpringBuilder.resourcePackages(buildStep, root: root),
    );
    final known = await packages.filesFor(texts);
    final every = await packages.filesFor(known, everyProfile: true);
    return ConfigFiles._(
      ConfigDocuments(known),
      own: {...texts.keys},
      ofEveryProfile: every.length == known.length
          ? null
          : ConfigDocuments(every),
    );
  }

  /// What the files say, document by document.
  final ConfigDocuments documents;

  /// [documents], and the variants of the packages' files for a profile that
  /// only a start gives: `store-prod.yml` beside an imported `store.yml`, a
  /// library's `application-prod.yml`, when nothing in the configuration says
  /// `prod`. The switches of the build count them, for the code such a start
  /// needs. Nothing else does: a package's `neon-light.yml` beside `neon.yml`
  /// may as well be another theme, which the application did not import.
  final ConfigDocuments ofEveryProfile;

  /// The paths of the package's own files among [texts].
  final Set<String> own;

  /// The text of each file, by path below `lib/resources/`.
  Map<String, String> get texts => documents.files;

  /// Whether the package has a configuration of its own: an `application`
  /// file, for a profile or not.
  bool get hasOwnConfiguration => ConfigImport.roots.any(
    (root) =>
        own.any((file) => root.reads(file) || root.profileOf(file) != null),
  );

  /// Whether the build sees all the configuration files the start reads
  /// ([ConfigDocuments.complete]).
  bool get complete => ofEveryProfile.complete;

  /// Whether some start reads [file] as configuration: an `application*`
  /// file, or one that such a file imports, directly or not.
  bool isRead(String file) => documents.isRead(file);

  /// Whether some start may read an address without TLS: a document turns
  /// `spring.remote.allow-insecure` on, or one that the build does not see
  /// may. Profiles are active together, and only the start knows which.
  late final bool allowsInsecure =
      !complete ||
      ofEveryProfile.read.any(
        (document) => document
            .valuesOf(RemoteAddressPolicy.property)
            .any(LocationRules.allowsInsecure),
      );

  /// The keys of the map [name] (`spring.ffi.modules`) that some start
  /// reads, as written.
  Set<String> keysOf(String name) => {
    for (final document in ofEveryProfile.read) ...document.keysOf(name),
  };
}

// The files in `lib/resources/` of the packages [all], which the input of
// [_buildStep] reaches.
final class _PackageResources {
  _PackageResources(this._buildStep, this._files, {required this.all});

  final BuildStep _buildStep;

  final PackageFiles _files;

  final List<String> all;

  static const _directory = 'lib/resources';

  // Those with an auto-configuration, whose files every start has. The files
  // of another one (an application used as a library) come only with a module
  // the application names itself.
  late final Future<List<String>> _embedding = () async {
    final embedding = <String>[];
    for (final package in all) {
      if (await _buildStep.canRead(
        AssetId(package, autoConfigurationLibrary),
      )) {
        embedding.add(package);
      }
    }
    return embedding;
  }();

  // [texts] with what a start finds beside them in the packages; with
  // [everyProfile] also the variants for a profile the configuration does
  // not know.
  Future<Map<String, String>> filesFor(
    Map<String, String> texts, {
    bool everyProfile = false,
  }) async {
    final allPresent = _withResources(all);
    if (all.isEmpty || everyProfile && allPresent.isEmpty) {
      return texts;
    }
    final embedding = await _embedding;
    final embeddingPresent = _withResources(embedding);
    final found = {...texts};
    // What was looked for, and in which packages.
    final sought = <(String, List<String>)>{};
    while (true) {
      final before = found.length;
      final documents = ConfigDocuments({...found});
      final candidates = [
        for (final (import, among, present) in [
          for (final import in ConfigImport.roots)
            (import, embedding, embeddingPresent),
          for (final import in documents.imports) (import, all, allPresent),
        ]) ...[
          for (final path in import.filesFor(const [])) (path, among),
          for (final path in {
            ...import.filesFor(documents.knownProfiles),
            ..._filesOf(import, present, everyProfile: everyProfile),
          })
            (path, present),
        ],
      ];
      for (final (path, packages) in candidates) {
        if (found.containsKey(path) || !sought.add((path, packages))) {
          continue;
        }
        if (await _textOf(path, packages) case final text?) {
          found[path] = text;
        }
      }
      if (found.length == before) {
        return found;
      }
    }
  }

  // Those of [packages] that have a folder `lib/resources/`: a few of all an
  // application reaches, so the others are not asked for every variant.
  List<String> _withResources(List<String> packages) => [
    for (final package in packages)
      if (_files.names(AssetId(package, _directory)).isNotEmpty) package,
  ];

  // What [import] finds in the folders of [packages], by path below
  // `lib/resources/`.
  Set<String> _filesOf(
    ConfigImport import,
    List<String> packages, {
    required bool everyProfile,
  }) => {
    if (import.folder case final folder?)
      for (final package in packages)
        for (final name in _files.names(
          AssetId(package, p.url.join(_directory, folder)),
        ))
          if (p.url.join(folder, name) case final path
              when import.reads(path) ||
                  import.mayRead(path) ||
                  everyProfile && import.profileOf(path) != null)
            path,
  };

  // The text of the file at [path] of the first of [packages] that has it;
  // `null` when none does, and when it is not UTF-8: the start may still read
  // it, by the encoding its import names.
  Future<String?> _textOf(String path, List<String> packages) async {
    for (final package in packages) {
      final id = AssetId(package, p.url.join(_directory, path));
      if (await _buildStep.canRead(id)) {
        try {
          return utf8.decode(await _buildStep.readAsBytes(id));
        } on FormatException {
          return null;
        }
      }
    }
    return null;
  }
}
