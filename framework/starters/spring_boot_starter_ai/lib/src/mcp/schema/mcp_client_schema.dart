import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_fields.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';
import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_schema.dart';

/// A root: a directory or a file the client lets the server work in,
/// such as `file:///home/ana/books`.
///
/// MCP: `Root`. Spring AI (Java): the MCP Java SDK's `McpSchema.Root`.
final class McpRoot {
  /// The root at [uri].
  const McpRoot(this.uri, {this.name, this.meta});

  /// The root of [json].
  factory McpRoot.fromJson(Map<String, Object?> json) => McpRoot(
    McpJsonFields.requiredString(json, 'uri'),
    name: McpJsonFields.string(json, 'name'),
    meta: McpJsonFields.object(json, '_meta'),
  );

  /// Where it is, a `file://` URI.
  final String uri;

  /// Its name for people, or `null`.
  final String? name;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {'uri': uri, 'name': ?name, '_meta': ?meta};
}

/// A message of a sampling request or its result: its [role] and its
/// [content] blocks.
///
/// MCP: `SamplingMessage`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.SamplingMessage`.
final class McpSamplingMessage {
  /// The message of [role] with [content].
  const McpSamplingMessage(this.role, this.content);

  /// A message of [role] with the text [text].
  McpSamplingMessage.text(this.role, String text)
    : content = [McpTextContent(text)];

  /// The message of [json] (its `content` one block or a list of them).
  factory McpSamplingMessage.fromJson(Map<String, Object?> json) =>
      McpSamplingMessage(
        McpRole.of('${json['role']}'),
        _contents(json['content']),
      );

  /// Who says it.
  final McpRole role;

  /// What it says.
  final List<McpContent> content;

  /// As JSON: one block as an object, several as a list.
  Map<String, Object?> toJson() => {
    'role': role.name,
    'content': _contentJson(content),
  };
}

/// What the server would like of the model a client samples: a few
/// names ([hints]) and how much cost, speed and intelligence matter (0 to
/// 1).
///
/// MCP: `ModelPreferences`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.ModelPreferences`.
final class McpModelPreferences {
  /// The preferences.
  const McpModelPreferences({
    this.hints = const [],
    this.costPriority,
    this.speedPriority,
    this.intelligencePriority,
  });

  /// The preferences of [json].
  factory McpModelPreferences.fromJson(Map<String, Object?> json) =>
      McpModelPreferences(
        hints: [
          for (final hint in McpJsonFields.objects(json, 'hints'))
            if (hint case {'name': final String name}) name,
        ],
        costPriority: McpJsonFields.number(json, 'costPriority')?.toDouble(),
        speedPriority: McpJsonFields.number(json, 'speedPriority')?.toDouble(),
        intelligencePriority: McpJsonFields.number(
          json,
          'intelligencePriority',
        )?.toDouble(),
      );

  /// Names of models, or parts of them, such as `claude`.
  final List<String> hints;

  /// How much a low cost matters, or `null`.
  final double? costPriority;

  /// How much a fast answer matters, or `null`.
  final double? speedPriority;

  /// How much a capable model matters, or `null`.
  final double? intelligencePriority;

  /// As JSON.
  Map<String, Object?> toJson() => {
    if (hints.isNotEmpty)
      'hints': [
        for (final name in hints) {'name': name},
      ],
    'costPriority': ?costPriority,
    'speedPriority': ?speedPriority,
    'intelligencePriority': ?intelligencePriority,
  };
}

/// A server's request that the client ask its model: the [messages], at
/// most [maxTokens] of answer, a [systemPrompt] and the server's
/// [modelPreferences].
///
/// MCP: `CreateMessageRequest` (`sampling/createMessage`). Spring AI
/// (Java): the MCP Java SDK's `McpSchema.CreateMessageRequest`.
final class McpCreateMessageRequest {
  /// The request of [messages].
  const McpCreateMessageRequest(
    this.messages, {
    required this.maxTokens,
    this.systemPrompt,
    this.modelPreferences,
    this.includeContext,
    this.temperature,
    this.stopSequences = const [],
    this.metadata,
    this.meta,
  });

  /// The request of [json] (the `params` of `sampling/createMessage`).
  factory McpCreateMessageRequest.fromJson(Map<String, Object?> json) =>
      McpCreateMessageRequest(
        [
          for (final message in McpJsonFields.objects(json, 'messages'))
            McpSamplingMessage.fromJson(message),
        ],
        maxTokens: McpJsonFields.number(json, 'maxTokens')?.toInt() ?? 0,
        systemPrompt: McpJsonFields.string(json, 'systemPrompt'),
        modelPreferences: switch (json['modelPreferences']) {
          final Map<String, Object?> map => McpModelPreferences.fromJson(map),
          _ => null,
        },
        includeContext: McpJsonFields.string(json, 'includeContext'),
        temperature: McpJsonFields.number(json, 'temperature')?.toDouble(),
        stopSequences: McpJsonFields.strings(json, 'stopSequences'),
        metadata: McpJsonFields.object(json, 'metadata'),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// The conversation.
  final List<McpSamplingMessage> messages;

  /// The most tokens of the answer.
  final int maxTokens;

  /// The system prompt, or `null`.
  final String? systemPrompt;

  /// The server's preferences, or `null`.
  final McpModelPreferences? modelPreferences;

  /// Which MCP context to add: `none`, `thisServer` or `allServers`, or
  /// `null`.
  final String? includeContext;

  /// The temperature, or `null`.
  final double? temperature;

  /// Where the answer stops.
  final List<String> stopSequences;

  /// Settings for the model's provider, or `null`.
  final Map<String, Object?>? metadata;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'messages': [for (final message in messages) message.toJson()],
    'maxTokens': maxTokens,
    'systemPrompt': ?systemPrompt,
    if (modelPreferences case final preferences?)
      'modelPreferences': preferences.toJson(),
    'includeContext': ?includeContext,
    'temperature': ?temperature,
    if (stopSequences.isNotEmpty) 'stopSequences': stopSequences,
    'metadata': ?metadata,
    '_meta': ?meta,
  };
}

/// What the client's model answered a sampling request: its [content],
/// the [model] that wrote it and why it stopped.
///
/// MCP: `CreateMessageResult`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.CreateMessageResult`.
final class McpCreateMessageResult {
  /// The answer [content] of [model].
  const McpCreateMessageResult(
    this.content, {
    required this.model,
    this.role = McpRole.assistant,
    this.stopReason,
    this.meta,
  });

  /// The text [text] of [model].
  McpCreateMessageResult.text(
    String text, {
    required this.model,
    this.role = McpRole.assistant,
    this.stopReason,
    this.meta,
  }) : content = [McpTextContent(text)];

  /// The result of [json].
  factory McpCreateMessageResult.fromJson(Map<String, Object?> json) =>
      McpCreateMessageResult(
        _contents(json['content']),
        model: McpJsonFields.requiredString(json, 'model'),
        role: McpRole.of('${json['role'] ?? 'assistant'}'),
        stopReason: McpJsonFields.string(json, 'stopReason'),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// What the model said.
  final List<McpContent> content;

  /// Which model said it.
  final String model;

  /// Who said it, the model.
  final McpRole role;

  /// Why it stopped (`endTurn`, `stopSequence`, `maxTokens`), or `null`.
  final String? stopReason;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON: one block as an object, several as a list.
  Map<String, Object?> toJson() => {
    'role': role.name,
    'content': _contentJson(content),
    'model': model,
    'stopReason': ?stopReason,
    '_meta': ?meta,
  };
}

/// A server's request that the client ask its user: a [message] and the
/// [requestedSchema] of the answer (a form), or, with [mode] `url`, a
/// page at [url] to open.
///
/// MCP: `ElicitRequest` (`elicitation/create`). Spring AI (Java): the MCP
/// Java SDK's `McpSchema.ElicitRequest`.
final class McpElicitRequest {
  /// The request of [message].
  const McpElicitRequest(
    this.message, {
    this.requestedSchema,
    this.mode = form,
    this.url,
    this.elicitationId,
    this.meta,
  });

  /// The request of [json] (the `params` of `elicitation/create`).
  factory McpElicitRequest.fromJson(Map<String, Object?> json) =>
      McpElicitRequest(
        '${json['message'] ?? ''}',
        requestedSchema: McpJsonFields.object(json, 'requestedSchema'),
        mode: McpJsonFields.string(json, 'mode') ?? form,
        url: McpJsonFields.string(json, 'url'),
        elicitationId: McpJsonFields.string(json, 'elicitationId'),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// A form, the answer's [requestedSchema].
  static const form = 'form';

  /// A page the user opens at [url] (2025-11-25).
  static const urlMode = 'url';

  /// What to ask.
  final String message;

  /// The JSON schema of the answer (a flat object), or `null`.
  final Map<String, Object?>? requestedSchema;

  /// [form] or [urlMode].
  final String mode;

  /// The page, with [urlMode].
  final String? url;

  /// The id of the elicitation, with [urlMode].
  final String? elicitationId;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON (a form's `mode` left out, as the revisions before
  /// 2025-11-25 have none).
  Map<String, Object?> toJson() => {
    if (mode != form) 'mode': mode,
    'message': message,
    'requestedSchema': ?requestedSchema,
    'url': ?url,
    'elicitationId': ?elicitationId,
    '_meta': ?meta,
  };
}

/// What the user did with an elicitation.
///
/// MCP: `ElicitResult.action`.
enum McpElicitAction {
  /// Answered.
  accept,

  /// Refused.
  decline,

  /// Closed it without a choice.
  cancel;

  /// The action named [name] (`cancel` when unknown).
  static McpElicitAction of(Object? name) =>
      [
        for (final action in values)
          if (action.name == name) action,
      ].firstOrNull ??
      cancel;
}

/// The user's answer to an elicitation: the [action] and, when accepted,
/// the [content] of the form.
///
/// MCP: `ElicitResult`. Spring AI (Java): the MCP Java SDK's
/// `McpSchema.ElicitResult`.
final class McpElicitResult {
  /// The answer [action] with [content].
  const McpElicitResult(this.action, {this.content, this.meta});

  /// The result of [json].
  factory McpElicitResult.fromJson(Map<String, Object?> json) =>
      McpElicitResult(
        McpElicitAction.of(json['action']),
        content: McpJsonFields.object(json, 'content'),
        meta: McpJsonFields.object(json, '_meta'),
      );

  /// What the user did.
  final McpElicitAction action;

  /// The form's values, when accepted, or `null`.
  final Map<String, Object?>? content;

  /// Its `_meta`, or `null`.
  final Map<String, Object?>? meta;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'action': action.name,
    'content': ?content,
    '_meta': ?meta,
  };
}

/// A server's log message: its [level], the [logger] and the [data].
///
/// MCP: `LoggingMessageNotification` (`notifications/message`). Spring AI
/// (Java): the MCP Java SDK's `McpSchema.LoggingMessageNotification`.
final class McpLoggingMessage {
  /// The message [data] of [level].
  const McpLoggingMessage(this.level, this.data, {this.logger});

  /// The message of [json] (the notification's `params`).
  factory McpLoggingMessage.fromJson(Map<String, Object?> json) =>
      McpLoggingMessage(
        McpLoggingLevel.of(json['level']) ?? McpLoggingLevel.info,
        json['data'],
        logger: switch (json['logger']) {
          final String logger => logger,
          _ => null,
        },
      );

  /// How severe it is.
  final McpLoggingLevel level;

  /// What it says, any JSON.
  final Object? data;

  /// Who wrote it, or `null`.
  final String? logger;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'level': level.name,
    'logger': ?logger,
    'data': data,
  };
}

/// How far a request of the client is: [progress] of [total], with a
/// [message].
///
/// MCP: `ProgressNotification` (`notifications/progress`). Spring AI
/// (Java): the MCP Java SDK's `McpSchema.ProgressNotification`.
final class McpProgressNotification {
  /// The progress of the request whose token is [progressToken].
  const McpProgressNotification(
    this.progressToken,
    this.progress, {
    this.total,
    this.message,
  });

  /// The progress of [json] (the notification's `params`).
  factory McpProgressNotification.fromJson(Map<String, Object?> json) =>
      McpProgressNotification(
        json['progressToken'],
        switch (json['progress']) {
          final num progress => progress,
          _ => 0,
        },
        total: switch (json['total']) {
          final num total => total,
          _ => null,
        },
        message: switch (json['message']) {
          final String message => message,
          _ => null,
        },
      );

  /// The token of the request it is about.
  final Object? progressToken;

  /// How far it is.
  final num progress;

  /// How far it goes, or `null`.
  final num? total;

  /// What it does now, or `null`.
  final String? message;

  /// As JSON.
  Map<String, Object?> toJson() => {
    'progressToken': progressToken,
    'progress': progress,
    'total': ?total,
    'message': ?message,
  };
}

List<McpContent> _contents(Object? json) => switch (json) {
  null => const [],
  final Map<String, Object?> block => [McpContent.fromJson(block)],
  final List<Object?> blocks => [
    for (final block in blocks)
      if (block case final Map<String, Object?> object)
        McpContent.fromJson(object)
      else
        throw const McpError(
          McpError.invalidParams,
          'The field content is not an object or a list of objects',
        ),
  ],
  _ => throw const McpError(
    McpError.invalidParams,
    'The field content is not an object or a list of objects',
  ),
};

Object _contentJson(List<McpContent> content) => content.length == 1
    ? content.single.toJson()
    : [for (final block in content) block.toJson()];
