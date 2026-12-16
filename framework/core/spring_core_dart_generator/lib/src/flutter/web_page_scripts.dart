import 'package:build/build.dart';
import 'package:spring_core_dart/core.dart' show StandardEnvironment;
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/web_loader_zoom.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_part.dart';
import 'package:spring_core_dart_generator/src/flutter/web_wasm_allow_list.dart';
import 'package:spring_core_dart_generator/src/packages.dart';

/// What the Content-Security-Policy of a Flutter app's page must allow in
/// `script-src` for the scripts the build writes into `web/index.html`.
///
/// The policy allows an inline script by the hash of exactly the text
/// between its tags ([WebPageHead.hashOf]), so the page and the policy must
/// agree to the byte. The development server's policy and the one the
/// build writes into `web/_headers` both take [sources], so they allow the
/// same scripts.
abstract final class WebPageScripts {
  /// The `'sha256-...'` hashes and origins the scripts of the page of
  /// [buildStep]'s app need, from the config files [texts] of
  /// `lib/resources/` read as the page's builder reads them (with the
  /// files they import from the dependencies, the profile files after the
  /// files without one, as in a browser): the page
  /// loader's script when the app has a splash, with the lock of
  /// `spring.flutter.web.loader.zoom` or without it (or the script of
  /// `wasm-allow-list` without one), the swipe block's with
  /// `spring.flutter.web.page.swipe-to-close: false` (or a page part that
  /// keeps the page open), the pixel ratio block's with `max-pixel-ratio`,
  /// and what the packages' page parts need (Telegram's script and its
  /// early script). None for an app without `spring_boot_starter_flutter`.
  static Future<List<String>> sources(
    BuildStep buildStep,
    Map<String, String> texts,
  ) async {
    if (!await SpringKeyFiles.usesFlutterStarter(buildStep)) {
      return const [];
    }
    // With the files the config imports from the dependencies (a library's
    // theme), as the page's builder reads them.
    final all = await SpringKeyFiles.withImports(buildStep, texts);
    final diagnostics = KeysDiagnostics();
    final set = ThemeSet.read(
      SpringKeyFiles.readProperties(all, diagnostics, profilesLast: true),
      diagnostics,
    );
    StandardEnvironment? environment;
    try {
      environment = readPlatformEnvironment(all, profiles: const ['web']);
    } on Exception {
      environment = null; // the config's own reading reports it
    }
    String? page(String key) {
      try {
        final value = environment
            ?.getProperty('spring.flutter.web.page.$key')
            ?.trim();
        return value == null || value.isEmpty ? null : value.toLowerCase();
      } on Exception {
        return null; // the config's own reading reports it
      }
    }

    final max = double.tryParse(page('max-pixel-ratio') ?? '');
    Map<String, bool>? wasmAllowList;
    try {
      wasmAllowList = environment == null
          ? null
          : WasmAllowList.read(
              environment,
              problem: (_) {}, // the page loader's builder reports it
            );
    } on Exception {
      wasmAllowList = null;
    }
    final parts = await WebPageParts.of(buildStep, environment, webPageParts);
    final keepsPageOpen = parts.any((p) => p.block?.keepsPageOpen ?? false);
    bool lockZoom;
    try {
      lockZoom = WebLoaderZoom.locked(
        environment,
        problem: (_) {}, // the page loader's builder reports it
      );
    } on Exception {
      lockZoom = true; // the config's own reading reports it
    }
    final loader = set != null && WebPageLoader.hasSplash(set)
        ? WebPageLoader.scriptFor(
            wasmAllowList: wasmAllowList,
            lockZoom: lockZoom,
          )
        : wasmAllowList == null
        ? null
        : WebPageLoader.wasmScript(wasmAllowList);
    return {
      for (final (part: _, :block) in parts) ...?block?.scriptSources,
      if (loader != null) WebPageHead.hashOf(loader),
      if (page('swipe-to-close') == 'false' || keepsPageOpen)
        WebPageHead.hashOf(WebPageHead.swipeScript),
      if (max != null && max >= 1)
        WebPageHead.hashOf(WebPageHead.pixelRatioScript(max)),
    }.toList();
  }
}
