/// Where a bundled asset is for native code, without copying it: a file
/// of the installed app, an asset of the Android package, or a URL on the
/// web. For a native library that only opens a path (a model engine, a
/// bundled SQLite database, PDFium).
sealed class AssetLocation {
  const AssetLocation();

  /// Where the asset [key] is on [operatingSystem] (`Platform`'s name),
  /// for the app whose executable is [executable]; on the web the [webUrl]
  /// given, the finished URL the engine fetches the asset from.
  ///
  /// The layouts are Flutter's: `flutter_assets/` in `App.framework` on
  /// iOS and macOS, in `data/` next to the executable on Windows and
  /// Linux, in the APK's assets on Android.
  factory AssetLocation.of(
    String key, {
    required String operatingSystem,
    String executable = '',
    Uri? webUrl,
  }) {
    if (webUrl != null) {
      return AssetUrl(webUrl);
    }
    String parent(String path, String separator) {
      final at = path.lastIndexOf(separator);
      return at < 0 ? '' : path.substring(0, at);
    }

    switch (operatingSystem) {
      case 'android':
        return AndroidAsset('flutter_assets/$key');
      case 'ios':
        return AssetFile(
          '${parent(executable, '/')}/Frameworks/App.framework/'
          'flutter_assets/$key',
        );
      case 'macos':
        final contents = parent(parent(executable, '/'), '/');
        return AssetFile(
          '$contents/Frameworks/App.framework/Resources/flutter_assets/$key',
        );
      case 'windows':
        return AssetFile(
          '${parent(executable, r'\')}\\data\\flutter_assets\\'
          '${key.replaceAll('/', r'\')}',
        );
      case 'linux':
        return AssetFile('${parent(executable, '/')}/data/flutter_assets/$key');
      default:
        throw UnsupportedError(
          'No native location of assets on $operatingSystem',
        );
    }
  }
}

/// A file of the installed app: open it by [path].
final class AssetFile extends AssetLocation {
  /// The file at [path].
  const AssetFile(this.path);

  /// Its path.
  final String path;

  @override
  String toString() => 'AssetFile($path)';
}

/// An asset inside the Android package: open it with the
/// `AssetManager` by [name] (`openFd` needs the asset stored
/// uncompressed: `android { androidResources { noCompress += 'task' } }`).
final class AndroidAsset extends AssetLocation {
  /// The asset [name] of the APK.
  const AndroidAsset(this.name);

  /// Its name in the APK's assets (`flutter_assets/...`).
  final String name;

  @override
  String toString() => 'AndroidAsset($name)';
}

/// An asset of a web app: fetch it from [url].
final class AssetUrl extends AssetLocation {
  /// The asset at [url].
  const AssetUrl(this.url);

  /// Its URL.
  final Uri url;

  @override
  String toString() => 'AssetUrl($url)';
}
