import 'package:build/build.dart';
import 'package:spring_core_dart/core.dart' show StandardEnvironment;
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_properties.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_look.dart';

/// The configuration that the page of a Flutter app (`web/index.html`) and
/// the hashes of its scripts are made from.
///
/// The page is one for every start in a browser. It has the look of the
/// app's own files, whatever their profile, and of the packages' files that a
/// start in a browser reads: a theme the app imports, but not the
/// `neon-light.yml` beside it, nor the `application-dev.yml` of a library.
/// Where two of them disagree, the one such a start takes wins
/// ([WebPageLook]). Its title, description and settings are those of a
/// released app ([page]).
final class WebPageConfiguration {
  WebPageConfiguration._(this.texts, this.environment, this._look);

  /// The configuration of the app of [buildStep], whose own files of
  /// `lib/resources/` are [own], by path; those of the packages it reaches
  /// are found in their [directories].
  static Future<WebPageConfiguration> of(
    BuildStep buildStep,
    Map<String, String> own, {
    PackageDirectories? directories,
  }) async {
    final files = await ConfigFiles.of(
      buildStep,
      own,
      directories: directories,
      root: 'lib',
    );
    final texts = files.ofEveryProfile.files;
    StandardEnvironment? environment;
    try {
      environment = readPlatformEnvironment(texts, profiles: const ['web']);
    } on Exception {
      environment = null; // the config's own reading reports it
    }
    return WebPageConfiguration._(
      texts,
      environment,
      WebPageLook(files),
    );
  }

  /// The text of each file some start reads, by path below `lib/resources/`:
  /// what `readPlatformEnvironment` reads as a start does.
  final Map<String, String> texts;

  /// What a start in a browser reads of them, in any build mode (the
  /// profile `web`): the headers of `web/_headers`. `null` when they cannot
  /// be read.
  final StandardEnvironment? environment;

  final WebPageLook _look;

  /// What a released app reads of them in a browser (the profiles `web` and
  /// `release`): the title, the description and the settings of the page.
  /// `null` when they cannot be read, and [unreadable] says why.
  StandardEnvironment? get page => _look.environment;

  /// Why a released app cannot read them in a browser; `null` when it can.
  String? get unreadable => _look.unreadable;

  /// The properties of the look as written, those that win after those they
  /// win over.
  List<ConfigProperty> properties(KeysDiagnostics diagnostics) =>
      _look.properties(diagnostics);

  /// The themes of the look, with the values of the placeholders the files
  /// give (`${brand.color}`); `null` when there are none.
  ThemeSet? themes(KeysDiagnostics diagnostics) =>
      ThemeSet.read(_look.resolved(diagnostics), diagnostics);
}
