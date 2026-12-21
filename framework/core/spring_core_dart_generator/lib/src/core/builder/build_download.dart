import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:spring_core_dart/core.dart'
    show
        DefaultResourceLoader,
        EnumerablePropertySource,
        PropertiesPropertySourceLoader,
        YamlPropertySourceLoader;

/// Gets the text at an `https` address; `null` when it cannot (offline,
/// an error status). Tests give their own.
typedef BuildFetch = Future<String?> Function(Uri uri);

/// A file the configuration names by address (`https://...`,
/// `github:...`), downloaded at build time: a page loader's `web:` (kept in
/// `.dart_tool/spring/loaders/`), a JSON Schema of `spring.json.schemas`
/// (in `.dart_tool/spring/json_schemas/`). The copy kept in [cache] is what
/// a build offline uses; with a pin (`sha256`) a file of another digest is
/// refused and not kept. It sends the headers of the HTTP service group
/// whose base URL the address starts with ([BuildHttpGroups]), as the
/// running app does. The defaults are a loader's.
final class BuildDownload {
  /// Downloads through [fetch] (the network by default, with [headers])
  /// and keeps copies in [cache].
  BuildDownload({
    required this.cache,
    BuildFetch? fetch,
    bool allowInsecure = false,
    Map<String, String> headers = const {},
    this.extension = '.html',
    this.pinProperty = 'sha256',
    this.limit = maxBytes,
  }) : _fetch =
           fetch ??
           ((uri) => _network(
             uri,
             headers: headers,
             allowInsecure: allowInsecure,
           ));

  /// Whether [location] is an address the build downloads: `https://`,
  /// `http://` or `github:owner/repo/path@ref`.
  static bool isAddress(String location) =>
      location.startsWith('https://') ||
      location.startsWith('http://') ||
      location.startsWith(DefaultResourceLoader.githubPrefix);

  /// The URL of [location], the value of [property]: an
  /// [ArgumentError] naming the property when it is no address or a
  /// `github:` location without an owner, a repository and a path.
  static Uri address(String location, {required String property}) {
    if (location.startsWith(DefaultResourceLoader.githubPrefix)) {
      return DefaultResourceLoader.gitHubUrl(location) ??
          (throw ArgumentError(
            '$property: github: takes owner/repository/path@ref',
          ));
    }
    final uri = Uri.tryParse(location);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      throw ArgumentError('$property: no https://, http:// or github: address');
    }
    return uri;
  }

  /// The extension of the copies (`.html` for a loader, `.json` for a JSON
  /// Schema).
  final String extension;

  /// The property that pins a file, named when its digest differs.
  final String pinProperty;

  /// The size a file may have.
  final int limit;

  /// The size a loader's file may have: 512 KiB.
  static const int maxBytes = 512 * 1024;

  /// How long a download may take.
  static const Duration timeout = Duration(seconds: 10);

  /// The folder of the copies.
  final Directory cache;

  final BuildFetch _fetch;

  /// The text of [uri] (pinned to [sha256] when given) and a problem to
  /// report, if any: the downloaded text, else the copy of an earlier
  /// build, else `null`.
  Future<({String? text, String? problem})> read(
    Uri uri,
    String? sha256,
  ) async {
    final copy = File(
      '${cache.path}/${_hex(utf8.encode('$uri\n${sha256 ?? ''}'))}$extension',
    );
    String? problem;
    try {
      final text = await _fetch(uri).timeout(timeout);
      if (text == null) {
        problem = '$uri could not be downloaded';
      } else if (utf8.encode(text).length > limit) {
        problem = '$uri is bigger than ${limit ~/ 1024} KiB';
      } else if (sha256 != null && _hex(utf8.encode(text)) != sha256) {
        problem = '$uri does not have the SHA-256 of $pinProperty: refused';
      } else {
        await copy.parent.create(recursive: true);
        await copy.writeAsString(text);
        return (text: text, problem: null);
      }
    } on Object catch (error) {
      problem = '$uri could not be downloaded ($error)';
    }
    if (copy.existsSync()) {
      return (
        text: await copy.readAsString(),
        problem: '$problem; the copy of an earlier build is used',
      );
    }
    return (text: null, problem: problem);
  }

  static String _hex(List<int> bytes) => sha256.convert(bytes).toString();

  static Future<String?> _network(
    Uri uri, {
    required Map<String, String> headers,
    required bool allowInsecure,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    if (allowInsecure) {
      client.badCertificateCallback = (_, _, _) => true;
    }
    try {
      var target = uri;
      for (var hops = 0; hops < 5; hops++) {
        final request = await client.getUrl(target)
          ..followRedirects = false;
        if (target.origin == uri.origin) {
          headers.forEach(request.headers.set);
        }
        final response = await request.close();
        if (response.isRedirect) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          final next = location == null ? null : target.resolve(location);
          if (next == null ||
              !(next.scheme == 'https' ||
                  (allowInsecure && next.scheme == 'http'))) {
            return null;
          }
          target = next;
          continue;
        }
        if (response.statusCode != 200) {
          await response.drain<void>();
          return null;
        }
        final bytes = <int>[];
        await for (final chunk in response) {
          bytes.addAll(chunk);
          if (bytes.length > maxBytes) {
            throw const FormatException('the file is bigger than 512 KiB');
          }
        }
        return utf8.decode(bytes);
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

/// The HTTP service groups of the RestClient starter as the build reads
/// them: each group's `spring.http.serviceclient.<group>.base-url` and
/// `default-header`, sent to an address under that base URL. A
/// placeholder (`${CDN_KEY}`) is one of the build machine's environment
/// variables, as a CI build has its secrets.
final class BuildHttpGroups {
  /// The groups [bases] (base URL by group) with their [headers].
  const BuildHttpGroups(this.bases, this.headers);

  /// Reads the groups from [properties] (name to value, the later file's
  /// value already over the earlier's); [environment] resolves the
  /// placeholders (the process's by default), and [problem] is told of a
  /// header that keeps one it does not have, which is left out.
  factory BuildHttpGroups.read(
    Map<String, String> properties, {
    Map<String, String>? environment,
    void Function(String message)? problem,
  }) {
    final variables = environment ?? Platform.environment;
    final bases = <String, String>{};
    final headers = <String, Map<String, String>>{};
    final key = RegExp(
      r'^spring\.http\.serviceclient\.([^.]+)\.'
      '(base-url|baseurl|base_url|baseUrl|'
      'default-header|defaultheader|default_header|defaultHeader)'
      r'(?:\.([^\[]+))?(?:\[0\])?$',
    );
    for (final MapEntry(key: name, :value) in properties.entries) {
      final match = key.firstMatch(name);
      if (match == null) {
        continue;
      }
      final group = match[1]!;
      final resolved = _resolve(value, variables);
      if (match[2]!.toLowerCase().startsWith('base')) {
        if (resolved != null) {
          bases[group] = resolved.trim();
        }
        continue;
      }
      final header = match[3];
      if (header == null) {
        continue;
      }
      if (resolved == null) {
        problem?.call(
          'the header $header of the HTTP service group $group has a '
          'placeholder the environment of the build does not have; it is '
          'not sent',
        );
        continue;
      }
      (headers[group] ??= {})[header] = resolved;
    }
    return BuildHttpGroups(bases, headers);
  }

  /// Reads the groups from the config files [texts] (path to text) of
  /// `lib/resources/`, a profile's file (`application-prod.yml`) after the
  /// files without one, as [BuildHttpGroups.read].
  factory BuildHttpGroups.fromTexts(
    Map<String, String> texts, {
    Map<String, String>? environment,
    void Function(String message)? problem,
  }) {
    int rank(String path) =>
        RegExp(r'(^|/)application-[^./]+\.[^./]+$').hasMatch(path) ? 1 : 0;
    final paths = texts.keys.toList()
      ..sort((a, b) {
        final byRank = rank(a) - rank(b);
        return byRank != 0 ? byRank : a.compareTo(b);
      });
    final properties = <String, String>{};
    for (final path in paths) {
      final text = texts[path]!;
      if (!text.contains('serviceclient')) {
        continue;
      }
      final loader = path.endsWith('.properties')
          ? const PropertiesPropertySourceLoader()
          : path.endsWith('.yml') || path.endsWith('.yaml')
          ? const YamlPropertySourceLoader()
          : null;
      if (loader == null) {
        continue;
      }
      try {
        for (final source in loader.load(path, text)) {
          if (source is! EnumerablePropertySource<Object>) {
            continue;
          }
          for (final name in source.propertyNames) {
            if (source.getProperty(name) case final value?) {
              properties[name] = '$value';
            }
          }
        }
      } on FormatException {
        continue;
      }
    }
    return BuildHttpGroups.read(
      properties,
      environment: environment,
      problem: problem,
    );
  }

  /// The base URL of each group, by group.
  final Map<String, String> bases;

  /// The default headers of each group, by group.
  final Map<String, Map<String, String>> headers;

  /// The headers of the group whose base URL [url] starts with (the
  /// longest such base URL); none when no group has one.
  Map<String, String> headersFor(Uri url) {
    final address = '$url';
    String? best;
    for (final MapEntry(key: group, value: base) in bases.entries) {
      final prefix = base.endsWith('/') ? base : '$base/';
      if (address != base && !address.startsWith(prefix)) {
        continue;
      }
      if (best == null || base.length > bases[best]!.length) {
        best = group;
      }
    }
    return best == null ? const {} : headers[best] ?? const {};
  }

  static final _placeholder = RegExp(r'\$\{([^}:]+)(?::([^}]*))?\}');

  static String? _resolve(String value, Map<String, String> variables) {
    var missing = false;
    final resolved = value.replaceAllMapped(_placeholder, (match) {
      final found = variables[match[1]!] ?? match[2];
      if (found == null) {
        missing = true;
        return '';
      }
      return found;
    });
    return missing ? null : resolved;
  }
}
