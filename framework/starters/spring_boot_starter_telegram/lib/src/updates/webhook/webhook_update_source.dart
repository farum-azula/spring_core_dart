import 'dart:convert';

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/webhook_reply.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/updates/update_source.dart';
import 'package:spring_security_core/spring_security_core.dart'
    show Ordered, SpringLog, constantTimeEquals;
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.telegram.bot');

/// The updates Telegram posts to the bot's webhook: a `HandlerMapping` of
/// the web starter's server for one path (`POST`), no controller to scan.
///
/// Each call is checked before it is read: from [allowedNetworks] (else
/// `403`), with the secret header equal to [secretToken] in constant time
/// (else `401`, nothing of the header logged), a body of at most
/// [maxBodySize] bytes (else `413`) that is an update (else `400`). The
/// update is answered `200` once handled, a failure included (logged by
/// the dispatcher), so Telegram does not send it again; with
/// [replyInResponse], the last call of the handler's answer goes into the
/// response ([WebhookReply]).
///
/// At the start, with [register] and [url], the webhook is set
/// (`setWebhook`: the secret, the kinds the handlers take,
/// [maxConnections], [dropPendingUpdates]). It is not deleted at the
/// stop: the next instance of a deployment keeps receiving.
///
/// Spring (Java): what a `HandlerMapping` with its handler is to the
/// `DispatcherServlet`.
final class WebhookUpdateSource
    implements UpdateSource, HandlerMapping, Ordered {
  /// The webhook of [client] at [path]; throws an [ArgumentError] for a
  /// [secretToken] that is not 1 to 256 of `A-Za-z0-9_-`, a [path] that
  /// does not start with `/`, or an [allowedNetworks] entry that is no
  /// network.
  WebhookUpdateSource(
    this.client, {
    required this.secretToken,
    this.path = '/telegram',
    this.contextPath = '',
    this.url,
    this.register = true,
    List<String> allowedNetworks = defaultNetworks,
    this.replyInResponse = true,
    this.maxConnections = 40,
    this.dropPendingUpdates = false,
    this.allowedUpdates,
    this.maxBodySize = 1 << 20,
  }) : allowedNetworks = List.unmodifiable(allowedNetworks),
       _secret = utf8.encode(secretToken),
       _networks = allowedNetworks.isEmpty
           ? null
           : InetAddressFilter.of(allowedNetworks) {
    if (!_secretSyntax.hasMatch(secretToken)) {
      throw ArgumentError(
        'The secret token is 1 to 256 of A-Za-z0-9_- (it has '
        '${secretToken.length} characters)',
      );
    }
    if (!path.startsWith('/')) {
      throw ArgumentError.value(path, 'path', 'must start with /');
    }
  }

  /// The networks Telegram calls webhooks from.
  static const List<String> defaultNetworks = [
    '149.154.160.0/20',
    '91.108.4.0/22',
  ];

  /// The order of the mapping: before the controllers and the static
  /// resources, so neither can take the webhook's path.
  static const int mappingOrder = -10;

  static final RegExp _secretSyntax = RegExp(r'^[A-Za-z0-9_-]{1,256}$');

  /// The header Telegram sends the secret in.
  static const String secretHeader = 'X-Telegram-Bot-Api-Secret-Token';

  /// The client that sets the webhook.
  final TelegramClient client;

  /// The secret Telegram sends with each call.
  final String secretToken;

  /// The path Telegram posts to, within [contextPath].
  final String path;

  /// The server's context path (`server.context-path`; a function's own
  /// path on a platform such as Supabase's `/<name>`), before [path]:
  /// the url set with `setWebhook` ends in both.
  final String contextPath;

  /// The public address set with `setWebhook`; `null`: not set.
  final String? url;

  /// Whether the start sets the webhook when [url] is given.
  final bool register;

  /// The networks a call may come from; empty: any.
  final List<String> allowedNetworks;

  /// Whether the last call of an answer goes into the response.
  final bool replyInResponse;

  /// The most calls Telegram makes at once.
  final int maxConnections;

  /// Whether the waiting updates are dropped when the webhook is set.
  final bool dropPendingUpdates;

  /// The kinds of update to ask for, when the webhook is set.
  final List<String>? Function()? allowedUpdates;

  /// The largest body read, in bytes.
  final int maxBodySize;

  final List<int> _secret;
  final InetAddressFilter? _networks;
  Future<void> Function(Update update)? _deliver;

  late final HttpHandler _handler = FunctionHttpHandler(_handle);

  @override
  int get order => mappingOrder;

  @override
  Future<void> start(Future<void> Function(Update update) deliver) async {
    _deliver = deliver;
    final url = this.url;
    if (!register) {
      return;
    }
    if (url == null) {
      _log.warning(
        'spring.telegram.bot.webhook.url is not set: the webhook is left as '
        'it is (set the url, or register: false to leave it to the operator)',
      );
      return;
    }
    // A url that ends in the bot's path reaches it through a proxy or a
    // platform that strips its own prefix (Supabase's /functions/v1).
    final answered = '$contextPath$path';
    if (Uri.tryParse(url)?.path case final urlPath?
        when !urlPath.endsWith(answered)) {
      _log.warning(
        'The webhook url ends in $urlPath, the bot answers $answered: a '
        'proxy must forward one to the other',
      );
    }
    await client.setWebhook(
      url: url,
      secretToken: secretToken,
      allowedUpdates: allowedUpdates?.call(),
      maxConnections: maxConnections,
      dropPendingUpdates: dropPendingUpdates ? true : null,
    );
    _log.info('The webhook is set: ${Uri.parse(url).replace(query: '')}');
  }

  @override
  Future<void> stop() async => _deliver = null;

  @override
  HttpHandler? getHandler(ServerHttpRequest request) =>
      request.method == HttpMethod.post && request.path == path
      ? _handler
      : null;

  Future<void> _handle(
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) async {
    final deliver = _deliver;
    if (deliver == null) {
      return await response.send(503, '');
    }
    if (!_fromAllowedNetwork(request.remoteAddress)) {
      _warnUnknownCaller(request.remoteAddress);
      _log.debug(
        () =>
            'A webhook call from ${request.remoteAddress} was refused: not '
            'in spring.telegram.bot.webhook.allowed-networks',
      );
      return await response.send(403, '');
    }
    final sent = request.headers[secretHeader];
    if (sent == null || !constantTimeEquals(utf8.encode(sent), _secret)) {
      _log.debug(() => 'A webhook call without the secret token was refused');
      return await response.send(401, '');
    }
    final Update update;
    try {
      final json = jsonDecode(
        await request.readBodyText(maxLength: maxBodySize),
      );
      update = Update.fromJson(json as Map<String, Object?>);
    } on PayloadTooLargeException {
      return await response.send(413, '');
    } on Object catch (error) {
      _log.debug(() => 'A webhook call that is no update was refused: $error');
      return await response.send(400, '');
    }
    if (!replyInResponse) {
      await deliver(update);
      return await response.send(200, '');
    }
    final reply = WebhookReply();
    await reply.run(() => deliver(update));
    return await switch (reply.body) {
      final body? => response.send(
        200,
        jsonEncode(body),
        contentType: 'application/json',
      ),
      null => response.send(200, ''),
    };
  }

  // A platform that does not name the caller (a Supabase Edge Function
  // sees 0.0.0.0, or nothing): every call is refused, so say it once.
  void _warnUnknownCaller(String? address) {
    if (_warnedUnknownCaller) {
      return;
    }
    final parsed = address == null ? null : IpAddress.tryParse(address);
    if (parsed != null && !_unspecified.contains(parsed.toString())) {
      return;
    }
    _warnedUnknownCaller = true;
    _log.warning(
      'A webhook call came from ${address ?? 'no address'}: the platform '
      'does not name the caller (a function behind its gateway), so '
      'spring.telegram.bot.webhook.allowed-networks refuses every call '
      '(403). Set allowed-networks: [] there; the secret token still '
      'checks each call',
    );
  }

  bool _warnedUnknownCaller = false;

  static const _unspecified = {'0.0.0.0', '::'};

  bool _fromAllowedNetwork(String? address) {
    final networks = _networks;
    if (networks == null) {
      return true;
    }
    final parsed = address == null ? null : IpAddress.tryParse(address);
    return parsed != null && networks.matches(parsed);
  }
}
