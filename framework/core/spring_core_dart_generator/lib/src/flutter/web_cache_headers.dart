import 'package:spring_core_dart/core.dart'
    show ChronoUnit, ConversionException, DurationStyle, PropertyResolver;
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';

/// The rules of the app's `web/_headers` ([WebHeadersFile]; its
/// `! Cache-Control` lines are Cloudflare's) from Spring Boot's
/// `spring.web.resources.cache.cachecontrol.*`: how long browsers keep the
/// files of a Flutter web build.
///
/// A Flutter web build names its files without a hash (`index.html`,
/// `main.dart.js`, `main.dart.wasm`, `flutter_bootstrap.js`, the asset
/// manifests): a browser that kept them would run an old build, so they
/// are asked again (`no-cache`). The app's own images and fonts under
/// `/assets/` change seldom and may be kept: they get the `Cache-Control`
/// the keys build, as Spring's `CacheControl` builds it for a server's
/// static resources. The assets without a hash that change with every
/// build ([changingAssets]) are asked again. Written by hand, a file
/// either asked for everything again (every open downloaded all the
/// images) or kept an old build.
///
/// Each rule takes off what the rules before it set (`! Cache-Control`),
/// so of the rules that match a file the last one has the last word: `/*`
/// first, then `/assets/*`, then the assets that change
/// ([HeadersRule.level]). [WebHeadersFile] writes them into the app's own
/// rules of these patterns, and into a block where the app has none.
///
/// Spring has no counterpart: a Spring Boot server sends the header itself.
abstract final class WebCacheHeaders {
  /// The keys the header is made from, as Spring Boot names them.
  static const prefix = 'spring.web.resources.cache.cachecontrol';

  /// Where the lines of the rules come from, as the file's comment names
  /// it.
  static const source = '$prefix.*';

  /// The assets of a Flutter web build that have no hash in their names
  /// and change with every build, asked again as the page is: the asset
  /// manifests, the fonts' manifest, the licences, flutter_scene's shader
  /// manifests, the engine's shaders, the icon fonts Flutter cuts to the
  /// icons the app uses and the app's resources read at run time.
  static const changingAssets = [
    '/assets/AssetManifest*',
    '/assets/FontManifest.json',
    '/assets/NOTICES',
    '/assets/*/manifest.json',
    '/assets/shaders/*',
    // Flutter cuts the icon fonts to the icons the app uses, under the same
    // name every build: a new icon would show as a box from a kept one.
    '/assets/fonts/MaterialIcons-Regular.otf',
    '/assets/packages/cupertino_icons/*',
    // The app's resources not embedded in its code (`lib/resources/`, read
    // through `resources:`): Markdown pages, messages, the generated search
    // index. No hash, and they change with the content: a kept one would
    // show last week's page after a deploy.
    '/assets/lib/resources/*',
  ];

  /// The `Cache-Control` value of the app's assets that the keys of
  /// [properties] build, as Spring Boot's `Cachecontrol.toHttpCacheControl`
  /// does: `no-store`, else `no-cache`, else `max-age`, then the other
  /// directives, in the order of Spring's `CacheControl`
  /// (`max-age=2592000, public`). A duration without a unit is seconds, as
  /// Spring Boot reads these keys. `null` when none of them makes a
  /// directive. A value that cannot be read goes to [problem] and counts
  /// as not set.
  static String? cacheControl(
    PropertyResolver properties, {
    required void Function(String message) problem,
  }) {
    bool flag(String key) {
      final name = '$prefix.$key';
      try {
        return properties.getPropertyAs<bool>(name) ?? false;
      } on ConversionException {
        problem('$name is true or false, not ${properties.getProperty(name)}.');
        return false;
      }
    }

    Duration? duration(String key) {
      final name = '$prefix.$key';
      final text = properties.getProperty(name)?.trim();
      if (text == null || text.isEmpty) {
        return null;
      }
      try {
        return DurationStyle.parse(text, unit: ChronoUnit.seconds);
      } on FormatException {
        problem('$name is a duration (30d, 3600, PT1H), not $text.');
        return null;
      }
    }

    // Each read once, so each problem is told once.
    final noStore = flag('no-store');
    final noCache = flag('no-cache');
    final maxAge = duration('max-age');
    final mustRevalidate = flag('must-revalidate');
    final noTransform = flag('no-transform');
    final cachePublic = flag('cache-public');
    final cachePrivate = flag('cache-private');
    final proxyRevalidate = flag('proxy-revalidate');
    final sMaxAge = duration('s-max-age');
    final staleIfError = duration('stale-if-error');
    final staleWhileRevalidate = duration('stale-while-revalidate');
    final directives = [
      // One of the three starts the header, no-store first.
      if (noStore)
        'no-store'
      else if (noCache)
        'no-cache'
      else if (maxAge != null)
        'max-age=${maxAge.inSeconds}',
      if (mustRevalidate) 'must-revalidate',
      if (noTransform) 'no-transform',
      if (cachePublic) 'public',
      if (cachePrivate) 'private',
      if (proxyRevalidate) 'proxy-revalidate',
      if (sMaxAge != null) 's-maxage=${sMaxAge.inSeconds}',
      if (staleIfError != null) 'stale-if-error=${staleIfError.inSeconds}',
      if (staleWhileRevalidate != null)
        'stale-while-revalidate=${staleWhileRevalidate.inSeconds}',
    ];
    return directives.isEmpty ? null : directives.join(', ');
  }

  /// The rules of the assets' [cacheControl]: everything `no-cache`, the
  /// assets [cacheControl], the [changingAssets] `no-cache` again.
  static List<HeadersRule> rules(String cacheControl) {
    HeadersRule rule(String path, String value, int level) => HeadersRule(
      path,
      [
        (text: '! Cache-Control', source: source),
        (text: 'Cache-Control: $value', source: source),
      ],
      level: level,
    );
    return [
      rule('/*', 'no-cache', 0),
      rule('/assets/*', cacheControl, 1),
      for (final asset in changingAssets) rule(asset, 'no-cache', 2),
    ];
  }
}
