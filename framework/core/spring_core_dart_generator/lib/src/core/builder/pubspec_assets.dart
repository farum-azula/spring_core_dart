import 'package:path/path.dart' as p;

/// What the `pubspec.yaml` of a package puts into a Flutter app, by the
/// rules of Flutter's tool: the files and folders under `flutter: assets:`
/// (and those of its `deferred-components:`), the files of its `fonts:` and
/// its `shaders:`.
///
/// ```dart
/// // flutter:
/// //   assets:
/// //     - assets/images/
/// final assets = PubspecAssets.of(loadYaml(pubspec));
/// assets.declares('assets/images/logo.png'); // true
/// assets.declares('assets/images/2.0x/logo.png'); // true, its variant
/// assets.declares('assets/images/icons/star.png'); // false, a subfolder
/// ```
///
/// An entry is a URI, as Flutter reads it: `assets/my%20art/` is the folder
/// `assets/my art/` and `./assets/a.png` is `assets/a.png`. The `path:` of a
/// map entry (`- path: assets/x/`, with `flavors:`) is taken as written.
final class PubspecAssets {
  /// The assets of [pubspec], as `loadYaml` parsed it; none without a
  /// `flutter:` section.
  factory PubspecAssets.of(Object? pubspec) {
    final flutter = pubspec is Map ? pubspec['flutter'] : null;
    if (flutter is! Map) {
      return const PubspecAssets._({});
    }
    return PubspecAssets._({
      ..._keys(flutter['assets']),
      ..._keys(flutter['shaders']),
      for (final component in _items(flutter['deferred-components']))
        if (component is Map) ..._keys(component['assets']),
      for (final family in _items(flutter['fonts']))
        if (family is Map)
          for (final font in _items(family['fonts']))
            if (font is Map) ..._keys([font['asset']]),
    });
  }

  const PubspecAssets._(this._entries);

  // The entries as keys of the app's bundle; a folder ends with `/`.
  final Set<String> _entries;

  /// Whether an entry names the file [key], the folder it is directly in,
  /// or the image it is a variant of (`assets/2.0x/a.png` of
  /// `assets/a.png`).
  bool declares(String key) =>
      _names(key) ||
      switch (_imageOf(key)) {
        final image? => _names(image),
        null => false,
      };

  /// The image the file [key] comes with as its variant, when nothing but
  /// the entry of the image's folder declares it: a folder brings the
  /// variants of the images directly in it, so that image has to be there.
  /// `null` for any other file.
  String? imageOfVariant(String key) {
    final image = _imageOf(key);
    return image == null || _names(key) || declaresFile(image) ? null : image;
  }

  bool _names(String key) =>
      declaresFile(key) || _entries.contains(_folderOf(key));

  /// Whether an entry names the file [key] itself, not only its folder.
  bool declaresFile(String key) => _entries.contains(key);

  /// Whether an entry is the folder [folder] (`assets/images/`) or below
  /// it.
  bool declaresBelow(String folder) =>
      _entries.any((entry) => entry.startsWith(folder));

  /// Whether the name of a folder says that it holds the variants of the
  /// images beside it for a pixel ratio (`2.0x`, `3x`).
  static bool isVariantFolder(String name) => _variantFolder.hasMatch(name);

  static final _variantFolder = RegExp(r'^\d+(\.\d*)?x$');

  /// Whether [key] is a file Flutter's tool adds to an app by itself.
  static bool isAddedByFlutter(String key) => _addedByFlutter.contains(key);

  static const _addedByFlutter = {
    'AssetManifest.bin',
    'AssetManifest.bin.json',
    'AssetManifest.json',
    'FontManifest.json',
    'NOTICES',
    'NOTICES.Z',
    'NativeAssetsManifest.json',
    'fonts/MaterialIcons-Regular.otf',
    'shaders/ink_sparkle.frag',
    'shaders/stretch_effect.frag',
  };

  /// The entry that declares [key], as the build tells to add it:
  /// `assets/images/` for `assets/images/logo.png`, the file itself at the
  /// root of the package, a folder (`assets/images/`) as it is.
  static String entryFor(String key) =>
      key.endsWith('/') || !key.contains('/') ? key : _folderOf(key);

  static String _folderOf(String key) => '${p.url.dirname(key)}/';

  // The image [key] is a variant of; `null` when it is in no such folder.
  static String? _imageOf(String key) {
    final folder = p.url.dirname(key);
    return isVariantFolder(p.url.basename(folder))
        ? p.url.normalize(
            p.url.join(p.url.dirname(folder), p.url.basename(key)),
          )
        : null;
  }

  static Iterable<Object?> _items(Object? list) =>
      list is List ? list : const [];

  static Iterable<String> _keys(Object? entries) => [
    for (final entry in _items(entries))
      ?switch (entry) {
        final String uri => _keyOf(Uri.tryParse(uri)),
        {'path': final String path} => _keyOf(
          Uri(pathSegments: path.split('/')),
        ),
        _ => null,
      },
  ];

  static String? _keyOf(Uri? uri) {
    if (uri == null || uri.path.isEmpty) {
      return null;
    }
    final path = uri.normalizePath().path.replaceAll(RegExp('//+'), '/');
    try {
      return Uri.decodeFull(path);
    } on FormatException {
      return path;
    } on ArgumentError {
      return path;
    }
  }
}
