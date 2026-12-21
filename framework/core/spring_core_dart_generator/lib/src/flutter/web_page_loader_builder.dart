import 'dart:convert';
import 'dart:io';

import 'package:build/build.dart' hide Resource;
import 'package:spring_core_dart/core.dart'
    show
        Environment,
        InsecureConnectionException,
        RemoteAddressPolicy,
        StandardEnvironment;
import 'package:spring_core_dart_generator/src/core/builder/build_download.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/web_cache_headers.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';
import 'package:spring_core_dart_generator/src/flutter/web_loader_zoom.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_part.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_scripts.dart';
import 'package:spring_core_dart_generator/src/flutter/web_wasm_allow_list.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:yaml/yaml.dart';

/// Reads and writes the files of the app's own directory (not `lib/`)
/// for [WebPageLoaderBuilder]: `web/index.html`, `web/_headers` and the
/// `web:` files of loaders. The disk by default; tests pass files held in
/// memory.
abstract interface class WebPageFiles {
  /// The text of [path] below the directory of [package], or `null`.
  Future<String?> read(BuildStep buildStep, String package, String path);

  /// Writes [content] to [path] below the directory of [package].
  Future<void> write(
    BuildStep buildStep,
    String package,
    String path,
    String content,
  );

  /// Deletes [path] below the directory of [package], when it is there.
  Future<void> delete(BuildStep buildStep, String package, String path);
}

final class _DiskPageFiles implements WebPageFiles {
  const _DiskPageFiles();

  @override
  Future<String?> read(BuildStep buildStep, String package, String path) async {
    final id = AssetId(package, path);
    // Read as an asset when the build sees it, so a change reruns the step.
    if (await buildStep.canRead(id)) {
      return await buildStep.readAsString(id);
    }
    final file = PackageDirectories.current.file(id);
    return file != null && file.existsSync() ? await file.readAsString() : null;
  }

  @override
  Future<void> write(
    BuildStep buildStep,
    String package,
    String path,
    String content,
  ) async {
    final file = PackageDirectories.current.file(AssetId(package, path));
    if (file == null) {
      log.warning(
        'The directory of package $package is not found in '
        '.dart_tool/package_config.json; $path is not written.',
      );
      return;
    }
    await file.writeAsString(content);
  }

  @override
  Future<void> delete(BuildStep buildStep, String package, String path) async {
    final file = PackageDirectories.current.file(AssetId(package, path));
    if (file != null && file.existsSync()) {
      await file.delete();
    }
  }
}

// A `web:` file a library ships with its theme, in `lib/resources/` of a
// dependency, when the app has none of that name.
Future<String?> _fromDependency(BuildStep buildStep, String path) async {
  final id = AssetId(buildStep.inputId.package, 'pubspec.yaml');
  if (!await buildStep.canRead(id)) {
    return null;
  }
  try {
    final pubspec = loadYaml(await buildStep.readAsString(id));
    final dependencies = pubspec is YamlMap ? pubspec['dependencies'] : null;
    if (dependencies is! YamlMap) {
      return null;
    }
    for (final name in dependencies.keys) {
      final asset = AssetId('$name', 'lib/resources/$path');
      if (await buildStep.canRead(asset)) {
        return await buildStep.readAsString(asset);
      }
    }
  } on YamlException {
    // The pubspec is the build's concern, not ours.
  }
  return null;
}

/// Writes the page loader of the active theme's `splash` into the app's
/// `web/index.html` (see [WebPageLoader]): a block between
/// `<!-- spring:loader:start -->` and `<!-- spring:loader:end -->`,
/// inserted after `<body>` when the markers are missing, rewritten on
/// every build and removed when the theme has no splash. The rest of the
/// file is never touched; a page that does not exist is not created.
///
/// `spring.flutter.web.page.wasm-allow-list` goes into the same block
/// ([WasmAllowList]): the splash's script passes it to Flutter's loader;
/// without a splash, the block has only a script that does.
/// `spring.flutter.web.loader.zoom` ([WebLoaderZoom]) says whether the
/// splash's script cancels the browser's zoom while the loader shows.
///
/// The headers of `spring.flutter.web.headers.*` and
/// `spring.flutter.web.content-security-policy` ([WebHeaders]) and the
/// cache rules of `spring.web.resources.cache.cachecontrol.*`
/// ([WebCacheHeaders]) go into `web/_headers`, the host's headers file
/// ([WebHeadersFile]): into the app's own rule of a pattern when it has
/// one, else into a block of rules, the file created when missing and the
/// lines removed when no key is set. A value it cannot use fails the build
/// and leaves the file as it is.
///
/// It runs for a package that depends on `spring_boot_starter_flutter`,
/// reads `lib/resources/` as the keys builder does, and never fails a
/// build for the splash: what it cannot use is a warning. A bad
/// `wasm-allow-list` or `loader.zoom` fails it.
///
/// Spring has no counterpart.
final class WebPageLoaderBuilder implements Builder {
  /// Creates the builder; [files] reads and writes the page (on disk
  /// unless given).
  /// [fetch] downloads a loader's `web:` address (the network unless
  /// given).
  WebPageLoaderBuilder({WebPageFiles? files, this.fetch})
    : _files = files ?? const _DiskPageFiles();

  final WebPageFiles _files;

  /// Downloads a loader's `web:` address; the network when `null`.
  final BuildFetch? fetch;

  /// The page the block goes into.
  static const pagePath = 'web/index.html';

  // `spring.remote.allow-insecure` of the application's files.
  static bool _allowInsecure(
    Map<String, String> texts,
    KeysDiagnostics diagnostics,
  ) {
    // The last value wins, a profile's over the file without one.
    final value =
        SpringKeyFiles.readProperties(
              texts,
              diagnostics,
              profilesLast: true,
            )
            .where((property) => property.name == RemoteAddressPolicy.property)
            .lastOrNull;
    return value?.value.trim().toLowerCase() == 'true';
  }

  // The copies of downloaded loaders, in the package's .dart_tool/.
  static String _cacheFolder(String package) {
    final pubspec = PackageDirectories.current.file(
      AssetId(package, 'pubspec.yaml'),
    );
    final root = pubspec?.parent.path ?? Directory.systemTemp.path;
    return '$root/.dart_tool/spring/loaders';
  }

  // No declared outputs, as for web_dev_config.yaml: the file lives
  // outside lib/ and is the app's own.
  @override
  Map<String, List<String>> get buildExtensions => const {r'$package$': []};

  @override
  Future<void> build(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    if (!await SpringKeyFiles.usesFlutterStarter(buildStep)) {
      return;
    }
    final page = await _files.read(buildStep, package, pagePath);
    if (page == null) {
      return;
    }
    final resources = await SpringBuilder.resources(buildStep, warn: false);
    final texts = await SpringKeyFiles.withImports(buildStep, {
      for (final MapEntry(:key, value: (:text, base64: _)) in resources.entries)
        key: ?text,
    });
    final diagnostics = KeysDiagnostics();
    final set = ThemeSet.read(
      SpringKeyFiles.readProperties(texts, diagnostics, profilesLast: true),
      diagnostics,
    );
    // Files the loaders name, read before the (synchronous) generation.
    final files = <String, String?>{};
    if (set != null) {
      final policy = RemoteAddressPolicy(
        allowInsecure: _allowInsecure(texts, diagnostics),
      );
      final groups = BuildHttpGroups.fromTexts(
        texts,
        problem: (message) => log.warning('The page loader: $message.'),
      );
      for (final (:path, :sha256) in WebPageLoader.webSources(set)) {
        if (WebPageLoader.isRemote(path)) {
          final Uri address;
          try {
            address = BuildDownload.address(
              path,
              property: 'spring.flutter.theme.loaders.*.web',
            );
            policy.check({'spring.flutter.theme.loaders.*.web': address});
          } on ArgumentError catch (error) {
            log.warning("A loader's web: ${error.message} ($path).");
            continue;
          } on InsecureConnectionException catch (error) {
            log.severe('The page loader: $error');
            continue;
          }
          final (:text, :problem) = await BuildDownload(
            cache: Directory(_cacheFolder(package)),
            fetch: fetch,
            allowInsecure: policy.allowInsecure,
            headers: groups.headersFor(address),
          ).read(address, sha256);
          if (problem != null) {
            log.warning('The page loader: $problem.');
          }
          files[path] = text;
          continue;
        }
        files[path] =
            await _files.read(buildStep, package, 'lib/resources/$path') ??
            await _files.read(buildStep, package, path) ??
            await _fromDependency(buildStep, path);
      }
    }
    final wasmAllowList = _wasmAllowList(texts);
    final block =
        (set == null
            ? null
            : WebPageLoader.generate(
                set,
                diagnostics,
                readFile: (path) => files[path],
                wasmAllowList: wasmAllowList,
                lockZoom: _lockZoom(texts),
              )) ??
        (wasmAllowList == null ? null : WebPageLoader.wasmBlock(wasmAllowList));
    final problems = <String>[];
    final loaded = WebPageLoader.apply(page, block, problem: problems.add);
    // The head and the manifest from spring.flutter.app.* and the theme.
    final app = _appText(texts);
    final colors = set == null
        ? null
        : WebPageLoader.pageColors(set, diagnostics);
    // The blocks of the packages' parts (Telegram's script), before the
    // swipe block, which one of them may require.
    final parts = await WebPageParts.of(
      buildStep,
      _browserEnvironment(texts),
      webPageParts,
    );
    final keepsPageOpen = parts.any((p) => p.block?.keepsPageOpen ?? false);
    final updated = loaded == null
        ? null
        : WebPageHead.translate(
            WebPageHead.pixelRatio(
              WebPageHead.swipe(
                WebPageParts.apply(
                  WebPageHead.html(
                    loaded,
                    title: app.title,
                    description: app.description,
                    themeColor: colors?.primary,
                    backgroundColor: colors?.surface,
                    darkThemeColor: colors?.darkPrimary,
                    darkBackgroundColor: colors?.darkSurface,
                  ),
                  parts,
                ),
                swipeToClose: app.swipeToClose && !keepsPageOpen,
              ),
              max: app.maxPixelRatio,
            ),
            translate: app.translate,
          );
    await _manifest(buildStep, package, app, colors);
    await _headersFile(buildStep, package, texts);
    // Theme errors are the typed keys' to report.
    diagnostics.warnings.forEach(log.warning);
    problems.forEach(log.warning);
    if (updated != null && updated != page) {
      await _files.write(buildStep, package, pagePath, updated);
      log.info(switch (block) {
        null =>
          'Removed the page loader from $pagePath: the active theme has '
              'no splash.',
        _ when set == null || !WebPageLoader.hasSplash(set) =>
          'Wrote ${WasmAllowList.property} into $pagePath.',
        _ => 'Wrote the page loader of the splash into $pagePath.',
      });
    }
  }

  // The configuration as the app reads it in a browser; `null` when it
  // cannot be read (its own builders say why).
  static Environment? _browserEnvironment(Map<String, String> texts) {
    try {
      return readPlatformEnvironment(texts, profiles: const ['web']);
    } on Exception {
      return null;
    }
  }

  // spring.flutter.web.page.wasm-allow-list as the app reads it in a
  // browser; a bad engine or value fails the build.
  static Map<String, bool>? _wasmAllowList(Map<String, String> texts) {
    try {
      return WasmAllowList.read(
        readPlatformEnvironment(texts, profiles: const ['web']),
        problem: (message) => log.severe('The page loader: $message'),
      );
    } on Exception {
      return null; // the config's own reading reports it
    }
  }

  // spring.flutter.web.loader.zoom as the app reads it in a browser; a
  // value that is neither `locked` nor `allowed` fails the build, and the
  // zoom stays locked.
  static bool _lockZoom(Map<String, String> texts) {
    try {
      return WebLoaderZoom.locked(
        readPlatformEnvironment(texts, profiles: const ['web']),
        problem: (message) => log.severe('The page loader: $message'),
      );
    } on Exception {
      return true; // the config's own reading reports it
    }
  }

  // spring.flutter.app.title and .description as the app reads them in a
  // browser; none when the config cannot be read (its own builders say
  // why).
  static ({
    String? title,
    String? description,
    bool swipeToClose,
    double? maxPixelRatio,
    bool translate,
  })
  _appText(
    Map<String, String> texts,
  ) {
    try {
      final environment = readPlatformEnvironment(
        texts,
        profiles: const ['web'],
      );
      String? value(String key) {
        final text = environment.getProperty(key)?.trim();
        return text == null || text.isEmpty ? null : text;
      }

      return (
        title: value('spring.flutter.app.title'),
        description: value('spring.flutter.app.description'),
        swipeToClose:
            value('spring.flutter.web.page.swipe-to-close')?.toLowerCase() !=
            'false',
        maxPixelRatio: switch (double.tryParse(
          value('spring.flutter.web.page.max-pixel-ratio') ?? '',
        )) {
          final max? when max >= 1 => max,
          _ => null,
        },
        translate:
            value('spring.flutter.web.page.translate')?.toLowerCase() !=
            'false',
      );
    } on Exception {
      return (
        title: null,
        description: null,
        swipeToClose: true,
        maxPixelRatio: null,
        translate: true,
      );
    }
  }

  // web/_headers from spring.flutter.web.headers.*,
  // spring.flutter.web.content-security-policy and
  // spring.web.resources.cache.cachecontrol.* as the app reads them in a
  // browser; a value it cannot use fails the build and leaves the file as
  // it is.
  Future<void> _headersFile(
    BuildStep buildStep,
    String package,
    Map<String, String> texts,
  ) async {
    const path = WebHeadersFile.path;
    final StandardEnvironment environment;
    try {
      environment = readPlatformEnvironment(texts, profiles: const ['web']);
    } on Exception {
      return; // the config's own reading reports it
    }
    final problems = <String>[];
    // Every problem in one record, as the file stays as it is for all.
    void fail() => log.severe(
      [
        for (final problem in problems) '$path: $problem',
        '$path is left as it is.',
      ].join('\n'),
    );

    final cacheControl = WebCacheHeaders.cacheControl(
      environment,
      problem: problems.add,
    );
    var headerRules = const <HeadersRule>[];
    try {
      headerRules = await WebHeaders.rules(
        environment,
        scriptSources: () => WebPageScripts.sources(buildStep, texts),
      );
    } on BuildConfigException catch (e) {
      problems.add(e.message);
    }
    if (problems.isNotEmpty) {
      fail();
      return;
    }
    final rules = [
      ...headerRules,
      if (cacheControl != null) ...WebCacheHeaders.rules(cacheControl),
    ];
    final headers = await _files.read(buildStep, package, path);
    final updated = WebHeadersFile.apply(
      headers,
      rules,
      problem: problems.add,
      warning: (message) => log.warning('$path: $message'),
    );
    if (updated == null) {
      fail();
      return;
    }
    if (updated == (headers ?? '')) {
      return;
    }
    if (updated.isEmpty) {
      await _files.delete(buildStep, package, path);
      log.info(
        'Removed $path: it had only the lines the build wrote, and the '
        'configuration has none to write.',
      );
      return;
    }
    await _files.write(buildStep, package, path, updated);
    log.info(
      rules.isEmpty
          ? 'Removed the lines the build wrote from $path: the configuration '
                'has none to write.'
          : 'Wrote the headers of the configuration into $path.',
    );
  }

  Future<void> _manifest(
    BuildStep buildStep,
    String package,
    ({
      String? title,
      String? description,
      bool swipeToClose,
      double? maxPixelRatio,
      bool translate,
    })
    app,
    ({
      String primary,
      String surface,
      String? darkPrimary,
      String? darkSurface,
    })?
    colors,
  ) async {
    const path = 'web/manifest.json';
    final manifest = await _files.read(buildStep, package, path);
    if (manifest == null) {
      return;
    }
    final updated = WebPageHead.manifest(
      manifest,
      title: app.title,
      description: app.description,
      themeColor: colors?.primary,
      backgroundColor: colors?.surface,
    );
    if (updated == null) {
      log.warning('$path is no JSON object; it is left as it is.');
      return;
    }
    // Only a value of the configuration changes the file (not the layout).
    if (jsonEncode(jsonDecode(updated)) != jsonEncode(jsonDecode(manifest))) {
      await _files.write(buildStep, package, path, updated);
    }
  }
}
