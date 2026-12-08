/// The URL a Flutter web app fetches the asset [key] from, the way the
/// engine does it.
///
/// The framework percent-encodes the key before it asks the engine
/// (`PlatformAssetBundle`); [engineAssetUrl]
/// (`ui_web.assetManager.getAssetUrl`) puts it under the engine's
/// `assetBase` and `assets/`, swaps in a content-hashed name when the build
/// has one, and encodes it once more, because the built files keep
/// percent-encoded names. A relative result is resolved against
/// [documentBase] (`document.baseURI`, which follows `<base href>`, not the
/// address of a deep link).
///
/// Internal to the starter.
Uri resolveWebAssetUrl(
  String key, {
  required Uri documentBase,
  required String Function(String encodedKey) engineAssetUrl,
}) => documentBase.resolve(engineAssetUrl(Uri(path: Uri.encodeFull(key)).path));
