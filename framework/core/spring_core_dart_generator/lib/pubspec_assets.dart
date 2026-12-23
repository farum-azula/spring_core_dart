/// What the `pubspec.yaml` of a package puts into a Flutter app, without
/// the analyzer: the language server checks the `asset:` locations of an
/// open file with the rules the build checks them with, so the editor and
/// the build agree.
library;

export 'package:spring_core_dart_generator/src/core/builder/pubspec_assets.dart'
    show PubspecAssets;
