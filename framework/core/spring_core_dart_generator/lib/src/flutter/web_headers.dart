import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/build_environment.dart';
import 'package:spring_core_dart_generator/src/flutter/web_headers_file.dart';

/// The headers of a Flutter web build from the configuration,
/// `spring.flutter.web.headers.<Name>` and
/// `spring.flutter.web.content-security-policy`: the build writes them
/// into the rule of `/*` of `web/_headers` ([WebHeadersFile]), so the host
/// sends them with every file, and the development server of
/// `flutter run` sends them too, under its own
/// `spring.flutter.web.dev-server.*` keys, so development runs as
/// production does.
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
///
/// The policy gets what the scripts the build writes into the page need
/// ([ContentSecurityPolicy.allowScripts]);
/// `content-security-policy-report-only: true` sends it as
/// `Content-Security-Policy-Report-Only`. Nothing is written when none of
/// the keys is set.
///
/// Spring has no counterpart: a Spring Boot server sends the headers
/// itself (Spring Security's `HttpSecurity.headers`).
abstract final class WebHeaders {
  /// The keys the headers are read from.
  static const prefix = 'spring.flutter.web';

  /// The rule of `/*` that [environment]'s keys give, the policy allowing
  /// what [scriptSources] gives (read only when a policy is set); none when
  /// no key is set or every header is empty.
  ///
  /// Throws [BuildConfigException] for a value the keys cannot have.
  static Future<List<HeadersRule>> rules(
    StandardEnvironment environment, {
    required Future<List<String>> Function() scriptSources,
  }) async {
    final keys = WebHeaderKeys(environment, prefix);
    final (:headers, :policy) = keys.headersAndPolicy();
    final reportOnly = keys.reportOnly() ?? false;
    final header = ContentSecurityPolicy.headerFor(reportOnly: reportOnly);
    final allowed = policy == null
        ? null
        : ContentSecurityPolicy.allowScripts(policy, await scriptSources());
    final lines = <HeaderLine>[
      for (final MapEntry(key: name, :value) in headers.entries)
        if (value.isNotEmpty)
          (text: '$name: $value', source: '$prefix.headers.*'),
      if (allowed != null)
        (text: '$header: $allowed', source: '$prefix.content-security-policy'),
    ];
    return lines.isEmpty ? const [] : [HeadersRule('/*', lines)];
  }
}

/// A config source with its property names below a prefix, each with its
/// first spelling in the source ([WebHeaderKeys.sources]).
typedef WebKeySource = (
  EnumerablePropertySource<Object>,
  Map<ConfigurationPropertyName, String>,
);

/// The header keys below a prefix of the configuration as the build reads
/// it: `<prefix>.headers.<Name>`, `<prefix>.content-security-policy` and
/// `<prefix>.content-security-policy-report-only`, the production ones
/// ([WebHeaders.prefix]) and the development server's
/// (`spring.flutter.web.dev-server`).
///
/// A value is read from the most specific config file that has it
/// (`application-web.yaml` before `application.yaml`), its placeholders
/// resolved from the config files; a value written on several lines (a
/// YAML block) is one line.
final class WebHeaderKeys {
  /// The keys below [prefix] of [_environment].
  WebHeaderKeys(this._environment, this.prefix)
    : _name = ConfigurationPropertyName.of(prefix);

  final StandardEnvironment _environment;

  /// The keys' prefix.
  final String prefix;

  final ConfigurationPropertyName _name;

  // The characters of a header name (RFC 9110's token).
  static final _token = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");

  /// Each config source, in precedence order, with its property names
  /// below [prefix] and the first spelling of each.
  late final List<WebKeySource> sources = [
    for (final source in _environment.propertySources)
      if (source is EnumerablePropertySource<Object> &&
          source is! ConfigurationPropertySourcesPropertySource)
        (
          source,
          {
            for (final MapEntry(key: name, value: keys)
                in ConfigurationPropertySources.propertyNames(source).entries)
              if (_name.isAncestorOf(name) && keys.isNotEmpty) name: keys.first,
          },
        ),
  ];

  /// The element of [name] after [prefix], uniform (`base-href` gives
  /// `basehref`).
  String field(ConfigurationPropertyName name) => name.getElement(
    _name.numberOfElements,
    form: ConfigurationPropertyNameForm.uniform,
  );

  /// Whether a config file sets one of the header keys.
  bool get isSet => sources.any(
    (source) =>
        source.$2.keys.any((name) => webHeadersFields.contains(field(name))),
  );

  /// The value of [name] below [prefix], placeholders resolved, trimmed;
  /// `null` when not set.
  String? string(String name) {
    final full = ConfigurationPropertyName.of('$prefix.$name');
    for (final (source, _) in sources) {
      final value = ConfigurationPropertySources.getProperty(source, full);
      if (value != null) {
        return resolve(full.toString(), value, source);
      }
    }
    return null;
  }

  /// [value] of the property [name] of [source], placeholders resolved
  /// from the config files, trimmed.
  String resolve(
    String name,
    Object value,
    AbstractPropertySource<Object> source,
  ) {
    try {
      return _environment.resolveRequiredPlaceholders('$value').trim();
    } on Exception catch (e) {
      throw BuildConfigException(
        "$name${configSourceOrigin(source.name)}: '$value' cannot be "
        'resolved at build time ($e). The build reads it when the app is '
        'built, so only config files count, not --dart-define or '
        'environment variables.',
      );
    }
  }

  /// `<prefix>.headers.<Name>`: the headers by name, merged across the
  /// files, the most specific winning per header (names compared without
  /// case, as HTTP does); an empty value is kept, as it leaves the header
  /// out.
  Map<String, String> headers() {
    final depth = _name.numberOfElements;
    final headers = <String, String>{};
    final seen = <String>{};
    for (final (source, names) in sources) {
      for (final MapEntry(key: name, value: key) in names.entries) {
        if (field(name) != 'headers' || name.numberOfElements != depth + 2) {
          continue;
        }
        final header = name.getElement(depth + 1);
        if (!seen.add(header.toLowerCase())) {
          continue;
        }
        if (!_token.hasMatch(header)) {
          throw BuildConfigException(
            "$key${configSourceOrigin(source.name)}: '$header' is no header "
            'name: use letters, digits and '
            r"! # $ % & ' * + - . ^ _ ` | ~.",
          );
        }
        if (source.getProperty(key) case final value?) {
          headers[header] = _oneLine(resolve(key, value, source));
        }
      }
    }
    return headers;
  }

  /// [headers] and [policy] together, the policy given once: in
  /// `<prefix>.content-security-policy` or as a header of
  /// `<prefix>.headers.*` (`Content-Security-Policy`, or its
  /// `-Report-Only`) with a value, not both.
  ///
  /// Throws [BuildConfigException] when both give one.
  ({Map<String, String> headers, String? policy}) headersAndPolicy() {
    final headers = this.headers();
    final policy = this.policy();
    final header = headers.entries
        .where(
          (header) =>
              header.value.isNotEmpty &&
              ContentSecurityPolicy.isHeader(header.key),
        )
        .firstOrNull
        ?.key;
    if (policy != null && header != null) {
      throw BuildConfigException(
        '$prefix.content-security-policy and $prefix.headers.$header are '
        'both set: keep one of them.',
      );
    }
    return (headers: headers, policy: policy);
  }

  /// `<prefix>.content-security-policy`, its white space made single
  /// spaces; `null` when not set.
  String? policy() {
    final policy = string('content-security-policy');
    if (policy != null && policy.isEmpty) {
      throw BuildConfigException(
        '$prefix.content-security-policy is empty: give the policy, such as '
        "default-src 'self'.",
      );
    }
    return policy?.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// `<prefix>.content-security-policy-report-only`; `null` when not set.
  bool? reportOnly() {
    final text = string('content-security-policy-report-only');
    return switch (text?.toLowerCase()) {
      null => null,
      'true' => true,
      'false' => false,
      _ => throw BuildConfigException(
        "$prefix.content-security-policy-report-only: '$text' is not true or "
        'false.',
      ),
    };
  }

  // [text] on one line: a line break, with the white space around it, is a
  // space (a YAML block, a header folded over lines).
  static String _oneLine(String text) =>
      text.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ');
}

/// A Content Security Policy as the build writes it: what the scripts it
/// writes into the page need, added to the app's policy.
abstract final class ContentSecurityPolicy {
  /// The header of a policy the browser enforces.
  static const header = 'Content-Security-Policy';

  /// The header of a policy the browser only reports on.
  static const reportOnlyHeader = 'Content-Security-Policy-Report-Only';

  /// [reportOnlyHeader] when [reportOnly], else [header].
  static String headerFor({required bool reportOnly}) =>
      reportOnly ? reportOnlyHeader : header;

  /// Whether [name] is one of the two headers, in any case.
  static bool isHeader(String name) {
    final lower = name.toLowerCase();
    return lower == header.toLowerCase() ||
        lower == reportOnlyHeader.toLowerCase();
  }

  static final _hash = RegExp("^'sha(256|384|512)-", caseSensitive: false);

  /// [policy] with [sources] (an inline script's `'sha256-...'`, an origin
  /// a script comes from) added to what the browser asks about a
  /// `<script>`: `script-src-elem` and `script-src` when the policy has
  /// them, else a `script-src` made of `default-src` and them; unchanged
  /// when nothing restricts scripts (no `default-src` either).
  ///
  /// A directive of `'none'` alone is left as it is (the app allows no
  /// script). A directive that allows inline scripts by `'unsafe-inline'`
  /// alone gets no hash, which would turn that off for the app's other
  /// inline scripts (the build's run anyway), only the origins. A source
  /// the directive has is not added again.
  static String allowScripts(String policy, Iterable<String> sources) {
    final wanted = sources.toList();
    if (wanted.isEmpty) {
      return policy;
    }
    final directives = [
      for (final directive in policy.split(';'))
        if (directive.trim() case final text when text.isNotEmpty)
          text.split(RegExp(r'\s+')),
    ];
    // The first directive of a name counts, as browsers read a policy.
    List<String>? named(String name) => directives
        .where((directive) => directive.first.toLowerCase() == name)
        .firstOrNull;
    var changed = false;
    final element = named('script-src-elem');
    final script = named('script-src');
    for (final directive in [?element, ?script]) {
      final added = _missing(directive.skip(1), wanted);
      directive.addAll(added);
      changed = changed || added.isNotEmpty;
    }
    if (element == null && script == null) {
      final fallback = named('default-src');
      if (fallback == null) {
        return policy;
      }
      final added = _missing(fallback.skip(1), wanted);
      if (added.isNotEmpty) {
        directives.add(['script-src', ...fallback.skip(1), ...added]);
        changed = true;
      }
    }
    return changed
        ? [for (final directive in directives) directive.join(' ')].join('; ')
        : policy;
  }

  // The [wanted] sources a directive of [values] lacks and may take.
  static List<String> _missing(Iterable<String> values, List<String> wanted) {
    final have = {for (final value in values) value.toLowerCase()};
    if (have.isEmpty || have.length == 1 && have.contains("'none'")) {
      return const [];
    }
    final inlineAlone =
        have.contains("'unsafe-inline'") &&
        !have.contains("'strict-dynamic'") &&
        !have.any(
          (value) => _hash.hasMatch(value) || value.startsWith("'nonce-"),
        );
    return [
      for (final source in wanted)
        if (!have.contains(source.toLowerCase()) &&
            !(inlineAlone && _hash.hasMatch(source)))
          source,
    ];
  }
}
