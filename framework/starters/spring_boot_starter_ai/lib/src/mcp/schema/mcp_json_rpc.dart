/// The JSON-RPC 2.0 messages MCP is made of: a request (with an id, which
/// its response answers), a notification (without one), a result and an
/// error.
///
/// MCP: `JSONRPCRequest`, `JSONRPCNotification`, `JSONRPCResultResponse`,
/// `JSONRPCErrorResponse`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.JSONRPCMessage`.
sealed class McpJsonRpcMessage {
  const McpJsonRpcMessage();

  /// The message of [json], decoded from one line or one body.
  ///
  /// Throws an [McpError] of [McpError.invalidRequest] when [json] is not
  /// a JSON-RPC 2.0 message.
  factory McpJsonRpcMessage.fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['jsonrpc'] != version) {
      throw const McpError(
        McpError.invalidRequest,
        'Not a JSON-RPC 2.0 message',
      );
    }
    final id = json['id'];
    if (id != null && id is! String && id is! int) {
      throw const McpError(
        McpError.invalidRequest,
        'A request id is a string or an integer',
      );
    }
    if (json['method'] case final String method) {
      final params = switch (json['params']) {
        null => null,
        final Map<String, Object?> map => map,
        _ => throw const McpError(
          McpError.invalidRequest,
          'The params of a request are an object',
        ),
      };
      return id == null
          ? McpJsonRpcNotification(method, params)
          : McpJsonRpcRequest(id, method, params);
    }
    if (json['error'] case final Map<String, Object?> error) {
      return McpJsonRpcErrorResponse(id, McpError.fromJson(error));
    }
    if (json.containsKey('result') && id != null) {
      return McpJsonRpcResponse(
        id,
        switch (json['result']) {
          final Map<String, Object?> result => result,
          _ => throw const McpError(
            McpError.invalidRequest,
            'The result of a response is an object',
          ),
        },
      );
    }
    throw const McpError(
      McpError.invalidRequest,
      'Neither a request, a notification, a result nor an error',
    );
  }

  /// `2.0`.
  static const version = '2.0';

  /// The message as JSON.
  Map<String, Object?> toJson();
}

/// A request: [method] with [params], answered by a response of its [id].
final class McpJsonRpcRequest extends McpJsonRpcMessage {
  /// The request [id] of [method].
  const McpJsonRpcRequest(this.id, this.method, [this.params]);

  /// A string or an integer, unique among the sender's pending requests.
  final Object id;

  /// Such as `tools/call`.
  final String method;

  /// The parameters, or `null`.
  final Map<String, Object?>? params;

  /// The `_meta` of [params], or empty.
  Map<String, Object?> get meta => switch (params?['_meta']) {
    final Map<String, Object?> meta => meta,
    _ => const {},
  };

  @override
  Map<String, Object?> toJson() => {
    'jsonrpc': McpJsonRpcMessage.version,
    'id': id,
    'method': method,
    'params': ?params,
  };
}

/// A notification: [method] with [params], not answered.
final class McpJsonRpcNotification extends McpJsonRpcMessage {
  /// The notification of [method].
  const McpJsonRpcNotification(this.method, [this.params]);

  /// Such as `notifications/progress`.
  final String method;

  /// The parameters, or `null`.
  final Map<String, Object?>? params;

  @override
  Map<String, Object?> toJson() => {
    'jsonrpc': McpJsonRpcMessage.version,
    'method': method,
    'params': ?params,
  };
}

/// The answer to the request of [id]: its [result].
final class McpJsonRpcResponse extends McpJsonRpcMessage {
  /// The result of the request [id].
  const McpJsonRpcResponse(this.id, this.result);

  /// The request's id.
  final Object id;

  /// The result.
  final Map<String, Object?> result;

  @override
  Map<String, Object?> toJson() => {
    'jsonrpc': McpJsonRpcMessage.version,
    'id': id,
    'result': result,
  };
}

/// The failure of the request of [id] (`null` when it could not be read).
final class McpJsonRpcErrorResponse extends McpJsonRpcMessage {
  /// The [error] of the request [id].
  const McpJsonRpcErrorResponse(this.id, this.error);

  /// The request's id, or `null`.
  final Object? id;

  /// What went wrong.
  final McpError error;

  @override
  Map<String, Object?> toJson() => {
    'jsonrpc': McpJsonRpcMessage.version,
    'id': ?id,
    'error': error.toJson(),
  };
}

/// A JSON-RPC error: its [code], [message] and [data]. Thrown by a
/// handler, it is the answer the client gets.
///
/// MCP: `Error` and the error codes. Spring AI (Java): the MCP Java SDK's
/// `McpError`.
final class McpError implements Exception {
  /// The error [code] with [message].
  const McpError(this.code, this.message, [this.data]);

  /// The error of [json].
  factory McpError.fromJson(Map<String, Object?> json) => McpError(
    switch (json['code']) {
      final int code => code,
      _ => internalError,
    },
    '${json['message'] ?? ''}',
    json['data'],
  );

  /// The message is not JSON.
  static const parseError = -32700;

  /// The message is not a valid request.
  static const invalidRequest = -32600;

  /// The method does not exist.
  static const methodNotFound = -32601;

  /// The parameters are not valid (and, since 2026-07-28, an unknown
  /// resource).
  static const invalidParams = -32602;

  /// The server failed.
  static const internalError = -32603;

  /// An unknown resource, before 2026-07-28.
  static const resourceNotFound = -32002;

  /// An HTTP header disagrees with the body (2026-07-28).
  static const headerMismatch = -32020;

  /// The request needs a capability the client did not declare
  /// (2026-07-28).
  static const missingRequiredClientCapability = -32021;

  /// The request's protocol version is not supported (2026-07-28).
  static const unsupportedProtocolVersion = -32022;

  /// The JSON-RPC code.
  final int code;

  /// What went wrong.
  final String message;

  /// More about it, or `null`.
  final Object? data;

  /// The error as JSON.
  Map<String, Object?> toJson() => {
    'code': code,
    'message': message,
    'data': ?data,
  };

  @override
  String toString() => 'McpError($code, $message)';
}
