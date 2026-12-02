import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_client_schema.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// A request of a server that its client fulfils before it asks again, in
/// an [McpInputRequiredResult]: an elicitation ([McpInputRequest.elicit]),
/// a sampling ([McpInputRequest.createMessage], deprecated in 2026-07-28)
/// or the client's roots ([McpInputRequest.listRoots], deprecated too).
///
/// MCP: `InputRequest` (2026-07-28: `ElicitRequest`,
/// `CreateMessageRequest`, `ListRootsRequest`). Spring AI (Java): the MCP
/// Java SDK's `InputRequest`.
final class McpInputRequest {
  /// The request of [method] with [params].
  const McpInputRequest(this.method, [this.params]);

  /// Asks the client's user, as [request] says (a form, or a page with
  /// its `url` mode).
  McpInputRequest.elicit(McpElicitRequest request)
    : this(elicitMethod, request.toJson());

  /// Asks the client's model, as [request] says.
  McpInputRequest.createMessage(McpCreateMessageRequest request)
    : this(createMessageMethod, request.toJson());

  /// Asks for the client's roots.
  const McpInputRequest.listRoots() : this(listRootsMethod);

  /// The request of [json]; one without a `method` is an [McpError].
  factory McpInputRequest.fromJson(Map<String, Object?> json) =>
      McpInputRequest(
        McpJsonFields.requiredString(json, 'method'),
        McpJsonFields.object(json, 'params'),
      );

  /// An elicitation's method.
  static const elicitMethod = 'elicitation/create';

  /// A sampling's method.
  static const createMessageMethod = 'sampling/createMessage';

  /// The roots' method.
  static const listRootsMethod = 'roots/list';

  /// The method, such as [elicitMethod].
  final String method;

  /// Its params, or `null`.
  final Map<String, Object?>? params;

  /// The elicitation it asks for, or `null` for another method.
  McpElicitRequest? get elicitRequest => method == elicitMethod
      ? McpElicitRequest.fromJson(params ?? const {})
      : null;

  /// The sampling it asks for, or `null` for another method.
  McpCreateMessageRequest? get createMessageRequest =>
      method == createMessageMethod
      ? McpCreateMessageRequest.fromJson(params ?? const {})
      : null;

  /// As JSON.
  Map<String, Object?> toJson() => {'method': method, 'params': ?params};
}

/// The answer of a 2026-07-28 request that needs input before it is done
/// (a multi round-trip request): the client fulfils the [inputRequests]
/// (each answer under its key) and asks again with the answers
/// (`inputResponses`) and the [requestState] as it came. A tool's,
/// resource's or prompt's handler returns it; the server seals the
/// [requestState] it gives (so a client cannot change it; the default
/// codec signs it, it does not hide it: keep secrets out of it), opens it
/// on the retry and hands it, verified, to the handler
/// (`McpRequestContext.requestState`). At least one of the two is set.
///
/// ```dart
/// McpCallToolOutcome book(McpRequestContext context, int guests) {
///   final confirmation = context.elicitResult('confirm');
///   if (confirmation == null) {
///     return McpInputRequiredResult.elicit(
///       'confirm',
///       McpElicitRequest(
///         'Book a table for $guests?',
///         requestedSchema: const {
///           'type': 'object',
///           'properties': {
///             'ok': {'type': 'boolean'},
///           },
///         },
///       ),
///       requestState: 'guests=$guests',
///     );
///   }
///   final booked =
///       confirmation.action == McpElicitAction.accept &&
///       confirmation.content?['ok'] == true;
///   return McpCallToolResult.text(booked ? 'Booked' : 'Not booked');
/// }
/// ```
///
/// MCP: `InputRequiredResult` (`resultType: input_required`, SEP-2322).
/// Spring AI (Java): the MCP Java SDK's `InputRequiredResult`.
final class McpInputRequiredResult
    implements McpCallToolOutcome, McpReadResourceOutcome, McpGetPromptOutcome {
  /// The result of [inputRequests] (by a key of the server's) and
  /// [requestState]; neither is an [ArgumentError].
  McpInputRequiredResult({
    Map<String, McpInputRequest> inputRequests = const {},
    this.requestState,
    this.meta,
  }) : inputRequests = Map.unmodifiable(inputRequests) {
    if (inputRequests.isEmpty && requestState == null) {
      throw ArgumentError(
        'An input-required result needs input requests or a request state',
      );
    }
  }

  /// The result that asks the client's user [request], answered under
  /// [key].
  factory McpInputRequiredResult.elicit(
    String key,
    McpElicitRequest request, {
    String? requestState,
  }) => McpInputRequiredResult(
    inputRequests: {key: McpInputRequest.elicit(request)},
    requestState: requestState,
  );

  /// The result of [json]; an input request that is no object is an
  /// [McpError].
  factory McpInputRequiredResult.fromJson(Map<String, Object?> json) {
    final requests = switch (json['inputRequests']) {
      null => const <String, McpInputRequest>{},
      final Map<String, Object?> map => {
        for (final MapEntry(:key, :value) in map.entries)
          key: switch (value) {
            final Map<String, Object?> request => McpInputRequest.fromJson(
              request,
            ),
            _ => throw McpError(
              McpError.internalError,
              "The input request '$key' is no object",
            ),
          },
      },
      _ => throw const McpError(
        McpError.internalError,
        'The inputRequests of an input-required result are no object',
      ),
    };
    final state = json['requestState'];
    if (state != null && state is! String) {
      throw const McpError(
        McpError.internalError,
        'The requestState of an input-required result is no string',
      );
    }
    if (requests.isEmpty && state == null) {
      throw const McpError(
        McpError.internalError,
        'An input-required result has neither input requests nor a request '
        'state',
      );
    }
    return McpInputRequiredResult(
      inputRequests: requests,
      requestState: state as String?,
      meta: McpJsonFields.object(json, '_meta'),
    );
  }

  /// The `resultType` of such a result.
  static const resultType = 'input_required';

  /// What the client fulfils, by the server's keys.
  final Map<String, McpInputRequest> inputRequests;

  /// The state the client sends back as it came, or `null`.
  final String? requestState;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  @override
  Map<String, Object?> toJson() => {
    'resultType': resultType,
    if (inputRequests.isNotEmpty)
      'inputRequests': {
        for (final MapEntry(:key, :value) in inputRequests.entries)
          key: value.toJson(),
      },
    'requestState': ?requestState,
    '_meta': ?meta,
  };
}
