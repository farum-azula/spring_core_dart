import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_restclient/src/config/http_client_properties.dart';
import 'package:spring_boot_starter_restclient/src/http_service_groups.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// The RestClient starter's [UrlFetcher] (the `urlFetcher` bean): every
/// address the application context reads (a location of the
/// configuration, `@Value`, `spring.config.import`) goes through a
/// `RestClient`, so the settings of the HTTP clients apply to it.
///
/// - An address under the base URL of an HTTP service group
///   (`spring.http.serviceclient.<group>.base-url`) is read by that
///   group's client: its `default-header`, its timeouts, redirects and
///   the interceptors of the `RestClientHttpServiceGroupConfigurer` beans.
///   The longest base URL wins.
/// - Any other address is read by a client of the `RestClientBuilder`
///   bean's setup (`spring.http.clients.*`, the `RestClientCustomizer`s).
/// - The host of an address written in the configuration is allowed by
///   itself (`spring.http.clients.allowed-addresses` needs no entry for
///   it); private networks and loopback stay denied unless an entry
///   opens them. An address from anywhere else needs an entry, as every
///   call does.
/// - With `spring.remote.allow-insecure`, an `https://` address whose
///   certificate is not valid is read by a transport that accepts it,
///   with the same allowed addresses and the group's default headers.
/// - A body is read as it arrives (`toEntityStream`): one larger than the
///   request's limit (`spring.remote.max-size`, or a feature's own) stops
///   the download as soon as its `Content-Length` or the bytes read show
///   it.
///
/// ```yaml
/// spring:
///   http:
///     serviceclient:
///       themes:
///         base-url: https://cdn.example.com/private/
///         default-header:
///           X-Api-Key: ${CDN_KEY}
///   flutter:
///     theme:
///       themes:
///         ocean:
///           location: https://cdn.example.com/private/ocean.yml
/// ```
///
/// Spring (Java): none; Spring's `UrlResource` opens its own
/// `URLConnection`.
final class RestClientUrlFetcher implements UrlFetcher, DisposableBean {
  /// The fetcher over `groups` (their base URLs and default headers from
  /// `properties`), with `newBuilder` for the other addresses; it adds the
  /// hosts of configured addresses to `allowedAddresses` and makes an
  /// insecure transport with `insecureTransport` when one is needed.
  RestClientUrlFetcher({
    required this._groups,
    required this._properties,
    required this._newBuilder,
    this._allowedAddresses,
    this._insecureTransport,
  });

  final HttpServiceGroups _groups;

  final HttpServiceClientProperties _properties;

  final RestClientBuilder Function() _newBuilder;

  final AllowedAddresses? _allowedAddresses;

  final HttpTransport Function()? _insecureTransport;

  late final RestClient _general = _newBuilder().build();

  HttpTransport? _insecure;

  late final RestClient _insecureClient = _newBuilder()
      .transport(_insecure = _insecureTransport!())
      .build();

  @override
  Future<UrlAnswer> fetch(UrlRequest request) {
    final url = request.url;
    if (request.configured) {
      _allowedAddresses?.allowHostName(url.host, port: url.port);
    }
    final group = _groupOf(url);
    final insecure =
        request.allowInsecure &&
        url.scheme == 'https' &&
        _insecureTransport != null;
    final client = switch ((insecure, group)) {
      (true, _) => _insecureClient,
      (false, final name?) => _groups.restClient(name),
      (false, null) => _general,
    };
    final headers = {
      if (insecure && group != null) ..._defaultHeaders(group),
      ...request.headers,
    };
    final spec = client
        .method(HttpMethod.parse(request.method))
        .uri(url)
        .headers((all) => headers.forEach(all.set));
    if (request.method == 'HEAD') {
      return spec.exchange(
        (_, response) => UrlAnswer(
          status: response.statusCode,
          headers: _headersOf(response.headers),
        ),
      );
    }
    return _read(request, spec);
  }

  // A GET read as it arrives, so that a body larger than the request's
  // limit stops the download instead of filling the memory; every status
  // is the answer's, none an exception.
  static Future<UrlAnswer> _read(
    UrlRequest request,
    RequestHeadersSpec spec,
  ) async {
    final entity = await spec
        .retrieve()
        .onStatus((_) => true, (_, _) {})
        .toEntityStream();
    final headers = _headersOf(entity.headers);
    final status = entity.statusCode;
    final body = entity.body ?? const Stream<List<int>>.empty();
    if (status >= 300) {
      await body.listen(null).cancel();
      return UrlAnswer(status: status, headers: headers);
    }
    final plain = UrlAnswer(status: status, headers: headers);
    final length = plain.header('content-encoding') == null
        ? int.tryParse(plain.header('content-length') ?? '')
        : null;
    final bytes = await request.readBody(body, contentLength: length);
    return UrlAnswer(status: status, headers: headers, bytes: bytes);
  }

  static Map<String, String> _headersOf(HttpHeaders headers) {
    final all = <String, String>{};
    headers.forEach((name, values) => all[name] = values.join(', '));
    return all;
  }

  String? _groupOf(Uri url) {
    final address = '$url';
    String? best;
    var length = -1;
    for (final MapEntry(key: name, value: group)
        in _properties.serviceclient.entries) {
      final base = group.baseUrl?.trim() ?? '';
      if (!base.startsWith('https://') && !base.startsWith('http://')) {
        continue;
      }
      final prefix = base.endsWith('/') ? base : '$base/';
      if (address != base && !address.startsWith(prefix)) {
        continue;
      }
      if (base.length > length) {
        best = name;
        length = base.length;
      }
    }
    return best;
  }

  Map<String, String> _defaultHeaders(String group) => {
    for (final MapEntry(:key, :value)
        in _properties.serviceclient[group]?.defaultHeader.entries ??
            const <MapEntry<String, List<String>>>[])
      key: value.join(', '),
  };

  @override
  void destroy() => _insecure?.close();
}
