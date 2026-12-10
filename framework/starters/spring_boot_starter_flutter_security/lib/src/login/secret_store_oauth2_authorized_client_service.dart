import 'dart:convert';

import 'package:spring_boot_starter_oauth2_client/spring_boot_starter_oauth2_client.dart';

const _log = SpringLog('spring.security.oauth2.client');

/// An [OAuth2AuthorizedClientService] that keeps each client as JSON in a
/// [SecretStore]: the app's `authorizedClientService` bean.
///
/// On the `PlatformSecretStore`, the tokens of a login are in the
/// Keychain, the Android Keystore, DPAPI or the Secret Service and
/// survive a restart, so `OAuth2LoginService.restore()` logs the user
/// back in. The key is
/// `oauth2.authorized-client.<registration>.<principal>` (both
/// URI-encoded, `.` as `%2E`, so two clients never share a key: `a.b` +
/// `c` and `a` + `b.c` differ). A client stored by 0.4.x under the key
/// of that version (where a `.` stayed as it was) is still read, and
/// moved to the new key. A stored value that cannot be read (written by
/// another version, damaged) is removed and counts as none: the user
/// logs in again. A value the store cannot give now (it throws: a
/// keyring locked on Linux, a file Windows cannot decrypt now) is left
/// as it is, and [loadAuthorizedClient] fails with the store's exception:
/// a later load reads it again.
///
/// The access token's type is kept: `Bearer`, or `DPoP` for a token bound
/// to the app's DPoP key (a record without a type, written before DPoP,
/// reads as `Bearer`). With [dPoPKey], a DPoP token is stored with the
/// thumbprint of that key (RFC 7638, the token's `cnf.jkt`), and a stored
/// token bound to another key (the key was lost, deleted at logout or
/// replaced) is removed when loaded: it could no longer be used, and the
/// refresh token neither, so the user logs in again at once instead of
/// failing at the first call.
///
/// ```dart
/// @Bean()
/// OAuth2AuthorizedClientService clients(
///   SecretStore store,
///   ClientRegistrationRepository registrations,
/// ) => SecretStoreOAuth2AuthorizedClientService(store, registrations);
/// ```
///
/// The package declares it in place of the OAuth2 client's
/// `InMemoryOAuth2AuthorizedClientService` (its module comes before the
/// client's). Spring has no such service (its servers keep clients in
/// memory or in a database: `JdbcOAuth2AuthorizedClientService`).
final class SecretStoreOAuth2AuthorizedClientService
    implements OAuth2AuthorizedClientService {
  /// A service writing to [secretStore], for the registrations of
  /// [clientRegistrationRepository].
  /// [dPoPKey] (the app's `DPoPKey` bean) lets it drop DPoP tokens bound
  /// to another key.
  SecretStoreOAuth2AuthorizedClientService(
    this.secretStore,
    this.clientRegistrationRepository, {
    this.dPoPKey,
  });

  /// Where the clients are written.
  final SecretStore secretStore;

  /// The registrations; a client of an unknown registration is not
  /// loaded.
  final ClientRegistrationRepository clientRegistrationRepository;

  /// The key DPoP tokens are bound to, or `null` to keep them whatever
  /// key they are bound to.
  final DPoPKey? dPoPKey;

  /// The start of every key of a stored client (of 0.4.x too).
  static const keyPrefix = 'oauth2.authorized-client.';

  /// The key of the client of [principalName] for [clientRegistrationId]:
  /// both URI-encoded, with `.` (the separator) as `%2E`.
  static String keyOf(String clientRegistrationId, String principalName) =>
      '$keyPrefix${_part(clientRegistrationId)}'
      '.${_part(principalName)}';

  static String _part(String value) =>
      Uri.encodeComponent(value).replaceAll('.', '%2E');

  // The key of 0.4.x, where `a.b` + `c` and `a` + `b.c` met; read so a
  // login of that version survives the update.
  static String _legacyKeyOf(
    String clientRegistrationId,
    String principalName,
  ) =>
      '$keyPrefix${Uri.encodeComponent(clientRegistrationId)}'
      '.${Uri.encodeComponent(principalName)}';

  // Whether the value under the 0.4.x key is this client's (the record
  // names its registration and principal), not the other one's.
  static bool _belongsTo(
    String stored,
    String clientRegistrationId,
    String principalName,
  ) {
    try {
      final json = jsonDecode(stored);
      return json is Map<String, Object?> &&
          json['registrationId'] == clientRegistrationId &&
          json['principalName'] == principalName;
    } on FormatException {
      return false;
    }
  }

  // The 0.4.x key when it differs from the current one and holds this
  // client's record.
  Future<String?> _legacyRecord(
    String clientRegistrationId,
    String principalName,
  ) async {
    final legacy = _legacyKeyOf(clientRegistrationId, principalName);
    if (legacy == keyOf(clientRegistrationId, principalName)) {
      return null;
    }
    final stored = await secretStore.read(legacy);
    return stored != null &&
            _belongsTo(stored, clientRegistrationId, principalName)
        ? stored
        : null;
  }

  @override
  Future<OAuth2AuthorizedClient?> loadAuthorizedClient(
    String clientRegistrationId,
    String principalName,
  ) async {
    final key = keyOf(clientRegistrationId, principalName);
    var stored = await secretStore.read(key);
    if (stored == null) {
      stored = await _legacyRecord(clientRegistrationId, principalName);
      if (stored == null) {
        return null;
      }
      // Moved to the key of this version.
      await secretStore.write(key, stored);
      await secretStore.delete(
        _legacyKeyOf(clientRegistrationId, principalName),
      );
    }
    final registration = await clientRegistrationRepository
        .findByRegistrationId(clientRegistrationId);
    if (registration == null) {
      return null;
    }
    final (OAuth2AuthorizedClient, String?) decoded;
    try {
      decoded = _decode(stored, registration, principalName);
    } on Object {
      // Never log the value: it holds tokens.
      _log.warning(
        'Removing the unreadable authorized client of registration '
        "'$clientRegistrationId'",
      );
      await secretStore.delete(key);
      return null;
    }
    final (client, jkt) = decoded;
    if (jkt != null && await _boundElsewhere(jkt)) {
      _log.info(
        "The tokens of registration '$clientRegistrationId' are bound to "
        'another DPoP key (lost, deleted or replaced); removing them, the '
        'user logs in again',
      );
      await secretStore.delete(key);
      return null;
    }
    return client;
  }

  // Whether the current key is not the one of the thumbprint [jkt]. A key
  // that cannot be loaded now does not judge: the tokens stay, and the
  // request that needs a proof fails on its own.
  Future<bool> _boundElsewhere(String jkt) async {
    final key = dPoPKey;
    if (key == null) {
      return false;
    }
    try {
      return await _thumbprint(key) != jkt;
    } on Object catch (e) {
      _log.debug('The DPoP key could not be loaded (${e.runtimeType})');
      return false;
    }
  }

  static Future<String> _thumbprint(DPoPKey key) async {
    if (key is LoadableDPoPKey) {
      await key.load();
    }
    return JwkThumbprint.of(key.publicJwk);
  }

  @override
  Future<void> saveAuthorizedClient(
    OAuth2AuthorizedClient authorizedClient,
    Authentication principal,
  ) async {
    String? jkt;
    final key = dPoPKey;
    if (key != null &&
        authorizedClient.accessToken.tokenType == TokenType.dpop) {
      try {
        jkt = await _thumbprint(key);
      } on Object catch (e) {
        _log.debug('The DPoP key could not be loaded (${e.runtimeType})');
      }
    }
    final registrationId = authorizedClient.clientRegistration.registrationId;
    await secretStore.write(
      keyOf(registrationId, principal.name),
      jsonEncode(_encode(authorizedClient, principal.name, jkt)),
    );
    // No older copy left under the 0.4.x key.
    if (await _legacyRecord(registrationId, principal.name) != null) {
      await secretStore.delete(_legacyKeyOf(registrationId, principal.name));
    }
  }

  @override
  Future<void> removeAuthorizedClient(
    String clientRegistrationId,
    String principalName,
  ) async {
    await secretStore.delete(keyOf(clientRegistrationId, principalName));
    if (await _legacyRecord(clientRegistrationId, principalName) != null) {
      await secretStore.delete(
        _legacyKeyOf(clientRegistrationId, principalName),
      );
    }
  }

  static int? _millis(DateTime? time) => time?.millisecondsSinceEpoch;

  static DateTime? _time(Object? millis) => switch (millis) {
    null => null,
    final int value => DateTime.fromMillisecondsSinceEpoch(value, isUtc: true),
    _ => throw const FormatException('bad time'),
  };

  static Map<String, Object?> _encode(
    OAuth2AuthorizedClient client,
    String principalName,
    String? jkt,
  ) => {
    'version': 1,
    'registrationId': client.clientRegistration.registrationId,
    'principalName': principalName,
    'accessToken': {
      'tokenType': client.accessToken.tokenType.value,
      'value': client.accessToken.tokenValue,
      'issuedAt': _millis(client.accessToken.issuedAt),
      'expiresAt': _millis(client.accessToken.expiresAt),
      'scopes': client.accessToken.scopes.toList(),
      'jkt': ?jkt,
    },
    if (client.refreshToken case final refresh?)
      'refreshToken': {
        'value': refresh.tokenValue,
        'issuedAt': _millis(refresh.issuedAt),
        'expiresAt': _millis(refresh.expiresAt),
      },
    if (client.idToken case final idToken?) 'idToken': idToken.tokenValue,
  };

  // The client, and the thumbprint of the key its DPoP token is bound to
  // (when known).
  static (OAuth2AuthorizedClient, String?) _decode(
    String stored,
    ClientRegistration registration,
    String principalName,
  ) {
    final json = jsonDecode(stored);
    if (json is! Map<String, Object?> ||
        json['version'] != 1 ||
        json['registrationId'] != registration.registrationId ||
        json['principalName'] != principalName) {
      throw const FormatException('not an authorized client of this key');
    }
    final access = json['accessToken']! as Map<String, Object?>;
    final tokenType = switch (access['tokenType']) {
      // Written before DPoP, or by hand: a Bearer token.
      null => TokenType.bearer,
      final String type when type == TokenType.bearer.value => TokenType.bearer,
      final String type when type == TokenType.dpop.value => TokenType.dpop,
      _ => throw const FormatException('unknown token type'),
    };
    final jkt = access['jkt'] as String?;
    if (jkt != null && tokenType != TokenType.dpop) {
      throw const FormatException('a key thumbprint on a bearer token');
    }
    final refresh = json['refreshToken'] as Map<String, Object?>?;
    final idToken = json['idToken'] as String?;
    final client = OAuth2AuthorizedClient(
      registration,
      principalName,
      OAuth2AccessToken(
        tokenType,
        access['value']! as String,
        issuedAt: _time(access['issuedAt']),
        expiresAt: _time(access['expiresAt']),
        scopes: {...(access['scopes']! as List<Object?>).cast<String>()},
      ),
      refreshToken: refresh == null
          ? null
          : OAuth2RefreshToken(
              refresh['value']! as String,
              issuedAt: _time(refresh['issuedAt']),
              expiresAt: _time(refresh['expiresAt']),
            ),
      idToken: idToken == null ? null : OidcIdToken.parse(idToken),
    );
    return (client, jkt);
  }
}
