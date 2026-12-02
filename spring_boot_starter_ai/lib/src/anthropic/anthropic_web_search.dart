import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Anthropic's web search, which the model runs on Anthropic's servers
/// when it needs to (sent as the tool `web_search_20260318`): who may call
/// it, the domains it may or may not search, how many searches it makes at
/// most, and the place its results are localized for. Each result it
/// reads comes back in the response metadata `web-search-results` as an
/// [AnthropicWebSearchResult].
///
/// From `web_search_20260209` on, the search runs from code the model
/// writes, which filters the results before they reach the context
/// (dynamic filtering): the tool's `allowed_callers` defaults to
/// `["code_execution_20260120"]`. A model without programmatic tool
/// calling (Claude Haiku 4.5) answers such a request with a 400 that asks
/// for `["direct"]`, and dynamic filtering is not eligible for Zero Data
/// Retention: set [allowedCallers] to `['direct']` for either.
///
/// Where `web_search_20260318` is taken: the Claude API, Claude Platform on
/// AWS, Claude Models on Google Cloud (Anthropic managed) and Microsoft
/// Foundry hosted on Anthropic. Claude Models on Google Cloud (Google
/// managed) and Microsoft Foundry hosted on Azure take only the basic
/// `web_search_20250305`, which this starter does not send: leave the web
/// search off there.
///
/// ```dart
/// // Programmatic.
/// const options = AnthropicChatOptions(
///   webSearchTool: AnthropicWebSearchTool(
///     allowedCallers: ['direct'],
///     allowedDomains: ['dart.dev', 'pub.dev'],
///     maxUses: 3,
///   ),
/// );
/// ```
///
/// ```yaml
/// # Declarative.
/// spring.ai.anthropic.chat.web-search-tool:
///   allowed-callers: [direct]
///   allowed-domains: [dart.dev, pub.dev]
///   max-uses: 3
/// ```
///
/// Spring AI (Java): `AnthropicWebSearchTool` (sent as
/// `web_search_20260209`, without `allowed_callers`).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicWebSearchTool {
  /// The web search with these settings; none set, Anthropic's callers,
  /// any domain, as many searches as the model makes.
  const AnthropicWebSearchTool({
    this.allowedCallers,
    this.allowedDomains,
    this.blockedDomains,
    this.maxUses,
    this.userLocation,
  });

  /// Who may call the search: `direct` (the model itself), a code
  /// execution tool version such as `code_execution_20260120` (code the
  /// model runs: dynamic filtering), or both. Default: none (Anthropic's:
  /// `code_execution_20260120`; `direct` is needed by a model without
  /// programmatic tool calling and for Zero Data Retention).
  final List<String>? allowedCallers;

  /// The only domains searched. Default: none (any domain).
  final List<String>? allowedDomains;

  /// The domains never searched. Default: none.
  final List<String>? blockedDomains;

  /// The most searches in one request. Default: none (no limit).
  final int? maxUses;

  /// Where the results are localized for. Default: none.
  final AnthropicWebSearchUserLocation? userLocation;
}

/// The approximate place of the user, which the web search localizes its
/// results for.
///
/// Spring AI (Java): `AnthropicWebSearchTool.UserLocation`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class AnthropicWebSearchUserLocation {
  /// The place of these parts.
  const AnthropicWebSearchUserLocation({
    this.city,
    this.country,
    this.region,
    this.timezone,
    this.type = 'approximate',
  });

  /// The city, such as `Berlin`. Default: none.
  final String? city;

  /// The country, an ISO 3166-1 alpha-2 code such as `DE`. Default: none.
  final String? country;

  /// The region or state, such as `Berlin`. Default: none.
  final String? region;

  /// The IANA time zone, such as `Europe/Berlin`. Default: none.
  final String? timezone;

  /// The kind of location, `approximate`: the only one the API takes.
  /// Default: `approximate`.
  final String type;
}

/// A page the web search found: its [title], [url] and how old it is
/// ([pageAge]), as the response metadata `web-search-results` lists them.
///
/// Spring AI (Java): `AnthropicWebSearchResult`.
final class AnthropicWebSearchResult {
  /// The result of the page at [url].
  const AnthropicWebSearchResult({
    required this.title,
    required this.url,
    this.pageAge,
  });

  /// The page's title.
  final String title;

  /// The page's address.
  final String url;

  /// How old the page is, as Anthropic says it (such as `2 days ago`),
  /// when it says.
  final String? pageAge;

  @override
  bool operator ==(Object other) =>
      other is AnthropicWebSearchResult &&
      other.title == title &&
      other.url == url &&
      other.pageAge == pageAge;

  @override
  int get hashCode => Object.hash(title, url, pageAge);

  @override
  String toString() =>
      'AnthropicWebSearchResult(title: $title, url: $url, '
      'pageAge: $pageAge)';
}
