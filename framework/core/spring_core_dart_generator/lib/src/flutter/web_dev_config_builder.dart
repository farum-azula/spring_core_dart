import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:build/build.dart' hide Resource;
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/spring_key_files.dart';
import 'package:spring_core_dart_generator/src/flutter/theme_references.dart';
import 'package:spring_core_dart_generator/src/flutter/typed_theme_keys.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_loader.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_part.dart';
import 'package:spring_core_dart_generator/src/flutter/web_wasm_allow_list.dart';
import 'package:spring_core_dart_generator/src/packages.dart';

/// Writes the Flutter web dev server's `web_dev_config.yaml` from the
/// `spring.flutter.web.*` properties in `lib/resources/`.
///
/// `flutter run -d chrome` and `-d web-server` serve the app on a random
/// port unless told otherwise, which breaks whatever needs a fixed origin:
/// a server's CORS list, the redirect back after an SSO login. Since
/// Flutter 3.38 the dev server reads `web_dev_config.yaml` in the project
/// directory (command-line flags still win), and nothing else configures
/// it. This builder writes that file from the application's own config.
///
/// It runs for every package that depends on the generator, pure Dart
/// servers too, so it never fails a build, and says nothing, unless the
/// app evidently uses the dev server's file: a config file it can read
/// without loading the config (any `.properties`, `.yml` or `.yaml` file
/// of `lib/resources/`, in any document, for any profile, and a file an
/// import names with a file hint, such as `resources:dev.conf[.yaml]` or
/// `resources:web.properties[encoding=iso-8859-1]` (a file that is not
/// UTF-8 is read only that way), its placeholders resolved with their
/// defaults or the files' values)
/// sets a `spring.flutter.web.*` key or `spring.flutter.security.web.mode`.
/// An import whose name has a placeholder only the running app resolves
/// (`resources:${ENV}.conf[.yaml]`) cannot be followed there, so keys only
/// that file sets do not count. Without such a key, the config is not
/// loaded at all: nothing is written, a file the builder generated before
/// is deleted, and nothing the config holds (an import, a placeholder, a
/// file that does not parse) is the builder's business; the app's own
/// start reports what is wrong. The one
/// exception is a config file that does not parse while a generated
/// `web_dev_config.yaml` exists: it may be the file with the keys, so the
/// config is loaded, and when the app reads that file the build fails and
/// the generated file is kept.
///
/// An app with such a key has its config read as the app reads it in a
/// browser: `application.*`, then `application-web.*` (the `web` platform
/// profile), the files of the profiles `spring.profiles.active` names
/// there and the files `spring.config.import` names (a `resources:` one
/// from `lib/resources/`), names matched the relaxed way. Environment
/// variables and `--dart-define` values do not count, so a placeholder
/// only they can resolve is unknown at build time: a profile name with one
/// in `spring.profiles.active`, `.include`, `.default` or `.group.*` is
/// left out, whatever else the name holds (`dev,${ENV}-eu` is read as
/// `dev`), in any form the app reads the key in
/// (`spring.profiles.group[my.prod]`, `spring.profiles[active]`),
/// `spring.profiles.validate` or `spring.main.cloud-platform` with
/// one is read as unset, an import location with one is not read (the
/// other entries of its `;` group are), and a document whose
/// `spring.config.activate.on-profile` or `.on-cloud-platform` has one is
/// skipped; each with a warning that names it, never a build error (a
/// default, `${APP_PROFILE:dev}`, is used). Where a key may be is still
/// checked: `spring.profiles.active` in `application-web.yaml` fails the
/// build whatever its value, as it fails the app's start. A placeholder in
/// `spring.flutter.security.web.mode`, as in a `spring.flutter.web.*`
/// value, must resolve at build time. A browser has no file system:
/// a `file:`, `configtree:` or `package:` import (or a plain absolute
/// path), with a wildcard or not, is not read from the build machine's
/// disk but skipped, `optional:` or not; when the properties give a file
/// to write, a warning names the first required one as written (the web
/// version would fail to start with it, as the app's own start reports).
/// An import the build cannot read (`asset:`, `http:`, `https:`, or a
/// `resources:` file missing from `lib/resources/`, which another package
/// may provide) is skipped silently, even a required one: it may exist at
/// run time.
///
/// ```yaml
/// # lib/resources/application-web.yaml
/// spring:
///   flutter:
///     web:
///       dev-server:
///         port: 5050
///         proxy:
///           - prefix: /api/
///             target: http://localhost:8080
/// ```
///
/// gives
///
/// ```yaml
/// # web_dev_config.yaml
/// server:
///   port: 5050
///   proxy:
///     - prefix: "/api/"
///       target: "http://localhost:8080"
/// ```
///
/// `spring.flutter.web.dev-server.content-security-policy` adds the page's
/// Content
/// Security Policy to the dev server's answers (the
/// `Content-Security-Policy` header, or `Content-Security-Policy-Report-Only`
/// with `content-security-policy-report-only=true`), so development runs
/// under the policy production sends. An app whose browser logs in by
/// itself (`spring.flutter.security.web.mode=spa`) gets a ready policy
/// when it sets none ([WebDevServerSettings.spaContentSecurityPolicy]):
/// its scripts and Flutter's only, no `eval`, connections to its own
/// origin, Flutter's CDN, the endpoints its login fetches that are known
/// at build time and the origins of
/// `spring.flutter.web.dev-server.content-security-policy-connect-src`, no
/// framing.
///
/// The file is not a declared build output: `build_runner` would overwrite
/// a hand-written file of that name, and delete one it once generated when
/// the builder stops writing it. The builder manages it itself, only ever
/// touching a file that starts with [marker]:
///
/// - properties set, no file or a generated one: the file is (re)written;
/// - properties set and a hand-written file: a build error asks to remove
///   one of them, the file is left alone;
/// - no properties and a generated file: the file is deleted;
/// - no properties and a hand-written file: nothing happens;
/// - invalid properties: a build error names the property, the file is
///   left as it is;
/// - a config file the app reads that does not parse, with a property set
///   in another file or a generated file: a build error, the file is left
///   as it is (without either, nothing happens);
/// - a required import a browser cannot read: as if it were not there
///   (above), with a warning when the file is written.
///
/// build_runner re-runs the step when a file of `lib/resources/` changes,
/// not when `web_dev_config.yaml` does (it is no build source): after
/// deleting the file, run `dart run build_runner clean` or touch a config
/// file to have it written again.
///
/// Spring has no equivalent: a Spring Boot web app's dev server is the
/// app itself (`server.port`).
final class WebDevConfigBuilder implements Builder {
  /// Creates the builder; [files] reads and writes `web_dev_config.yaml`
  /// (on disk in the package directory unless given; tests pass one held
  /// in memory).
  WebDevConfigBuilder({WebDevConfigFiles? files})
    : _files = files ?? const _DiskFiles();

  final WebDevConfigFiles _files;

  /// The file the Flutter tool reads: `web_dev_config.yaml` in the project
  /// directory.
  static const String fileName = webDevConfigFileName;

  /// The first line of a generated file; a file starting otherwise is
  /// hand-written and never changed or deleted.
  static const marker = '# GENERATED FILE - DO NOT MODIFY BY HAND.';

  /// The comment at the top of a generated file: [marker], then where the
  /// values come from and what to edit instead.
  static const header =
      '$marker\n'
      '#\n'
      '# Written by spring_core_dart_generator from the\n'
      '# spring.flutter.web.dev-server.* properties in lib/resources/\n'
      '# (application.yaml, application-web.yaml,\n'
      '# ...). Change those properties instead: this file is rewritten on\n'
      '# every build, and deleted when the properties are removed.\n'
      '# The Flutter tool reads it when it runs the web version\n'
      '# (flutter run -d chrome / -d web-server); --web-port and the other\n'
      '# flags still win over it.';

  /// The prefix of the properties read.
  static const String prefix = webDevServerPrefix;

  // No declared outputs (see the class documentation). `build_to: source`
  // makes build_runner run the step on every build whose inputs changed.
  @override
  Map<String, List<String>> get buildExtensions => const {r'$package$': []};

  @override
  Future<void> build(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    // The main builder warns about a file too large to embed; the app
    // does not read it, nor does this builder.
    final resources = await SpringBuilder.resources(buildStep, warn: false);
    final texts = {
      for (final MapEntry(:key, value: (:text, base64: _)) in resources.entries)
        key: ?text,
    };
    // Files that are not UTF-8: read only through an import that names
    // their encoding (`resources:dev.properties[encoding=iso-8859-1]`).
    final binary = {
      for (final MapEntry(:key, value: (:text, :base64)) in resources.entries)
        if (text == null && base64 != null) key: base64Decode(base64),
    };
    final existing = await _files.read(buildStep, package);
    final generated = existing != null && existing.startsWith(marker);
    final WebDevServerSettings? settings;
    try {
      settings = WebDevServerSettings.read(
        texts,
        generated: generated,
        binary: binary,
        scriptHashes: await _pageLoaderHashes(buildStep, texts),
      );
    } on BuildConfigException catch (e) {
      log.severe('$e\n$fileName is left as it is.');
      return;
    }
    if (settings == null) {
      if (generated) {
        await _files.delete(buildStep, package);
        log.info('Deleted $fileName: no $prefix.* property is set any more.');
      }
      return;
    }
    if (existing != null && !generated) {
      log.severe(
        '$fileName exists and was not generated, but $prefix.* properties '
        'are set in lib/resources/. Remove one of them: delete $fileName '
        'to have it generated from the properties (then run '
        '`dart run build_runner clean` or change a file in lib/resources/, '
        'as build_runner does not watch $fileName), or remove the '
        '$prefix.* properties to keep the hand-written file. The file is '
        'left as it is.',
      );
      return;
    }
    final content = '$header\n${settings.toYaml()}';
    if (content != existing) {
      await _files.write(buildStep, package, content);
    }
  }
}

// The hashes of the scripts the build writes into web/index.html, so the
// policy of spa mode lets them run: the page loader's when the app has a
// splash (or the script of `wasm-allow-list` without one), the swipe
// block's with `spring.flutter.web.page.swipe-to-close:
// false` (or a page part that keeps the page open), the pixel ratio
// block's with `max-pixel-ratio`, and what the packages' page parts need
// (Telegram's script and its early script).
Future<List<String>> _pageLoaderHashes(
  BuildStep buildStep,
  Map<String, String> texts,
) async {
  if (!await SpringKeyFiles.usesFlutterStarter(buildStep)) {
    return const [];
  }
  final diagnostics = KeysDiagnostics();
  final set = ThemeSet.read(
    SpringKeyFiles.readProperties(
      await SpringKeyFiles.withImports(buildStep, texts),
      diagnostics,
    ),
    diagnostics,
  );
  String? page(String key) {
    try {
      final value = readPlatformEnvironment(
        texts,
        profiles: const ['web'],
      ).getProperty('spring.flutter.web.page.$key')?.trim();
      return value == null || value.isEmpty ? null : value.toLowerCase();
    } on Exception {
      return null; // the config's own reading reports it
    }
  }

  final max = double.tryParse(page('max-pixel-ratio') ?? '');
  Map<String, bool>? wasmAllowList;
  try {
    wasmAllowList = WasmAllowList.read(
      readPlatformEnvironment(texts, profiles: const ['web']),
      problem: (_) {}, // the page loader's builder reports it
    );
  } on Exception {
    wasmAllowList = null;
  }
  Environment? environment;
  try {
    environment = readPlatformEnvironment(texts, profiles: const ['web']);
  } on Exception {
    environment = null;
  }
  final parts = await WebPageParts.of(buildStep, environment, webPageParts);
  final keepsPageOpen = parts.any((p) => p.block?.keepsPageOpen ?? false);
  return {
    for (final (part: _, :block) in parts) ...?block?.scriptSources,
    if (set != null && WebPageLoader.hasSplash(set))
      WebPageHead.hashOf(WebPageLoader.scriptFor(wasmAllowList: wasmAllowList))
    else if (wasmAllowList != null)
      WebPageHead.hashOf(WebPageLoader.wasmScript(wasmAllowList)),
    if (page('swipe-to-close') == 'false' || keepsPageOpen)
      WebPageHead.hashOf(WebPageHead.swipeScript),
    if (max != null && max >= 1)
      WebPageHead.hashOf(WebPageHead.pixelRatioScript(max)),
  }.toList();
}

/// Reads, writes and deletes the `web_dev_config.yaml` of a package for
/// [WebDevConfigBuilder].
abstract interface class WebDevConfigFiles {
  /// The content of the file of [package], or `null` when there is none.
  Future<String?> read(BuildStep buildStep, String package);

  /// Writes [content] to the file of [package].
  Future<void> write(BuildStep buildStep, String package, String content);

  /// Deletes the file of [package].
  Future<void> delete(BuildStep buildStep, String package);
}

// The file in the package's directory on disk (see [PackageDirectories]:
// the package's own directory, also in a workspace build).
final class _DiskFiles implements WebDevConfigFiles {
  const _DiskFiles();

  static io.File? _file(String package) => PackageDirectories.current.file(
    AssetId(package, WebDevConfigBuilder.fileName),
  );

  @override
  Future<String?> read(BuildStep buildStep, String package) async {
    final file = _file(package);
    return file != null && file.existsSync() ? await file.readAsString() : null;
  }

  @override
  Future<void> write(
    BuildStep buildStep,
    String package,
    String content,
  ) async {
    final file = _file(package);
    if (file == null) {
      log.warning(
        'The directory of package $package is not found in '
        '.dart_tool/package_config.json; ${WebDevConfigBuilder.fileName} '
        'is not written.',
      );
      return;
    }
    await file.writeAsString(content);
  }

  @override
  Future<void> delete(BuildStep buildStep, String package) async {
    final file = _file(package);
    if (file != null && file.existsSync()) {
      await file.delete();
    }
  }
}

/// One `spring.flutter.web.dev-server.proxy[n]` rule: requests whose path
/// starts with
/// `prefix` or matches `regex` go to `target`, the path rewritten by
/// `replace` when set.
typedef WebDevProxyRule = ({
  String target,
  String? prefix,
  String? regex,
  String? replace,
});

/// The dev server settings of the `spring.flutter.web.*` properties, the
/// content of `web_dev_config.yaml`.
final class WebDevServerSettings {
  WebDevServerSettings._({
    this.host,
    this.port,
    this.baseHref,
    this.certPath,
    this.certKeyPath,
    this.headers = const {},
    this.proxy = const [],
  });

  /// The Content Security Policy of an app whose browser logs in by itself
  /// (`spring.flutter.security.web.mode=spa`) and sets no
  /// `spring.flutter.web.dev-server.content-security-policy`: what Flutter's
  /// web
  /// engine needs and nothing more, plus [connectOrigins] for `fetch`.
  ///
  /// The builder passes as [connectOrigins] the origins the login fetches
  /// from that are known at build time: those of the
  /// `spring.security.oauth2.client.provider.*` URIs (issuer, token, user
  /// info, keys), the built-in endpoints of a registration of a common
  /// provider without its own provider section
  /// ([commonProviderEndpoints], Google's `https://www.googleapis.com`),
  /// the endpoints Google's and Microsoft's discovery documents name on
  /// other origins (`https://oauth2.googleapis.com`,
  /// `https://graph.microsoft.com`), and the origins listed in
  /// `spring.flutter.web.dev-server.content-security-policy-connect-src`. What
  /// another issuer's discovery document names on another origin is only
  /// known at run time: list it in that property, with the APIs the app
  /// calls.
  ///
  /// - scripts: the app's own and CanvasKit from Flutter's CDN
  ///   (`https://www.gstatic.com`; builds with `--no-web-resources-cdn`
  ///   need only `'self'`), WebAssembly allowed (`'wasm-unsafe-eval'`,
  ///   CanvasKit and Skwasm), no `eval` and no inline scripts;
  /// - styles: `'unsafe-inline'`, as Flutter's engine writes a `<style>`
  ///   element (a nonce would need a server that makes one per answer);
  /// - fonts: the fallback fonts of `https://fonts.gstatic.com`;
  /// - connections: the app's origin, the CDN and font host (the engine
  ///   fetches them) and [connectOrigins];
  /// - workers from the origin and `blob:` (Skwasm); images also from
  ///   `data:` and `blob:`;
  /// - no plugins, `<base>` and forms on the origin only, and no framing
  ///   by other sites (`frame-ancestors 'none'`, clickjacking).
  static String spaContentSecurityPolicy(
    Iterable<String> connectOrigins, {
    Iterable<String> scriptHashes = const [],
  }) {
    final connect = {
      "'self'",
      'https://www.gstatic.com',
      'https://fonts.gstatic.com',
      ...connectOrigins,
    };
    return [
      "default-src 'self'",
      [
        "script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com",
        ...scriptHashes,
      ].join(' '),
      "style-src 'self' 'unsafe-inline'",
      "img-src 'self' data: blob:",
      "font-src 'self' https://fonts.gstatic.com",
      'connect-src ${connect.join(' ')}',
      "worker-src 'self' blob:",
      "object-src 'none'",
      "base-uri 'self'",
      "form-action 'self'",
      "frame-ancestors 'none'",
    ].join('; ');
  }

  /// The endpoints the browser fetches for the common providers of
  /// `spring_boot_starter_oauth2_client` (its `CommonOAuth2Provider`), by
  /// provider id, each keyed by its provider property in the relaxed form
  /// (`tokenuri` for `token-uri`).
  ///
  /// A registration named after one (or with `provider=<id>`) uses those
  /// its provider section does not set, and none when the section has an
  /// `issuer-uri` (the endpoints are discovered). Token, keys and user
  /// info only: the authorization endpoint is navigated to, never
  /// fetched. Okta has no fixed address (its issuer is configured). A copy
  /// of the client's table, as the generator does not depend on the
  /// client; a test of the client compares the two.
  static const Map<String, Map<String, String>> commonProviderEndpoints = {
    'google': {
      'tokenuri': 'https://www.googleapis.com/oauth2/v4/token',
      'jwkseturi': 'https://www.googleapis.com/oauth2/v3/certs',
      'userinfouri': 'https://www.googleapis.com/oauth2/v3/userinfo',
    },
    'github': {
      'tokenuri': 'https://github.com/login/oauth/access_token',
      'userinfouri': 'https://api.github.com/user',
    },
    'facebook': {
      'tokenuri': 'https://graph.facebook.com/v2.8/oauth/access_token',
      'userinfouri': 'https://graph.facebook.com/me?fields=id,name,email',
    },
    'okta': <String, String>{},
    'apple': {
      'tokenuri': 'https://appleid.apple.com/auth/token',
      'jwkseturi': 'https://appleid.apple.com/auth/keys',
    },
  };

  /// `spring.flutter.web.dev-server.host`: the address to listen on
  /// (`localhost`,
  /// `0.0.0.0`).
  final String? host;

  /// `spring.flutter.web.dev-server.port`, from 0 to 65535 (0 picks a free
  /// port).
  final int? port;

  /// `spring.flutter.web.dev-server.base-href`: the path the app is served
  /// under,
  /// starting and ending with `/`.
  final String? baseHref;

  /// `spring.flutter.web.dev-server.https.cert-path`: the TLS certificate
  /// (PEM).
  final String? certPath;

  /// `spring.flutter.web.dev-server.https.cert-key-path`: its private key
  /// (PEM).
  final String? certKeyPath;

  /// `spring.flutter.web.dev-server.headers.<Name>=<value>`: headers added to
  /// every
  /// response of the dev server, with the Content Security Policy of
  /// `spring.flutter.web.dev-server.content-security-policy` (or the spa
  /// mode's).
  final Map<String, String> headers;

  /// `spring.flutter.web.dev-server.proxy[n].*`: requests forwarded to other
  /// servers.
  final List<WebDevProxyRule> proxy;

  /// The settings of the config [files] of `lib/resources/` (path below
  /// that directory to content; the files that are not UTF-8 as [binary],
  /// read only through an import that names their encoding, such as
  /// `resources:dev.properties[encoding=iso-8859-1]`), read for the `web`
  /// profile; `null` when
  /// there is nothing to write: no `spring.flutter.web.*` property is set
  /// and the browser does not log in by itself
  /// (`spring.flutter.security.web.mode=spa`).
  ///
  /// The files are only read as the app reads them when the app evidently
  /// uses the dev server's file: a config file read without loading them
  /// (any `.properties`, `.yml` or `.yaml` file of `lib/resources/`, and a
  /// file an import names with a file hint, `[.yaml]` or
  /// `[encoding=iso-8859-1]`) sets one of those keys.
  /// Otherwise the result is `null`, without a word, whatever the files
  /// hold: the builder runs for every package that depends on the
  /// generator, pure Dart servers too. [generated] tells that the package
  /// has a `web_dev_config.yaml` this builder wrote: then a config file
  /// that does not parse may be the one with the keys, so the files are
  /// read to report it, if the app reads it (and only that).
  ///
  /// A placeholder that only the running app can resolve (an environment
  /// variable, a `--dart-define`) in the keys that decide which files are
  /// read is unknown at build time: the files are read without what has
  /// one (a profile name, a `spring.profiles.validate` or
  /// `spring.main.cloud-platform` value, an import location; a document
  /// whose `spring.config.activate.*` guard has one is skipped), with a
  /// warning.
  ///
  /// [scriptHashes] are `'sha256-...'` sources the policy of spa mode
  /// allows in `script-src`: the page loader's script.
  ///
  /// Throws [BuildConfigException] for an invalid value and for a config
  /// file that does not parse or cannot be read.
  static WebDevServerSettings? read(
    Map<String, String> files, {
    bool generated = false,
    Map<String, Uint8List> binary = const {},
    Iterable<String> scriptHashes = const [],
  }) {
    final config = StaticBuildConfig(files, binary);
    if (config.moved.isNotEmpty) {
      final MapEntry(:key, value: file) = config.moved.entries.first;
      final rest = key.substring('spring.flutter.web.'.length);
      throw BuildConfigException(
        "$key (lib/resources/$file): the dev server's keys moved under "
        'spring.flutter.web.dev-server; write '
        'spring.flutter.web.dev-server.$rest.',
      );
    }
    if (!config.setsWebKeys && !(generated && config.unparsed.isNotEmpty)) {
      return null;
    }
    final reading = BuildConfigReading(files, binary, config);
    final StandardEnvironment environment;
    try {
      environment = reading.read();
    } on BuildConfigException {
      if (config.setsWebKeys || reading.unparsed) {
        rethrow;
      }
      log.fine(
        'The config files of lib/resources/ set no '
        '${WebDevConfigBuilder.prefix}.* property that can be read without '
        'loading them, and cannot be loaded at build time: '
        '${WebDevConfigBuilder.fileName} is not written.',
      );
      return null;
    }
    if (!config.setsWebKeys) {
      // Read only for the file that does not parse, which the app does
      // not read: nothing to write.
      return null;
    }
    reading.warnings.forEach(log.warning);
    final settings = _Reader(environment, scriptHashes).read();
    // Only an app with something to write hears of a required import a
    // browser cannot read.
    final unreadable = reading.unreadable;
    if (settings != null && unreadable != null) {
      log.warning(_notInBrowser(unreadable));
    }
    return settings;
  }

  // The warning for a required location of the file system or of a
  // package ([_BrowserResources]), which the app in a browser never
  // finds: the app's own start reports it there, the dev server's file is
  // right without it. [location] is written as in the config file, so
  // `optional:` before it makes it optional.
  static String _notInBrowser(String location) =>
      "spring.config.import: '$location' is read from the file system (or "
      "a package's files), which an app in a browser does not have: the web "
      'version would fail to start with it. Make the import optional '
      "('optional:$location') to read it on the other platforms only, or "
      'put the properties into a file of lib/resources/ and import that '
      'with resources:. ${WebDevConfigBuilder.fileName} is written without '
      'it.';

  static String _quoted(String value) => jsonEncode(value);

  /// The content of `web_dev_config.yaml` (without the header).
  String toYaml() {
    final out = StringBuffer('server:\n');
    if (host != null) {
      out.writeln('  host: ${_quoted(host!)}');
    }
    if (port != null) {
      out.writeln('  port: $port');
    }
    if (certPath != null) {
      out
        ..writeln('  https:')
        ..writeln('    cert-path: ${_quoted(certPath!)}')
        ..writeln('    cert-key-path: ${_quoted(certKeyPath!)}');
    }
    if (headers.isNotEmpty) {
      out.writeln('  headers:');
      headers.forEach((name, value) {
        out
          ..writeln('    - name: ${_quoted(name)}')
          ..writeln('      value: ${_quoted(value)}');
      });
    }
    if (proxy.isNotEmpty) {
      out.writeln('  proxy:');
      for (final rule in proxy) {
        final (:target, :prefix, :regex, :replace) = rule;
        out
          ..writeln(
            prefix != null
                ? '    - prefix: ${_quoted(prefix)}'
                : '    - regex: ${_quoted(regex!)}',
          )
          ..writeln('      target: ${_quoted(target)}');
        if (replace != null) {
          out.writeln('      replace: ${_quoted(replace)}');
        }
      }
    }
    if (baseHref != null) {
      out.writeln('  base-href: ${_quoted(baseHref!)}');
    }
    return out.toString();
  }
}

// Reads the settings from an environment the config files were loaded
// into, sources in precedence order.
final class _Reader {
  _Reader(this._environment, this._scriptHashes);

  final StandardEnvironment _environment;

  // Hashes of the inline scripts the app's page has (the page loader),
  // which the policy of spa mode allows.
  final Iterable<String> _scriptHashes;

  static final _web = ConfigurationPropertyName.of(WebDevConfigBuilder.prefix);

  static const _proxyFields = {'target', 'prefix', 'regex', 'replace'};

  // Each config source with its property names below spring.flutter.web.
  late final List<
    (EnumerablePropertySource<Object>, Map<ConfigurationPropertyName, String>)
  >
  _sources = [
    for (final source in _environment.propertySources)
      if (source is EnumerablePropertySource<Object> &&
          source is! ConfigurationPropertySourcesPropertySource)
        (
          source,
          {
            for (final MapEntry(key: name, value: keys)
                in ConfigurationPropertySources.propertyNames(source).entries)
              if (_web.isAncestorOf(name) && keys.isNotEmpty) name: keys.first,
          },
        ),
  ];

  WebDevServerSettings? read() {
    final spa = _spaMode();
    if (!spa && _sources.every((source) => source.$2.isEmpty)) {
      return null;
    }
    _warnUnknown();
    final certPath = _string('https.cert-path');
    final certKeyPath = _string('https.cert-key-path');
    if ((certPath == null) != (certKeyPath == null)) {
      final missing = certPath == null ? 'cert-path' : 'cert-key-path';
      throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.https.$missing is not set: HTTPS '
        'needs both https.cert-path and https.cert-key-path.',
      );
    }
    final settings = WebDevServerSettings._(
      host: _host(),
      port: _port(),
      baseHref: _baseHref(),
      certPath: certPath,
      certKeyPath: certKeyPath,
      headers: _withContentSecurityPolicy(_headers(), spa: spa),
      proxy: _proxy(),
    );
    if (settings.host == null &&
        settings.port == null &&
        settings.baseHref == null &&
        certPath == null &&
        settings.headers.isEmpty &&
        settings.proxy.isEmpty) {
      return null;
    }
    return settings;
  }

  // The value of [name] (below spring.flutter.web), placeholders resolved,
  // trimmed; `null` when not set.
  String? _string(String name) {
    final full = ConfigurationPropertyName.of(
      '${WebDevConfigBuilder.prefix}.$name',
    );
    for (final (source, _) in _sources) {
      final value = ConfigurationPropertySources.getProperty(source, full);
      if (value != null) {
        return _resolve(full.toString(), value, source);
      }
    }
    return null;
  }

  String _resolve(
    String name,
    Object value,
    AbstractPropertySource<Object> source,
  ) {
    try {
      return _environment.resolveRequiredPlaceholders('$value').trim();
    } on Exception catch (e) {
      throw BuildConfigException(
        "$name${_origin(source)}: '$value' cannot be resolved at build "
        'time ($e). The dev server is configured when the app is built, '
        'so only config files count, not --dart-define or environment '
        'variables.',
      );
    }
  }

  // ` (in lib/resources/application-web.yaml)` for a config file source.
  static String _origin(AbstractPropertySource<Object> source) =>
      configSourceOrigin(source.name);

  String? _host() {
    final host = _string('host');
    if (host != null && host.isEmpty) {
      throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.host is empty: give the address to '
        'listen on, such as localhost or 0.0.0.0.',
      );
    }
    return host;
  }

  int? _port() {
    final text = _string('port');
    if (text == null) {
      return null;
    }
    final port = int.tryParse(text);
    if (port == null || port < 0 || port > 65535) {
      throw BuildConfigException(
        "${WebDevConfigBuilder.prefix}.port: '$text' is not a port; use an "
        'integer from 0 to 65535 (0 picks a free port).',
      );
    }
    if (_browserBlockedPorts.contains(port)) {
      log.warning(
        '${WebDevConfigBuilder.prefix}.port: browsers refuse port $port '
        '(ERR_UNSAFE_PORT: it belongs to another protocol, such as SIP or '
        'IRC), so the app will not open in a browser; use another port, '
        'such as 8080.',
      );
    }
    return port;
  }

  // The ports Chrome, Edge, Brave, Firefox and Safari refuse to open
  // (Chromium's net/base/port_util.cc, the Fetch standard's "bad ports").
  static const _browserBlockedPorts = {
    1, 7, 9, 11, 13, 15, 17, 19, 20, 21, 22, 23, 25, 37, 42, 43, 53, 69, //
    77, 79, 87, 95, 101, 102, 103, 104, 109, 110, 111, 113, 115, 117, 119,
    123, 135, 137, 139, 143, 161, 179, 389, 427, 465, 512, 513, 514, 515,
    526, 530, 531, 532, 540, 548, 554, 556, 563, 587, 601, 636, 989, 990,
    993, 995, 1719, 1720, 1723, 2049, 3659, 4045, 4190, 5060, 5061, 6000,
    6566, 6665, 6666, 6667, 6668, 6669, 6679, 6697, 10080,
  };

  String? _baseHref() {
    final baseHref = _string('base-href');
    if (baseHref != null &&
        !(baseHref.startsWith('/') && baseHref.endsWith('/'))) {
      throw BuildConfigException(
        "${WebDevConfigBuilder.prefix}.base-href: '$baseHref' must start "
        "and end with '/', such as /app/.",
      );
    }
    return baseHref;
  }

  // Map entries merge across sources, the first source winning per name
  // (header names compared without case, as HTTP does).
  Map<String, String> _headers() {
    final headers = <String, String>{};
    final seen = <String>{};
    for (final (source, names) in _sources) {
      for (final MapEntry(key: name, value: key) in names.entries) {
        if (_field(name) != 'headers' || name.numberOfElements != 6) {
          continue;
        }
        final header = name.getElement(5);
        if (seen.add(header.toLowerCase())) {
          final value = source.getProperty(key);
          if (value != null) {
            headers[header] = _resolve(key, value, source);
          }
        }
      }
    }
    return headers;
  }

  // Whether the browser logs in by itself:
  // spring.flutter.security.web.mode=spa. A placeholder in it is resolved
  // at build time, as in the spring.flutter.web.* values: one only the
  // running app can resolve fails the build.
  bool _spaMode() {
    const property = 'spring.flutter.security.web.mode';
    final name = ConfigurationPropertyName.of(property);
    for (final (source, _) in _sources) {
      if (ConfigurationPropertySources.getProperty(source, name)
          case final value?) {
        return _resolve(property, value, source).toLowerCase() == 'spa';
      }
    }
    return false;
  }

  // [headers] with the Content Security Policy: the property's, else the
  // spa mode's default; a policy in headers.<Name> as well is an error.
  Map<String, String> _withContentSecurityPolicy(
    Map<String, String> headers, {
    required bool spa,
  }) {
    const enforced = 'Content-Security-Policy';
    const reportOnly = 'Content-Security-Policy-Report-Only';
    final policy = _string('content-security-policy');
    final reportOnlyText = _string('content-security-policy-report-only');
    final reportOnlyValue = switch (reportOnlyText?.toLowerCase()) {
      null || 'false' => false,
      'true' => true,
      _ => throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.content-security-policy-report-only: '
        "'$reportOnlyText' is not true or false.",
      ),
    };
    final existing = headers.keys.where(
      (name) =>
          name.toLowerCase() == enforced.toLowerCase() ||
          name.toLowerCase() == reportOnly.toLowerCase(),
    );
    if (policy != null && existing.isNotEmpty) {
      throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.content-security-policy and '
        '${WebDevConfigBuilder.prefix}.headers.${existing.first} are both '
        'set: keep one of them.',
      );
    }
    if (policy != null && policy.isEmpty) {
      throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.content-security-policy is empty: '
        "give the policy, such as default-src 'self'.",
      );
    }
    final connectSrc = _connectSrc();
    if (connectSrc != null && (policy != null || existing.isNotEmpty)) {
      final own = policy != null
          ? 'content-security-policy'
          : 'headers.${existing.first}';
      throw BuildConfigException(
        '${WebDevConfigBuilder.prefix}.content-security-policy-connect-src '
        'adds origins to the ready policy of spa mode, but the app sets its '
        'own (${WebDevConfigBuilder.prefix}.$own): put the origins into that '
        "policy's connect-src and remove the property.",
      );
    }
    if (connectSrc != null && !spa) {
      log.warning(
        '${WebDevConfigBuilder.prefix}.content-security-policy-connect-src '
        'is ignored: it adds origins to the ready policy of spa mode '
        '(spring.flutter.security.web.mode=spa) only.',
      );
    }
    final value =
        policy ??
        (spa && existing.isEmpty
            ? WebDevServerSettings.spaContentSecurityPolicy({
                ..._providerOrigins(),
                ...?connectSrc,
              }, scriptHashes: _scriptHashes)
            : null);
    if (value == null) {
      return headers;
    }
    return {...headers, reportOnlyValue ? reportOnly : enforced: value};
  }

  // spring.flutter.web.dev-server.content-security-policy-connect-src: a list
  // (YAML,
  // or comma-separated) from the first source that has it, as Spring Boot
  // binds lists; `null` when not set.
  List<String>? _connectSrc() {
    const field = 'contentsecuritypolicyconnectsrc';
    const property =
        '${WebDevConfigBuilder.prefix}.content-security-policy-connect-src';
    for (final (source, names) in _sources) {
      final values = <int, String>{};
      for (final MapEntry(key: name, value: key) in names.entries) {
        if (_field(name) != field) {
          continue;
        }
        final value = source.getProperty(key);
        if (value == null) {
          continue;
        }
        final text = _resolve(key, value, source);
        if (name.numberOfElements == 5) {
          final parts = text.split(',');
          for (var i = 0; i < parts.length; i++) {
            values[i] = parts[i].trim();
          }
        } else if (name.numberOfElements == 6 && name.isNumericIndex(5)) {
          values[int.parse(name.getElement(5))] = text;
        }
      }
      if (values.isEmpty) {
        continue;
      }
      final origins = [
        for (final i in values.keys.toList()..sort())
          if (values[i]!.isNotEmpty) values[i]!,
      ];
      for (final origin in origins) {
        if (!_sourceExpression.hasMatch(origin)) {
          throw BuildConfigException(
            "$property${_origin(source)}: '$origin' is not an origin to "
            'connect to, such as https://api.example.com or '
            'wss://api.example.com.',
          );
        }
      }
      return origins;
    }
    return null;
  }

  // A host source of a Content Security Policy with its scheme
  // (`https://api.example.com`, `https://*.example.com:8443/v1/`), nothing
  // that could end the directive or add another.
  static final _sourceExpression = RegExp(
    r"^[a-zA-Z][a-zA-Z0-9+.-]*://[^\s;,'\x22]+$",
  );

  // The origins the browser fetches for the OAuth2 client's
  // registrations, sorted: those of every
  // spring.security.oauth2.client.provider.<id> URI it reads (issuer, token,
  // user info, keys), the built-in endpoints of a registration of a common
  // provider (Google, GitHub, Facebook, Apple) that its provider section
  // does not replace, and the endpoints the discovery documents of
  // well-known issuers name on other origins. The authorization endpoint
  // is navigated to, never fetched.
  Set<String> _providerOrigins() {
    final properties = _oauth2ClientProperties();
    final origins = <String>{};
    void add(String? value) {
      final uri = value == null ? null : Uri.tryParse(value.trim());
      if (uri != null &&
          (uri.isScheme('http') || uri.isScheme('https')) &&
          uri.host.isNotEmpty) {
        origins.add(uri.origin);
      }
    }

    // provider id → its URIs (`issueruri`, `tokenuri`, ...).
    final providers = <String, Map<String, String>>{};
    // registration id → its `provider`, or `null`.
    final registrations = <String, String?>{};
    for (final MapEntry(key: name, :value) in properties.entries) {
      if (_providerUri.firstMatch(name) case final match?) {
        (providers[match[1]!] ??= {})[match[2]!] = value;
        add(value);
      } else if (_registrationProperty.firstMatch(name) case final match?) {
        registrations.putIfAbsent(match[1]!, () => null);
        if (match[2] == 'provider') {
          registrations[match[1]!] = value;
        }
      }
    }
    for (final MapEntry(key: id, value: providerId) in registrations.entries) {
      final provider = _relaxed(providerId ?? id);
      final own = providers[provider] ?? const {};
      if (own.containsKey('issueruri')) {
        continue; // discovered: below
      }
      final common =
          WebDevServerSettings.commonProviderEndpoints[provider] ?? const {};
      for (final MapEntry(key: uri, :value) in common.entries) {
        if (!own.containsKey(uri)) {
          add(value);
        }
      }
    }
    for (final provider in providers.values) {
      final issuer = Uri.tryParse(provider['issueruri']?.trim() ?? '');
      if (issuer != null &&
          issuer.isScheme('https') &&
          issuer.host.isNotEmpty) {
        origins.addAll(_discoveredOrigins[issuer.origin] ?? const []);
      }
    }
    return {...origins.toList()..sort()};
  }

  // The spring.security.oauth2.client.* properties of the config files,
  // their names in the relaxed form (lower case, no `-` or `_`), the
  // values resolved; the first source wins. A value that cannot be
  // resolved at build time is left out.
  Map<String, String> _oauth2ClientProperties() {
    final properties = <String, String>{};
    for (final source in _environment.propertySources) {
      if (source is! EnumerablePropertySource<Object> ||
          source is ConfigurationPropertySourcesPropertySource) {
        continue;
      }
      for (final name in source.propertyNames) {
        final relaxed = _relaxed(name);
        if (!relaxed.startsWith(_oauth2Client) ||
            properties.containsKey(relaxed)) {
          continue;
        }
        try {
          if (_environment.getProperty(name) case final value?) {
            properties[relaxed] = value;
          }
        } on Exception {
          continue; // not resolvable at build time
        }
      }
    }
    return properties;
  }

  static String _relaxed(String name) =>
      name.toLowerCase().replaceAll('-', '').replaceAll('_', '');

  static const _oauth2Client = 'spring.security.oauth2.client.';

  static final _providerUri = RegExp(
    r'^spring\.security\.oauth2\.client\.provider\.([^.]+)\.'
    r'(issueruri|tokenuri|userinfouri|jwkseturi)$',
  );

  static final _registrationProperty = RegExp(
    r'^spring\.security\.oauth2\.client\.registration\.([^.]+)\.([^.]+)$',
  );

  // The origins other than the issuer's that the discovery documents of
  // well-known issuers name for the token, keys, user info and revocation
  // endpoints. Any other issuer's are not known at build time:
  // content-security-policy-connect-src adds them.
  static const _discoveredOrigins = {
    'https://accounts.google.com': [
      'https://oauth2.googleapis.com',
      'https://openidconnect.googleapis.com',
      'https://www.googleapis.com',
    ],
    'https://login.microsoftonline.com': ['https://graph.microsoft.com'],
  };

  // A list comes whole from the first source that has it, as Spring Boot
  // binds lists.
  List<WebDevProxyRule> _proxy() {
    for (final (source, names) in _sources) {
      final rules = <int, Map<String, String>>{};
      for (final MapEntry(key: name, value: key) in names.entries) {
        if (_field(name) != 'proxy' ||
            name.numberOfElements != 7 ||
            !name.isNumericIndex(5)) {
          continue;
        }
        final field = name.getElement(
          6,
          form: ConfigurationPropertyNameForm.uniform,
        );
        final value = source.getProperty(key);
        if (_proxyFields.contains(field) && value != null) {
          (rules[int.parse(name.getElement(5))] ??= {})[field] = _resolve(
            key,
            value,
            source,
          );
        }
      }
      if (rules.isNotEmpty) {
        final indexes = rules.keys.toList()..sort();
        return [for (final i in indexes) _rule(i, rules[i]!, source)];
      }
    }
    return const [];
  }

  static WebDevProxyRule _rule(
    int index,
    Map<String, String> fields,
    AbstractPropertySource<Object> source,
  ) {
    final name = '${WebDevConfigBuilder.prefix}.proxy[$index]';
    final origin = _origin(source);
    String? nonEmpty(String field) {
      final value = fields[field];
      return value == null || value.isEmpty ? null : value;
    }

    final target = nonEmpty('target');
    if (target == null) {
      throw BuildConfigException(
        '$name.target is not set$origin: a proxy rule needs the server to '
        'forward to, such as http://localhost:8080.',
      );
    }
    final uri = Uri.tryParse(target);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw BuildConfigException(
        "$name.target$origin: '$target' is not an absolute URL, such as "
        'http://localhost:8080.',
      );
    }
    final prefix = nonEmpty('prefix');
    final regex = nonEmpty('regex');
    if ((prefix == null) == (regex == null)) {
      throw BuildConfigException(
        '$name$origin: set exactly one of $name.prefix (a path start, such '
        'as /api/) and $name.regex (a pattern the path must match).',
      );
    }
    if (regex != null) {
      try {
        RegExp(regex);
      } on FormatException catch (e) {
        throw BuildConfigException(
          "$name.regex$origin: '$regex' is not a valid regular expression: "
          '${e.message}',
        );
      }
    }
    return (
      target: target,
      prefix: prefix,
      regex: regex,
      replace: fields['replace'],
    );
  }

  // The element after spring.flutter.web.dev-server, uniform (`base-href` gives
  // `basehref`).
  static String _field(ConfigurationPropertyName name) =>
      name.getElement(4, form: ConfigurationPropertyNameForm.uniform);

  // Unknown names are most likely typos (`spring.flutter.web.prot`):
  // warned about, not failed on, as they change nothing.
  void _warnUnknown() {
    for (final (source, names) in _sources) {
      for (final MapEntry(key: name, value: key) in names.entries) {
        if (!_known(name)) {
          log.warning(
            '$key${_origin(source)} is not a known '
            '${WebDevConfigBuilder.prefix}.* property and is ignored; the '
            'properties are host, port, base-href, https.cert-path, '
            'https.cert-key-path, headers.<Name>, '
            'content-security-policy, content-security-policy-report-only, '
            'content-security-policy-connect-src and '
            'proxy[n].target/prefix/regex/replace.',
          );
        }
      }
    }
  }

  static bool _known(ConfigurationPropertyName name) {
    final elements = name.numberOfElements;
    return switch (_field(name)) {
      'host' ||
      'port' ||
      'basehref' ||
      'contentsecuritypolicy' ||
      'contentsecuritypolicyreportonly' => elements == 5,
      'contentsecuritypolicyconnectsrc' =>
        elements == 5 || elements == 6 && name.isNumericIndex(5),
      'https' =>
        elements == 6 &&
            const {'certpath', 'certkeypath'}.contains(
              name.getElement(5, form: ConfigurationPropertyNameForm.uniform),
            ),
      'headers' => elements == 6,
      'proxy' =>
        elements == 7 &&
            name.isNumericIndex(5) &&
            _proxyFields.contains(
              name.getElement(6, form: ConfigurationPropertyNameForm.uniform),
            ),
      _ => false,
    };
  }
}
