// Where a bundled asset is for native code on each platform: Flutter's
// flutter_assets layouts, without copying.
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter/spring_boot_starter_flutter.dart';
import 'package:spring_boot_starter_flutter/src/asset_web_url.dart';

void main() {
  const key = 'assets/models/gemma.task';

  test('iOS: in App.framework next to the executable', () {
    expect(
      (AssetLocation.of(
        key,
        operatingSystem: 'ios',
        executable: '/var/containers/Bundle/Application/X/Runner.app/Runner',
      ) as AssetFile).path,
      '/var/containers/Bundle/Application/X/Runner.app/Frameworks/'
      'App.framework/flutter_assets/assets/models/gemma.task',
    );
  });

  test("macOS: in the bundle's App.framework resources", () {
    expect(
      (AssetLocation.of(
        key,
        operatingSystem: 'macos',
        executable: '/Applications/Cards.app/Contents/MacOS/Cards',
      ) as AssetFile).path,
      '/Applications/Cards.app/Contents/Frameworks/App.framework/Resources/'
      'flutter_assets/assets/models/gemma.task',
    );
  });

  test('Windows and Linux: data/ next to the executable', () {
    expect(
      (AssetLocation.of(
        key,
        operatingSystem: 'windows',
        executable: r'C:\Program Files\Cards\cards.exe',
      ) as AssetFile).path,
      r'C:\Program Files\Cards\data\flutter_assets\assets\models\gemma.task',
    );
    expect(
      (AssetLocation.of(
        key,
        operatingSystem: 'linux',
        executable: '/opt/cards/cards',
      ) as AssetFile).path,
      '/opt/cards/data/flutter_assets/assets/models/gemma.task',
    );
  });

  test("Android: an asset of the APK; the web: the asset's URL", () {
    expect(
      (AssetLocation.of(key, operatingSystem: 'android') as AndroidAsset).name,
      'flutter_assets/assets/models/gemma.task',
    );
    final url = Uri.parse('https://cards.example/app/assets/$key');
    expect(
      (AssetLocation.of(
        key,
        operatingSystem: 'web',
        webUrl: url,
      ) as AssetUrl).url,
      url,
    );
    expect(
      () => AssetLocation.of(key, operatingSystem: 'fuchsia'),
      throwsUnsupportedError,
    );
  });

  group('the URL on the web', () {
    // The engine's getAssetUrl as Flutter 3.50 has it: under assetBase and
    // assets/, encoded once more. The browser test runs the real one.
    String Function(String) engine([String assetBase = '']) =>
        (encoded) => Uri.encodeFull('${assetBase}assets/$encoded');

    String url(String key, String page, [String assetBase = '']) =>
        resolveWebAssetUrl(
          key,
          documentBase: Uri.parse(page),
          engineAssetUrl: engine(assetBase),
        ).toString();

    test('the engine is given the key encoded as the framework sends it', () {
      final asked = <String>[];
      resolveWebAssetUrl(
        'assets/my file #1?.task',
        documentBase: Uri.parse('https://cards.example/'),
        engineAssetUrl: (encoded) {
          asked.add(encoded);
          return encoded;
        },
      );
      expect(asked, ['assets/my%20file%20%231%3F.task']);
    });

    test('a deep link resolves against the base, not the page path', () {
      // document.baseURI of /catalog/42 under <base href="/">.
      expect(
        url(key, 'https://cards.example/'),
        'https://cards.example/assets/assets/models/gemma.task',
      );
      // An app below a path: <base href="/shop/">.
      expect(
        url(key, 'https://cards.example/shop/'),
        'https://cards.example/shop/assets/assets/models/gemma.task',
      );
      // No <base>: the page itself, its last segment dropped.
      expect(
        url(key, 'https://cards.example/shop/index.html?x=1#/catalog'),
        'https://cards.example/shop/assets/assets/models/gemma.task',
      );
    });

    test('an absolute or a root-relative assetBase wins over the page', () {
      expect(
        url(key, 'https://cards.example/shop/', 'https://cdn.example/v2/'),
        'https://cdn.example/v2/assets/assets/models/gemma.task',
      );
      expect(
        url(key, 'https://cards.example/shop/', '/static/'),
        'https://cards.example/static/assets/assets/models/gemma.task',
      );
    });

    test('spaces, # and ? stay in the file name, encoded twice', () {
      // The built file is assets/my%20file%20%231%3F.task: the server
      // decodes the request once.
      final address = Uri.parse(
        url('assets/my file #1?.task', 'https://cards.example/'),
      );
      expect(
        address.toString(),
        'https://cards.example/assets/assets/my%2520file%2520%25231%253F.task',
      );
      expect(address.hasQuery, isFalse);
      expect(address.hasFragment, isFalse);
      expect(address.pathSegments.last, 'my%20file%20%231%3F.task');
    });
  });

  test('an AssetResource on this machine', () {
    final location = AssetResource(key).nativeLocation();
    expect(location, isA<AssetFile>());
    expect((location as AssetFile).path, endsWith('gemma.task'));
  });
}
