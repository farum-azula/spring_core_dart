import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show IsolateInfo, Sha256, SpringLog;

/// What the state of an input-required result is bound to: the request
/// it answered ([method], the tool, resource or prompt [name], its
/// [arguments]) and who sent it ([principal], the name of the transport's
/// authenticated principal). A retry that differs in one of them gets no
/// state back.
final class McpRequestStateBinding {
  /// The binding of a request.
  const McpRequestStateBinding({
    required this.method,
    required this.name,
    this.arguments,
    this.principal,
  });

  /// The request's method: `tools/call`, `resources/read` or
  /// `prompts/get`.
  final String method;

  /// The tool's or prompt's name, the resource's URI.
  final String name;

  /// The request's arguments (a tool's or a prompt's), or `null`.
  final Object? arguments;

  /// The name of the authenticated principal, or `null` for none.
  final String? principal;

  /// A digest of [arguments]: SHA-256 of their JSON with every object's
  /// keys sorted, so the order a client writes them in does not count.
  String get argumentsDigest =>
      Sha256.hex(Sha256.digest(utf8.encode(jsonEncode(_sorted(arguments)))));

  static Object? _sorted(Object? json) => switch (json) {
    final Map<Object?, Object?> map => {
      for (final key in map.keys.map((k) => '$k').toList()..sort())
        key: _sorted(map[key]),
    },
    final List<Object?> list => [for (final item in list) _sorted(item)],
    _ => json,
  };
}

/// Seals the state a server gives an input-required result (so its client
/// cannot change it) and opens it on the client's retry: a state it did
/// not seal, sealed for another request or principal, or past its time,
/// opens to `null` and the retry is refused (`-32602`). A bean of it
/// replaces the HMAC one of the properties; one that encrypts (AEAD) also
/// hides the state from the client, which the HMAC one does not.
///
/// MCP: the `requestState` of a multi round-trip request, which a server
/// must treat as an attacker's and protect when it matters. Spring AI
/// (Java): the MCP Java SDK's `RequestStateCodec`.
abstract interface class McpRequestStateCodec {
  /// [state], sealed for the request of [binding].
  String seal(McpRequestStateBinding binding, String state);

  /// The state [sealed] holds, or `null` when it was not sealed by this
  /// codec for the request of [binding], or has expired.
  String? open(McpRequestStateBinding binding, String sealed);
}

/// The default [McpRequestStateCodec]: HMAC-SHA-256 over a small JSON
/// payload that binds the state to its request's method, tool, resource
/// or prompt, a digest of its arguments, the principal of the transport,
/// and an expiry ([ttl]). It bounds the replay of a state; it does not
/// make it single-use (a handler that must enforce one use keeps that
/// itself).
///
/// Without a `key` it takes the key of the process, derived from random
/// bytes drawn once for it (`IsolateInfo.processSecret`), and warns the
/// first time it seals. Every isolate of the process has that key, so
/// with a pool of server isolates (`server.isolates.count`) a retry that
/// reaches another isolate still opens its state; another process (an
/// instance behind a load balancer, a restart) has another, so instances
/// share a key (`spring.ai.mcp.server.modern.request-state-secret`).
///
/// ```dart
/// import 'dart:io';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// // Programmatic: a server of its own.
/// McpServer libraryServer() => McpServer(
///   const McpImplementation(name: 'library', version: '1.0.0'),
///   requestStateCodec: McpHmacRequestStateCodec.ofSecret(
///     Platform.environment['MCP_REQUEST_STATE_SECRET']!,
///     ttl: const Duration(minutes: 5),
///   ),
/// );
/// ```
///
/// ```yaml
/// # Declarative.
/// spring.ai.mcp.server.modern:
///   request-state-secret: ${MCP_REQUEST_STATE_SECRET}  # 32 bytes or more
///   request-state-ttl: 5m
/// ```
///
/// Spring AI (Java): the MCP Java SDK's `HmacRequestStateCodec` (whose
/// auto-configured codec binds the method and the primitive only; the
/// principal and the arguments are bound here as well).
final class McpHmacRequestStateCodec implements McpRequestStateCodec {
  /// The codec of [key] (at least [minKeyLength] bytes; without one, the
  /// key of the process: see the class) with states valid for [ttl] (more
  /// than zero).
  McpHmacRequestStateCodec({
    List<int>? key,
    this.ttl = defaultTtl,
    DateTime Function()? clock,
  }) : _key = key == null ? _processKey() : Uint8List.fromList(key),
       _randomKeyUsed = key == null,
       _clock = clock ?? DateTime.now {
    if (key != null && key.length < minKeyLength) {
      throw ArgumentError.value(
        '${key.length} bytes',
        'key',
        'must be at least $minKeyLength bytes',
      );
    }
    if (ttl <= Duration.zero) {
      throw ArgumentError.value(ttl, 'ttl', 'must be more than zero');
    }
  }

  /// The codec of the UTF-8 bytes of [secret] (at least [minKeyLength]
  /// bytes, or an [ArgumentError] naming
  /// `spring.ai.mcp.server.modern.request-state-secret`).
  factory McpHmacRequestStateCodec.ofSecret(
    String secret, {
    Duration ttl = defaultTtl,
    DateTime Function()? clock,
  }) {
    final key = utf8.encode(secret);
    if (key.length < minKeyLength) {
      throw ArgumentError(
        'spring.ai.mcp.server.modern.request-state-secret must be at least '
        '$minKeyLength bytes; it is ${key.length}',
      );
    }
    return McpHmacRequestStateCodec(key: key, ttl: ttl, clock: clock);
  }

  /// The shortest key, in bytes.
  static const minKeyLength = 32;

  /// How long a state is valid unless given: 10 minutes, as the MCP Java
  /// SDK's.
  static const defaultTtl = Duration(minutes: 10);

  static const _log = SpringLog('spring.ai.mcp.server');
  static const _version = 1;

  /// How long a state is valid.
  final Duration ttl;

  final Uint8List _key;
  final DateTime Function() _clock;
  bool _randomKeyUsed;

  // The key of a codec without one: an HMAC of the codec's name over the
  // process's random bytes, the same in every isolate of the process and
  // in no other process.
  static Uint8List _processKey() => Sha256.hmac(
    IsolateInfo.processSecret,
    utf8.encode('MCP request states'),
  );

  @override
  String seal(McpRequestStateBinding binding, String state) {
    if (_randomKeyUsed) {
      _randomKeyUsed = false;
      _log.warning(
        'No spring.ai.mcp.server.modern.request-state-secret: the request '
        'states of input-required results are sealed with a random key of '
        'this process (shared by its isolates), which another instance, or '
        'this one after a restart, cannot open; set the same secret on '
        'every instance behind a load balancer',
      );
    }
    final payload = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'v': _version,
              's': state,
              'exp': _clock().add(ttl).millisecondsSinceEpoch,
              'p': binding.principal,
              'm': binding.method,
              'n': binding.name,
              'a': binding.argumentsDigest,
            }),
          ),
        )
        .replaceAll('=', '');
    final mac = base64Url
        .encode(Sha256.hmac(_key, utf8.encode(payload)))
        .replaceAll('=', '');
    return '$payload.$mac';
  }

  @override
  String? open(McpRequestStateBinding binding, String sealed) {
    final dot = sealed.lastIndexOf('.');
    if (dot <= 0) {
      return null;
    }
    final payload = sealed.substring(0, dot);
    final Uint8List mac;
    final Object? json;
    try {
      mac = base64Url.decode(base64Url.normalize(sealed.substring(dot + 1)));
      if (!_equal(mac, Sha256.hmac(_key, utf8.encode(payload)))) {
        return null;
      }
      json = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      );
    } on FormatException {
      return null;
    }
    return switch (json) {
      final Map<String, Object?> fields &&
              {
                'v': _version,
                's': final String state,
                'exp': final int expiry,
                'm': final String method,
                'n': final String name,
                'a': final String arguments,
              }
          when expiry >= _clock().millisecondsSinceEpoch &&
              fields['p'] == binding.principal &&
              method == binding.method &&
              name == binding.name &&
              arguments == binding.argumentsDigest =>
        state,
      _ => null,
    };
  }

  // Compares in a time that does not depend on where they differ.
  static bool _equal(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}
