import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/tool_call_arguments.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_interactions.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// The name of Google's data in an `OpaquePayload`, as Spring AI names it
/// (`GoogleGenAiChatModel.GOOGLE_PROVIDER`).
const googleGenAiProvider = 'google';

/// The last event of a streamed interaction, which is no JSON.
const googleGenAiStreamDone = '[DONE]';

/// The codes of an answer a policy, safety or content filter blocked.
const googleGenAiBlockedCodes = {
  'safety',
  'recitation',
  'language',
  'prohibited_content',
  'spii',
  'blocklist',
  'image_safety',
  'image_prohibited_content',
  'image_recitation',
  'image_other',
  'content_blocked',
};

const _transientCodes = {
  'rate_limit_exceeded',
  'too_many_requests',
  'aborted',
  'api_error',
  'internal_server_error',
  'bad_gateway',
  'service_unavailable',
  'deadline_exceeded',
  'gateway_timeout',
  'request_timeout',
};

/// The system messages of [messages] as one system instruction, apart by
/// a blank line, or `null` for none.
String? googleGenAiSystemInstruction(List<Message> messages) {
  final texts = [
    for (final message in messages)
      if (message is SystemMessage && message.text.isNotEmpty) message.text,
  ];
  return texts.isEmpty ? null : texts.join('\n\n');
}

/// [messages] (all but the system messages) as the input steps of the
/// Interactions API: each user message a `user_input` (text and files in
/// their order), the model's text and files a `model_output`, its function
/// calls, the steps it gave back unchanged (its thoughts with their
/// signatures, a server-side tool's steps), and each tool's result a
/// `function_result`.
List<GoogleGenAiStep> googleGenAiInput(List<Message> messages) => [
  for (final message in messages)
    ...switch (message) {
      SystemMessage() => const <GoogleGenAiStep>[],
      UserMessage() => [?_userInput(message)],
      AssistantMessage() => _modelSteps(message),
      ToolResponseMessage() => [
        for (final result in message.responses)
          GoogleGenAiStep(
            type: 'function_result',
            callId: result.id,
            name: result.name,
            result: result.hasMedia
                ? [
                    for (final part in result.content)
                      ?switch (part) {
                        TextPart(:final text) when text.isNotEmpty =>
                          GoogleGenAiContent.text(text),
                        MediaPart(:final media) => googleGenAiMediaContent(
                          media,
                        ),
                        _ => null,
                      },
                  ]
                : [GoogleGenAiContent.text(result.result)],
            isError: result.isError ? true : null,
          ),
      ],
    },
];

GoogleGenAiStep? _userInput(UserMessage message) {
  final content = [
    for (final part in message.parts)
      ?switch (part) {
        TextPart(:final text) when text.isNotEmpty => GoogleGenAiContent.text(
          text,
        ),
        MediaPart(:final media) => googleGenAiMediaContent(media),
        _ => null,
      },
  ];
  return content.isEmpty
      ? null
      : GoogleGenAiStep(type: 'user_input', content: content);
}

/// [media] as a content block: `image`, `audio` or `video` by its media
/// type, else a `document` (PDF, CSV, office files: the API refuses
/// another type); its bytes in base64, or its address (a public URL or a
/// Files API URI).
GoogleGenAiContent googleGenAiMediaContent(Media media) {
  final type = switch (media.mimeType) {
    final mime when mime.startsWith('image/') => 'image',
    final mime when mime.startsWith('audio/') => 'audio',
    final mime when mime.startsWith('video/') => 'video',
    _ => 'document',
  };
  return switch (media) {
    Media(:final bytes?) => GoogleGenAiContent(
      type: type,
      data: base64Encode(bytes),
      mimeType: media.mimeType,
    ),
    Media(:final uri?) => GoogleGenAiContent(
      type: type,
      uri: '$uri',
      mimeType: media.mimeType,
    ),
    _ => throw ArgumentError.value(media, 'media', 'has neither bytes nor uri'),
  };
}

// The model's parts in order: consecutive text and files as one
// model_output, each call, thought and server-side step as its own step.
List<GoogleGenAiStep> _modelSteps(AssistantMessage message) {
  final steps = <GoogleGenAiStep>[];
  final output = <GoogleGenAiContent>[];
  void flushOutput() {
    if (output.isNotEmpty) {
      steps.add(GoogleGenAiStep(type: 'model_output', content: [...output]));
      output.clear();
    }
  }

  for (final part in message.parts) {
    final blocks = switch (part) {
      TextPart(:final text) when text.isNotEmpty => [
        GoogleGenAiContent.text(text),
      ],
      MediaPart(:final media) => [googleGenAiMediaContent(media)],
      UnknownPart(
        payload: OpaquePayload(
          provider: googleGenAiProvider,
          value: {'type': 'model_output', 'content': final List<Object?> raw},
        ),
      ) =>
        [
          for (final block in raw.whereType<Map<String, Object?>>())
            _rawContent(block),
        ],
      _ => null,
    };
    if (blocks != null) {
      output.addAll(blocks);
      continue;
    }
    final step = switch (part) {
      ToolCallPart(partial: false) => GoogleGenAiStep(
        type: 'function_call',
        id: part.id,
        name: part.name,
        arguments: toolCallArgumentsObject(part.arguments),
      ),
      ReasoningPart(
        payload: OpaquePayload(
          provider: googleGenAiProvider,
          :final Map<String, Object?> value,
        ),
      ) ||
      UnknownPart(
        payload: OpaquePayload(
          provider: googleGenAiProvider,
          :final Map<String, Object?> value,
        ),
      ) => _rawStep(value),
      // Reasoning of another provider: not sent to Google.
      _ => null,
    };
    if (step != null) {
      flushOutput();
      steps.add(step);
    }
  }
  flushOutput();
  return steps;
}

GoogleGenAiStep _rawStep(Map<String, Object?> value) => GoogleGenAiStep(
  type: value['type']! as String,
  extra: {
    for (final MapEntry(:key, value: v) in value.entries)
      if (key != 'type') key: v,
  },
);

GoogleGenAiContent _rawContent(Map<String, Object?> value) =>
    GoogleGenAiContent(
      type: value['type']! as String,
      extra: {
        for (final MapEntry(:key, value: v) in value.entries)
          if (key != 'type') key: v,
      },
    );

/// The step as its JSON properties, to go back as it came.
Map<String, Object?> _rawOf(GoogleGenAiStep step) => {
  'type': step.type,
  if (step.content case final content?)
    'content': [for (final block in content) _rawOfContent(block)],
  if (step.summary case final summary?)
    'summary': [for (final block in summary) _rawOfContent(block)],
  'signature': ?step.signature,
  'id': ?step.id,
  'name': ?step.name,
  'arguments': ?step.arguments,
  'call_id': ?step.callId,
  'result': ?step.result,
  'is_error': ?step.isError,
  ...step.extra,
};

Map<String, Object?> _rawOfContent(GoogleGenAiContent block) => {
  'type': block.type,
  'text': ?block.text,
  'data': ?block.data,
  'uri': ?block.uri,
  'mime_type': ?block.mimeType,
  ...block.extra,
};

Map<String, Object?> _rawOfDelta(GoogleGenAiDelta delta) => {
  'text': ?delta.text,
  if (delta.content case final content?) 'content': _rawOfContent(content),
  'signature': ?delta.signature,
  'arguments': ?delta.arguments,
  'data': ?delta.data,
  'uri': ?delta.uri,
  'mime_type': ?delta.mimeType,
  ...delta.extra,
};

/// [tools] as the Interactions API's function tools, with Google Search
/// after them when [googleSearch] is set; `null` for none.
List<GoogleGenAiTool>? googleGenAiTools(
  List<ToolCallback> tools, {
  bool googleSearch = false,
}) => tools.isEmpty && !googleSearch
    ? null
    : [
        for (final tool in tools)
          GoogleGenAiTool(
            name: tool.definition.name,
            description: tool.definition.description,
            parameters: tool.definition.inputSchema,
          ),
        if (googleSearch) GoogleGenAiTool.googleSearch,
      ];

/// [choice] as the API's tool choice: its mode, or the allowed tools in
/// the modes `any` and `validated` when they are named.
Object? googleGenAiToolChoice(GoogleGenAiToolChoice? choice) {
  if (choice == null) {
    return null;
  }
  final names = choice.allowedFunctionNames ?? const <String>[];
  final restricts =
      choice.mode == GoogleGenAiToolChoiceMode.any ||
      choice.mode == GoogleGenAiToolChoiceMode.validated;
  if (!restricts || names.isEmpty) {
    return choice.mode.name;
  }
  return GoogleGenAiToolChoiceConfig(
    allowedTools: GoogleGenAiAllowedTools(
      mode: choice.mode.name,
      tools: names,
    ),
  );
}

/// The format [options] ask for: JSON of their `outputSchema`, else text
/// of their `responseMimeType`; `null` for the API's default.
GoogleGenAiResponseFormat? googleGenAiResponseFormat(
  GoogleGenAiChatOptions options,
) => switch ((options.outputSchema, options.responseMimeType)) {
  (final schema?, _) => GoogleGenAiResponseFormat(
    mimeType: 'application/json',
    schema: schema,
  ),
  (null, final mimeType?) => GoogleGenAiResponseFormat(mimeType: mimeType),
  (null, null) => null,
};

/// The parts of an answer's [step]: a thought (its summary as text, the
/// step kept to go back unchanged with its signature), the model's text
/// and files, a function call, or a step of another kind kept as an
/// `UnknownPart`.
List<MessagePart> googleGenAiParts(GoogleGenAiStep step) => switch (step.type) {
  'thought' => [
    ReasoningPart(
      _summaryText(step.summary),
      payload: OpaquePayload(googleGenAiProvider, _rawOf(step)),
    ),
  ],
  'model_output' => [
    for (final block in step.content ?? const <GoogleGenAiContent>[])
      _outputPart(block),
  ],
  'function_call' => [_wholeCall(step)],
  final type => [
    UnknownPart(type, OpaquePayload(googleGenAiProvider, _rawOf(step))),
  ],
};

String _summaryText(List<GoogleGenAiContent>? summary) => [
  for (final block in summary ?? const <GoogleGenAiContent>[])
    if (block.type == 'text') ?block.text,
].join();

const _files = {'image', 'audio', 'video', 'document'};

MessagePart _outputPart(GoogleGenAiContent block) => switch (block) {
  GoogleGenAiContent(type: 'text', :final text) => TextPart(text ?? ''),
  GoogleGenAiContent(:final type, :final data?) when _files.contains(type) =>
    MediaPart(Media.bytes(_mimeOf(block), base64Decode(data))),
  GoogleGenAiContent(:final type, :final uri?) when _files.contains(type) =>
    MediaPart(Media.uri(_mimeOf(block), Uri.parse(uri))),
  _ => UnknownPart(
    block.type,
    OpaquePayload(googleGenAiProvider, {
      'type': 'model_output',
      'content': [_rawOfContent(block)],
    }),
  ),
};

String _mimeOf(GoogleGenAiContent block) =>
    block.mimeType ?? 'application/octet-stream';

ToolCallPart _wholeCall(GoogleGenAiStep step, {int? index}) => ToolCallPart(
  id: step.id ?? '',
  name: step.name ?? '',
  arguments: jsonEncode(step.arguments ?? const <String, Object?>{}),
  index: index,
);

/// Why an interaction of [status] ended: of the kind `toolCall` when it
/// [called] a function or waits for its result (`requires_action`),
/// `truncated` when it is incomplete (the token limit) or needs another
/// request to go on.
ChatGenerationMetadata googleGenAiEnd(
  String? status, {
  required bool called,
}) => ChatGenerationMetadata(
  finishReason: status,
  category: switch (status) {
    'completed' when called => FinishReasonCategory.toolCall,
    'completed' => FinishReasonCategory.completed,
    'requires_action' => FinishReasonCategory.toolCall,
    'incomplete' ||
    'requires_continuation' ||
    'budget_exceeded' => FinishReasonCategory.truncated,
    null => FinishReasonCategory.unspecified,
    _ => FinishReasonCategory.other,
  },
);

/// The end of a failed interaction of [errors]: of the kind `filtered`,
/// the code its reason, when a filter blocked the answer; any other
/// failure throws, as [googleGenAiException] says.
ChatGenerationMetadata googleGenAiFailure(List<GoogleGenAiError>? errors) {
  final blocked = errors
      ?.where((error) => googleGenAiBlockedCodes.contains(_code(error)))
      .firstOrNull;
  if (blocked == null) {
    throw googleGenAiException(errors?.firstOrNull);
  }
  return ChatGenerationMetadata(
    finishReason: _code(blocked),
    category: FinishReasonCategory.filtered,
  );
}

// The code, or the last segment of a code that is a URI.
String? _code(GoogleGenAiError? error) => error?.code?.split('/').last;

/// The failure of [error]: a [TransientAiException] for one worth another
/// try (rate limits, overload, server errors, timeouts), else a
/// [NonTransientAiException].
Exception googleGenAiException(GoogleGenAiError? error) {
  final code = _code(error);
  final text = '${code ?? 'error'}: ${error?.message ?? 'no message'}';
  return _transientCodes.contains(code)
      ? TransientAiException(text, cause: error)
      : NonTransientAiException(text, cause: error);
}

/// [usage] as the starter counts it: the prompt tokens include the cached
/// ones, the completion tokens the thoughts. [extended] (Spring AI's
/// `includeExtendedUsageMetadata`, `true` by default) adds the cached
/// tokens and Google's counts as the native usage.
Usage googleGenAiUsage(GoogleGenAiUsage? usage, {bool extended = true}) =>
    usage == null
    ? Usage.empty
    : Usage(
        promptTokens: usage.totalInputTokens ?? 0,
        completionTokens:
            (usage.totalOutputTokens ?? 0) + (usage.totalThoughtTokens ?? 0),
        totalTokens: usage.totalTokens,
        cacheReadInputTokens: extended ? usage.totalCachedTokens : null,
        nativeUsage: extended ? usage : null,
      );

/// The key of the server-side tools' calls and results in an answer's
/// message metadata, as Spring AI names it.
const googleGenAiServerSideToolInvocations = 'serverSideToolInvocations';

/// [step] as Spring AI's entry of a server-side tool's call or result
/// (`google_search_call`, `url_context_result`, ...): `type` `toolCall`
/// with its `id`, `toolType` and `args`, or `toolResponse` with the
/// call's `id`, `toolType` and `response`; `null` for any other step.
///
/// Spring AI (Java): `GoogleGenAiChatModel`'s `serverSideToolInvocations`
/// (Google's SDK's tool type, such as `GOOGLE_SEARCH_WEB`; here the
/// Interactions API's, such as `google_search`).
Map<String, Object?>? googleGenAiServerSideToolInvocation(
  GoogleGenAiStep step,
) => switch (step.type) {
  'function_call' || 'function_result' => null,
  final type when type.endsWith('_call') => {
    'type': 'toolCall',
    'id': step.id ?? '',
    'toolType': type.substring(0, type.length - '_call'.length),
    'args': step.arguments ?? const <String, Object?>{},
  },
  final type when type.endsWith('_result') => {
    'type': 'toolResponse',
    'id': step.callId ?? '',
    'toolType': type.substring(0, type.length - '_result'.length),
    'response': step.result ?? const <String, Object?>{},
  },
  _ => null,
};

// The message metadata of the server-side tools' [invocations].
Map<String, Object?> _invocationsMetadata(
  List<Map<String, Object?>> invocations,
) => invocations.isEmpty
    ? const {}
    : {
        googleGenAiServerSideToolInvocations:
            List<Map<String, Object?>>.unmodifiable(invocations),
      };

/// The interaction of [entity], a successful answer of the Interactions
/// API: an error the answer carries in place of an interaction fails the
/// call ([googleGenAiException]); an interaction that did not fail and
/// has no `steps` is a [NonTransientAiException] that names the call, the
/// status, the content type and the size, never the body. A failed one
/// (a blocked prompt among them) is [googleGenAiResponse]'s to read, and
/// so are steps that are there and empty.
GoogleGenAiInteraction googleGenAiInteraction(
  ResponseEntity<GoogleGenAiInteraction> entity,
) {
  final answer = SuccessfulAnswer('The Google GenAI interaction', entity);
  final interaction = answer.body;
  if (interaction.error case final error?) {
    throw googleGenAiException(error);
  }
  if (interaction.steps == null && interaction.status != 'failed') {
    throw answer.lacking('steps');
  }
  return interaction;
}

/// [interaction] as a chat response; a failed one is `filtered` when a
/// filter blocked it, else throws its error. The server-side tools' calls
/// and results are also in the message's metadata
/// (`serverSideToolInvocations`), as Spring AI gives them; [extended] is
/// as [googleGenAiUsage]'s.
ChatResponse googleGenAiResponse(
  GoogleGenAiInteraction interaction, {
  bool extended = true,
}) {
  final steps = interaction.steps ?? const <GoogleGenAiStep>[];
  return ChatResponse(
    [
      Generation(
        AssistantMessage(
          [for (final step in steps) ...googleGenAiParts(step)],
          metadata: _invocationsMetadata([
            for (final step in steps)
              ?googleGenAiServerSideToolInvocation(step),
          ]),
        ),
        metadata: interaction.status == 'failed'
            ? googleGenAiFailure(interaction.errors)
            : googleGenAiEnd(
                interaction.status,
                called: steps.any((step) => step.type == 'function_call'),
              ),
      ),
    ],
    metadata: ChatResponseMetadata(
      id: interaction.id,
      model: interaction.model,
      usage: googleGenAiUsage(interaction.usage, extended: extended),
    ),
  );
}

/// The events of a streamed interaction (each an event's JSON, read with
/// the application's `ObjectMapper`, until `[DONE]`) as chat responses,
/// each with what is new: the text and the thoughts' summaries as they
/// come, each thought whole at its end (with its signature, to go back
/// unchanged), a function call's arguments in pieces and then whole, a
/// server-side tool's step whole, and at the end the reason and the usage.
/// An `error` event fails the stream, unless a filter blocked the answer.
/// A server-side tool's step comes with the message metadata
/// `serverSideToolInvocations` of every such step so far.
final class GoogleGenAiStreamDecoder
    extends StreamTransformerBase<String, ChatResponse> {
  /// The decoder reading each event with [mapper]; [extended] is as
  /// [googleGenAiUsage]'s.
  const GoogleGenAiStreamDecoder(this.mapper, {this.extended = true});

  /// What reads the events.
  final ObjectMapper mapper;

  /// Whether the usage has the cached tokens and Google's counts.
  final bool extended;

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<String> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<String> stream) async* {
    String? id;
    String? model;
    var called = false;
    final steps = <int, _StreamedStep>{};
    final invocations = <Map<String, Object?>>[];

    ChatResponse parts(
      List<MessagePart> parts, {
      Map<String, Object?> metadata = const {},
    }) => ChatResponse(
      [Generation(AssistantMessage(parts, metadata: metadata))],
      metadata: ChatResponseMetadata(id: id, model: model),
    );

    ChatResponse end(ChatGenerationMetadata metadata, {Usage? usage}) =>
        ChatResponse(
          [Generation(AssistantMessage(const []), metadata: metadata)],
          metadata: ChatResponseMetadata(
            id: id,
            model: model,
            usage: usage ?? Usage.empty,
          ),
        );

    await for (final data in stream) {
      final text = data.trim();
      if (text == googleGenAiStreamDone) {
        break;
      }
      if (text.isEmpty) {
        continue;
      }
      final event = mapper.readValue<GoogleGenAiStreamEvent>(text);
      final index = event.index ?? 0;
      switch (event.eventType) {
        case 'interaction.created':
          id ??= event.interaction?.id;
          model ??= event.interaction?.model;
        case 'step.start':
          if (event.step case final step?) {
            final streamed = steps[index] = _StreamedStep(step);
            if (streamed.started(index) case final started
                when started.isNotEmpty) {
              yield parts(started);
            }
          }
        case 'step.delta':
          if ((steps[index], event.delta) case (
            final streamed?,
            final delta?,
          )) {
            if (streamed.add(delta, index) case final added
                when added.isNotEmpty) {
              yield parts(added);
            }
          }
        case 'step.stop':
          if (steps.remove(index) case final streamed?) {
            called = called || streamed.type == 'function_call';
            final invocation = streamed.invocation();
            if (invocation != null) {
              invocations.add(invocation);
            }
            if (streamed.stopped(index) case final stopped
                when stopped.isNotEmpty) {
              yield parts(
                stopped,
                metadata: invocation == null
                    ? const {}
                    : _invocationsMetadata(invocations),
              );
            }
          }
        case 'interaction.completed':
          final interaction =
              event.interaction ?? const GoogleGenAiInteraction();
          id ??= interaction.id;
          model ??= interaction.model;
          yield end(
            interaction.status == 'failed'
                ? googleGenAiFailure(interaction.errors)
                : googleGenAiEnd(interaction.status, called: called),
            usage: googleGenAiUsage(interaction.usage, extended: extended),
          );
        case 'error':
          yield end(googleGenAiFailure([?event.error]));
      }
    }
  }
}

// A step of a stream, from its start to its stop: what its deltas added.
final class _StreamedStep {
  _StreamedStep(this._start) : raw = _rawOf(_start);

  final GoogleGenAiStep _start;

  // The step as it came so far (a thought's summary and signature, a
  // server-side tool step's pieces).
  final Map<String, Object?> raw;

  final StringBuffer _arguments = StringBuffer();

  String get type => _start.type;

  // Spring AI's entry of the step when it is a server-side tool's, with
  // what its deltas added.
  Map<String, Object?>? invocation() => googleGenAiServerSideToolInvocation(
    GoogleGenAiStep(
      type: type,
      id: raw['id'] as String?,
      callId: raw['call_id'] as String?,
      arguments: raw['arguments'],
      result: raw['result'],
    ),
  );

  List<MessagePart> started(int index) => switch (type) {
    'thought' => [
      if (_summaryText(_start.summary) case final text when text.isNotEmpty)
        ReasoningPart(text),
    ],
    'model_output' => [
      for (final block in _start.content ?? const <GoogleGenAiContent>[])
        if (block.type != 'text' || (block.text ?? '').isNotEmpty)
          _outputPart(block),
    ],
    'function_call' => [
      ToolCallPart(
        id: _start.id ?? '',
        name: _start.name ?? '',
        arguments: '',
        partial: true,
        index: index,
      ),
    ],
    _ => const [],
  };

  List<MessagePart> add(GoogleGenAiDelta delta, int index) {
    switch (delta.type) {
      case 'text':
        final text = delta.text ?? '';
        return text.isEmpty ? const [] : [TextPart(text)];
      case 'thought_summary':
        final block = delta.content;
        if (block == null) {
          return const [];
        }
        raw['summary'] = [
          ...?raw['summary'] as List<Object?>?,
          _rawOfContent(block),
        ];
        final text = block.type == 'text' ? block.text ?? '' : '';
        return text.isEmpty ? const [] : [ReasoningPart(text)];
      case 'thought_signature':
        raw['signature'] = delta.signature;
        return const [];
      case 'arguments_delta':
        final piece = switch (delta.arguments) {
          final String text => text,
          _ => '',
        };
        _arguments.write(piece);
        return [
          ToolCallPart(
            id: _start.id ?? '',
            name: _start.name ?? '',
            arguments: piece,
            partial: true,
            index: index,
          ),
        ];
      case 'text_annotation_delta':
        return const [];
      case final kind when type == 'model_output' && _files.contains(kind):
        return [
          _outputPart(
            GoogleGenAiContent(
              type: kind,
              data: delta.data,
              uri: delta.uri,
              mimeType: delta.mimeType,
            ),
          ),
        ];
      default:
        if (!_streamedKinds.contains(type)) {
          raw.addAll(_rawOfDelta(delta));
        }
        return const [];
    }
  }

  List<MessagePart> stopped(int index) => switch (type) {
    'thought' => [
      ReasoningPart('', payload: OpaquePayload(googleGenAiProvider, {...raw})),
    ],
    'function_call' => [
      if (_arguments.isEmpty)
        _wholeCall(_start, index: index)
      else
        ToolCallPart(
          id: _start.id ?? '',
          name: _start.name ?? '',
          arguments: _arguments.toString(),
          index: index,
        ),
    ],
    'model_output' => const [],
    _ => [
      UnknownPart(type, OpaquePayload(googleGenAiProvider, {...raw})),
    ],
  };
}

const _streamedKinds = {'thought', 'model_output', 'function_call'};
