import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:spring_boot_starter_flutter/src/asset_web_url.dart';

// The browser: no executable, assets are URLs under the page's base and
// the engine's asset manager.

@JS('document.baseURI')
external String get _documentBase;

/// The operating system's name.
String get operatingSystem => 'web';

/// The running executable.
String get executable => '';

/// The URL the engine fetches the asset [key] from.
Uri? webAssetUrl(String key) => resolveWebAssetUrl(
  key,
  documentBase: Uri.parse(_documentBase),
  engineAssetUrl: ui_web.assetManager.getAssetUrl,
);
