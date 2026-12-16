import 'package:spring_boot_dart/spring_boot_dart.dart';

// The keys only the generator reads, when it writes the web build. They
// are described here for the editors (`spring_gen/spring_metadata.json` is
// read from every library of `lib/`) and bound by nothing: this file is
// outside the `@ComponentScan` of `properties/`, so no module binds it, and
// an application carries no code for a key it never reads at run time.

/// The headers the host sends with every file of the web build:
/// `spring.flutter.web.headers.*` and
/// `spring.flutter.web.content-security-policy`.
///
/// The generator reads the keys from the config files as the app reads
/// them in a browser (`application.*`, then `application-web.*` and the
/// profiles named there) when it writes the build, and writes them into
/// the rule of `/*` of the app's `web/_headers`, the headers file of
/// Cloudflare Pages, which `flutter build web` copies into the build: into
/// the app's own rule of `/*` when the file has one. The dev server of
/// `flutter run` sends them too, under its own
/// `spring.flutter.web.dev-server.*` keys. Nothing is written while none
/// is set. The class describes the keys for editors; it is abstract, so it
/// is no bean either.
///
/// ```yaml
/// # lib/resources/application-web.yaml
/// spring:
///   flutter:
///     web:
///       headers:
///         Strict-Transport-Security: max-age=31536000; includeSubDomains
///         X-Content-Type-Options: nosniff
///       content-security-policy: >-
///         default-src 'self'; script-src 'self' 'wasm-unsafe-eval'
///         https://www.gstatic.com; frame-ancestors 'none'
/// ```
@ConfigurationProperties('spring.flutter.web')
abstract final class FlutterWebHeadersProperties {
  /// A header the host sends with every file of the web build
  /// (`spring.flutter.web.headers.X-Content-Type-Options=nosniff`), and the
  /// dev server with every answer. The map merges across the config files,
  /// the more specific file winning per header; an empty value leaves the
  /// header out. Default: none. Read by the generator.
  Map<String, String>? headers;

  /// The page's Content Security Policy, sent with every file of the web
  /// build as `Content-Security-Policy`, and by the dev server. The build
  /// adds the hashes of the scripts it writes into `web/index.html` to the
  /// policy's `script-src` (made from `default-src` when the policy has
  /// none), so they run. Setting it and
  /// `headers.Content-Security-Policy` both fails the build. Default:
  /// none. Read by the generator.
  String? contentSecurityPolicy;

  /// Whether `content-security-policy` is sent as
  /// `Content-Security-Policy-Report-Only`: the browser reports what the
  /// policy would block and blocks nothing, a way to try a policy on the
  /// live site first. Default: `false`, the policy is enforced. Read by
  /// the generator.
  bool? contentSecurityPolicyReportOnly;
}

/// The page loader of the web build, `spring.flutter.web.loader.*`: what
/// the browser shows from the first byte of the page until the Flutter
/// splash paints, written into `web/index.html` from the `splash` of the
/// active theme.
///
/// The generator reads the keys from the config files as the app reads
/// them in a browser (`application.*`, then `application-web.*` and the
/// profiles named there) when it writes the page; a value it cannot use
/// fails the build. The class describes the keys for editors; it is
/// abstract, so it is no bean either.
///
/// ```yaml
/// # lib/resources/application-web.yaml
/// spring:
///   flutter:
///     web:
///       loader:
///         zoom: allowed   # not set: locked
/// ```
@ConfigurationProperties('spring.flutter.web.loader')
abstract final class FlutterWebLoaderProperties {
  /// Whether the browser zooms the page while the loader shows. A zoom
  /// made over the loader (a pinch, ⌘ or Ctrl with the wheel, ⌘ or Ctrl
  /// with + and -) stays on the page after Flutter starts, and Flutter
  /// takes those gestures for itself, so the same gesture cannot undo it.
  /// `locked` (the default) makes the loader's script cancel them while
  /// the loader is in the page, and nothing after; ⌘0 or Ctrl+0 still
  /// resets. `allowed` writes the script without the lock. The script's
  /// hash, which the build adds to the policies it writes, differs between
  /// the two. Read by the generator.
  WebLoaderZoom zoom = WebLoaderZoom.locked;
}

/// Whether the browser zooms the page while the page loader shows
/// (`spring.flutter.web.loader.zoom`).
enum WebLoaderZoom {
  /// The loader's script cancels the zoom gestures (a pinch, ⌘ or Ctrl
  /// with the wheel, ⌘ or Ctrl with + and -) while the loader is in the
  /// page, and nothing after; ⌘0 or Ctrl+0 still resets.
  locked,

  /// The browser zooms the page over the loader too; a zoom made then
  /// stays after Flutter starts.
  allowed,
}
