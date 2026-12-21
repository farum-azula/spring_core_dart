import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_restclient/src/allowed_addresses_contributor.dart';
import 'package:spring_boot_starter_restclient/src/config/http_client_properties.dart';
import 'package:spring_boot_starter_restclient/src/http_service_groups.dart';
import 'package:spring_boot_starter_restclient/src/rest_client_customizer.dart';
import 'package:spring_boot_starter_restclient/src/rest_client_url_fetcher.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _source =
    'package:spring_boot_starter_restclient#RestClientAutoConfiguration';

/// What a denied call's message tells to do.
const allowedAddressesRemedy =
    'add it to spring.http.clients.allowed-addresses (or set the '
    'base-url of its spring.http.serviceclient group)';

/// The bean definitions the starter adds to every application that lists
/// it:
///
/// - `httpClientAllowedAddresses` ([AllowedAddresses]): the hosts and
///   addresses the transport may call, from
///   `spring.http.clients.allowed-addresses`, the hosts and ports of the
///   groups' base URLs and the entries of the [AllowedAddressesContributor]
///   beans (the OAuth2 client's providers), narrowed by an
///   [InetAddressFilter] bean when there is one; everything else is
///   denied. An application may declare its own.
/// - `httpTransport` ([HttpTransport]): `platformHttpTransport()` with
///   those addresses and `spring.http.clients.connect-timeout` (the
///   longest of it and the groups'), unless the application declares a
///   transport (a mock in tests, a decorator); closed with the context.
///   The family's other clients (OAuth2, Supabase) send through it too.
/// - `restClientBuilderConfigurer` ([RestClientBuilderConfigurer]).
/// - `restClientBuilder` ([RestClientBuilder]), prototype: a new builder
///   for each injection, set up by the configurer.
/// - `httpServiceGroups` ([HttpServiceGroups]): the client of each HTTP
///   service group.
/// - `urlFetcher` ([RestClientUrlFetcher]): reads the addresses of the
///   application context (the locations of the configuration, `@Value`,
///   `spring.config.import`) with the client of the HTTP service group
///   whose base URL the address starts with, else with the general one.
///
/// Spring (Java): Spring Boot's `RestClientAutoConfiguration`,
/// `HttpClientAutoConfiguration` and
/// `HttpServiceClientAutoConfiguration`.
final restClientAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<AllowedAddresses>(
    name: 'httpClientAllowedAddresses',
    factoryMethodName: 'httpClientAllowedAddresses',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.httpClientAllowedAddresses', [
        ConditionalOnMissingBean(AllowedAddresses),
      ]),
    ],
    create: (r) => allowedAddressesOf(
      r.dependency<HttpClientsProperties>(),
      r.dependency<HttpServiceClientProperties>(),
      filter: r.optionalDependency<InetAddressFilter>(),
      contributors:
          r.optionalDependencyList<AllowedAddressesContributor>() ?? const [],
    ),
  ),
  BeanDefinition<HttpTransport>(
    name: 'httpTransport',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'httpTransport',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.httpTransport', [
        ConditionalOnMissingBean(HttpTransport),
      ]),
    ],
    create: (r) => platformHttpTransport(
      connectTimeout: transportConnectTimeout(
        r.dependency<HttpClientsProperties>(),
        r.dependency<HttpServiceClientProperties>(),
      ),
      allowedAddresses: r.dependency<AllowedAddresses>(),
    ),
    destroyMethod: (transport) => transport.close(),
  ),
  BeanDefinition<RestClientBuilderConfigurer>(
    name: 'restClientBuilderConfigurer',
    factoryMethodName: 'restClientBuilderConfigurer',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.restClientBuilderConfigurer', [
        ConditionalOnMissingBean(RestClientBuilderConfigurer),
      ]),
    ],
    create: (r) => RestClientBuilderConfigurer(
      transport: r.dependency<HttpTransport>(),
      mapper:
          r.optionalDependency<ObjectMapper>() ??
          ObjectMapper(introspector: r.dependency<Introspector>()),
      properties: r.dependency<HttpClientsProperties>(),
      customizers: r.optionalDependencyList<RestClientCustomizer>() ?? const [],
    ),
  ),
  BeanDefinition<RestClientBuilder>(
    name: 'restClientBuilder',
    factoryMethodName: 'restClientBuilder',
    source: _source,
    // Builders are stateful: each injection gets its own, as in Spring
    // Boot.
    scope: ScopeType.prototype,
    conditions: const [
      ConditionGroup('$_source.restClientBuilder', [
        ConditionalOnMissingBean(RestClientBuilder),
      ]),
    ],
    create: (r) => r.dependency<RestClientBuilderConfigurer>().configure(
      RestClient.builder(),
    ),
  ),
  BeanDefinition<HttpServiceGroups>(
    name: 'httpServiceGroups',
    factoryMethodName: 'httpServiceGroups',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.httpServiceGroups', [
        ConditionalOnMissingBean(HttpServiceGroups),
      ]),
    ],
    create: (r) {
      final configurer = r.dependency<RestClientBuilderConfigurer>();
      return HttpServiceGroups(
        properties: r.dependency<HttpServiceClientProperties>(),
        newBuilder: () => configurer.configure(RestClient.builder()),
        declared: r.optionalDependencyList<HttpServiceGroup>() ?? const [],
        configurers:
            r.optionalDependencyList<RestClientHttpServiceGroupConfigurer>() ??
            const [],
      );
    },
  ),
  BeanDefinition<RestClientUrlFetcher>(
    name: 'urlFetcher',
    factoryMethodName: 'urlFetcher',
    source: _source,
    types: const [RestClientUrlFetcher, UrlFetcher, DisposableBean],
    conditions: const [
      ConditionGroup('$_source.urlFetcher', [
        ConditionalOnMissingBean(UrlFetcher),
      ]),
    ],
    create: (r) {
      final configurer = r.dependency<RestClientBuilderConfigurer>();
      final clients = r.dependency<HttpClientsProperties>();
      final serviceClients = r.dependency<HttpServiceClientProperties>();
      final allowed = r.dependency<AllowedAddresses>();
      return RestClientUrlFetcher(
        groups: r.dependency<HttpServiceGroups>(),
        properties: serviceClients,
        newBuilder: () => configurer.configure(RestClient.builder()),
        allowedAddresses: allowed,
        insecureTransport: () => platformHttpTransport(
          connectTimeout: transportConnectTimeout(clients, serviceClients),
          allowBadCertificates: true,
          allowedAddresses: allowed,
        ),
      );
    },
    destroyMethod: (fetcher) => fetcher.destroy(),
  ),
];

/// The allow list of the transport: `spring.http.clients.allowed-addresses`,
/// the hosts and ports of the groups' base URLs and the entries of
/// [contributors], with [filter]. A base URL on port 0 adds nothing: no
/// call reaches port 0 (it is what a URL of the application's own
/// `server.port=0` names before the server starts).
AllowedAddresses allowedAddressesOf(
  HttpClientsProperties clients,
  HttpServiceClientProperties serviceClients, {
  InetAddressFilter? filter,
  Iterable<AllowedAddressesContributor> contributors = const [],
}) => AllowedAddresses(
  [
    ...clients.allowedAddresses,
    for (final contributor in contributors) ...contributor.allowedAddresses(),
    for (final group in serviceClients.serviceclient.values)
      ?_originOf(group.baseUrl?.trim() ?? ''),
  ],
  filter: filter,
  remedy: allowedAddressesRemedy,
);

// The allow-list entry of a base URL: its host on its port (a URL entry,
// the scheme's port when it writes none); without a scheme
// (`//catalog.neon.books/v1`), its host on the port it writes, or on
// every port. None for a URL without a host or on port 0.
String? _originOf(String baseUrl) {
  final url = Uri.tryParse(baseUrl);
  if (url == null || url.host.isEmpty) {
    return null;
  }
  if (url.scheme.isNotEmpty) {
    return url.hasPort && url.port == 0
        ? null
        : '${Uri(scheme: url.scheme, host: url.host, port: url.port)}';
  }
  // Taken from the text: without a scheme, Uri reads a written port 0 as
  // no port at all, which would open every port.
  final authority = baseUrl.substring(2).split(RegExp('[/?#]')).first;
  final hostAndPort = authority.substring(authority.lastIndexOf('@') + 1);
  return RegExp(r':0+$').hasMatch(hostAndPort) ? null : hostAndPort;
}

/// The transport's connect timeout: the longest of
/// `spring.http.clients.connect-timeout` and the groups' (a group's
/// request then waits as long as its own); `null` when none is set.
Duration? transportConnectTimeout(
  HttpClientsProperties clients,
  HttpServiceClientProperties serviceClients,
) {
  var longest = RestClientBuilderConfigurer.positiveOrNull(
    clients.connectTimeout,
  );
  for (final group in serviceClients.serviceclient.values) {
    final own = RestClientBuilderConfigurer.positiveOrNull(
      group.connectTimeout,
    );
    if (own != null && (longest == null || own > longest)) {
      longest = own;
    }
  }
  return longest;
}
