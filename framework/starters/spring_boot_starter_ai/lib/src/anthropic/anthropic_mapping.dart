import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/src/anthropic/anthropic_cache_eligibility_resolver.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_cache_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_chat_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_citations.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_web_search.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/tool_call_arguments.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// The name of Anthropic's data in an `OpaquePayload`.
const anthropicProvider = 'anthropic';

/// The request of [messages] for [model] with [options] (the defaults and
/// the prompt's merged): the system blocks, the turns with the citation
/// documents before the first user message, the application's tools and
/// Anthropic's (the web search, the code execution of the Agent Skills),
/// the tool choice, and the prompt cache breakpoints the cache options
/// allow, 4 at most, counted in this order: the system prompt, the
/// citation documents, the last user text, the last tool result, the last
/// tool (past the 4th, the later ones are left out).
///
/// Spring AI (Java): `AnthropicChatModel.createRequest`.
AnthropicRequest anthropicRequest(
  String model,
  List<Message> messages,
  AnthropicChatOptions options, {
  bool? stream,
}) {
  options.validateCitationConsistency();
  final cache = AnthropicCacheEligibilityResolver(options.cacheOptions);
  final system = _system(messages, options.cacheOptions, cache);
  final turns = _turns(messages, options, cache);

  final definitions = [
    for (final tool in options.toolCallbacks) tool.definition,
  ];
  final tools = <AnthropicTool>[];
  if (definitions.isNotEmpty) {
    final control = cache.resolveToolCacheControl();
    for (final (i, definition) in definitions.indexed) {
      final cached = control != null && i == definitions.length - 1;
      tools.add(
        AnthropicTool(
          name: definition.name,
          description: definition.description,
          inputSchema: definition.inputSchema,
          cacheControl: cached ? control : null,
        ),
      );
      if (cached) {
        cache.useCacheBlock();
      }
    }
  }
  if (options.webSearchTool case final webSearch?) {
    tools.add(AnthropicTool.webSearch(webSearch));
  }
  final disableParallel = options.disableParallelToolUse ?? false;
  final toolChoice = tools.isEmpty
      ? null
      : switch (options.toolChoice) {
          final choice? when disableParallel =>
            choice.withParallelToolUseDisabled(),
          final choice? => choice,
          null when disableParallel => const AnthropicToolChoice.auto(
            disableParallelToolUse: true,
          ),
          null => null,
        };

  final skills = options.skillContainer;
  if (skills != null &&
      !definitions.any((d) => d.name.contains('code_execution'))) {
    tools.add(const AnthropicTool.codeExecution());
  }

  final stops = options.stopSequences;
  return AnthropicRequest(
    model: model,
    maxTokens: options.maxTokens ?? 4096,
    system: system,
    messages: turns,
    tools: tools.isEmpty ? null : tools,
    toolChoice: toolChoice,
    thinking: options.thinking,
    outputConfig: options.outputConfig,
    stopSequences: stops == null || stops.isEmpty ? null : stops,
    metadata: options.metadata,
    serviceTier: options.serviceTier,
    inferenceGeo: options.inferenceGeo,
    container: skills == null ? null : {'skills': skills.toSkillsList()},
    stream: stream,
  );
}

// The system messages' text joined as one block, or each its own block
// when several are cached as blocks; the breakpoint on the one block, or
// on the one before the last.
List<AnthropicContentBlock>? _system(
  List<Message> messages,
  AnthropicCacheOptions options,
  AnthropicCacheEligibilityResolver cache,
) {
  final texts = [
    for (final message in messages)
      if (message is SystemMessage && message.text.isNotEmpty) message.text,
  ];
  if (texts.isEmpty) {
    return null;
  }
  final joined = texts.join('\n\n');
  if (!cache.isCachingEnabled) {
    return [AnthropicContentBlock(type: 'text', text: joined)];
  }
  if (options.multiBlockSystemCaching && texts.length > 1) {
    return [
      for (final (i, text) in texts.indexed)
        AnthropicContentBlock(
          type: 'text',
          text: text,
          cacheControl: i == texts.length - 2
              ? _used(cache, cache.resolve(MessageType.system, joined))
              : null,
        ),
    ];
  }
  return [
    AnthropicContentBlock(
      type: 'text',
      text: joined,
      cacheControl: _used(cache, cache.resolve(MessageType.system, joined)),
    ),
  ];
}

// [control], counted as placed when there is one.
AnthropicCacheControl? _used(
  AnthropicCacheEligibilityResolver cache,
  AnthropicCacheControl? control,
) {
  if (control != null) {
    cache.useCacheBlock();
  }
  return control;
}

// The turns of the messages but the system ones, consecutive turns of one
// role joined as the API reads them: the citation documents before the
// first user message, the breakpoints on the last user message's last
// text and on the last tool result.
List<AnthropicTurn> _turns(
  List<Message> messages,
  AnthropicChatOptions options,
  AnthropicCacheEligibilityResolver cache,
) {
  final conversation = [
    for (final message in messages)
      if (message is! SystemMessage) message,
  ];
  final firstUser = conversation.indexWhere((m) => m is UserMessage);
  final lastUser = conversation.lastIndexWhere((m) => m is UserMessage);
  final lastTool = conversation.lastIndexWhere((m) => m is ToolResponseMessage);
  final documents = options.citationDocuments ?? const [];
  final turns = <AnthropicTurn>[];
  for (final (i, message) in conversation.indexed) {
    final (role, blocks) = switch (message) {
      SystemMessage() => (null, const <AnthropicContentBlock>[]),
      UserMessage() => (
        'user',
        _userBlocks(
          message,
          i == firstUser ? documents : const [],
          cache.isCachingEnabled && i == lastUser
              ? cache.resolve(MessageType.user, _textUpTo(conversation, i))
              : null,
          cache,
        ),
      ),
      // The thinking of a message whose history changed is left out: its
      // signature binds it to that history, and the API refuses it (400)
      // or reads it about content that is gone.
      AssistantMessage() => (
        'assistant',
        [
          for (final part in message.parts)
            if (!(message.historyChanged && part is ReasoningPart))
              ?_assistantBlock(part),
        ],
      ),
      ToolResponseMessage() => (
        'user',
        _toolResultBlocks(
          message,
          cache.isCachingEnabled &&
                  options.cacheOptions.cacheToolResults &&
                  i == lastTool
              ? cache.resolve(
                  MessageType.tool,
                  [for (final r in message.responses) r.result].join(),
                )
              : null,
          cache,
        ),
      ),
    };
    if (role == null || blocks.isEmpty) {
      continue;
    }
    if (turns.lastOrNull case final last? when last.role == role) {
      turns.last = AnthropicTurn(
        role: role,
        content: [...last.content, ...blocks],
      );
    } else {
      turns.add(AnthropicTurn(role: role, content: blocks));
    }
  }
  return turns;
}

// The text of the messages up to the one at [index], for the length the
// conversation's cache breakpoint needs.
String _textUpTo(List<Message> conversation, int index) => [
  for (final message in conversation.take(index + 1)) message.text,
].join();

List<AnthropicContentBlock> _userBlocks(
  UserMessage message,
  List<AnthropicCitationDocument> documents,
  AnthropicCacheControl? control,
  AnthropicCacheEligibilityResolver cache,
) {
  final blocks = <AnthropicContentBlock>[];
  if (documents.isNotEmpty) {
    final documentControl = cache.resolveCitationDocumentCacheControl();
    for (final (i, document) in documents.indexed) {
      final cached = documentControl != null && i == documents.length - 1;
      blocks.add(
        document.toContentBlock(cacheControl: cached ? documentControl : null),
      );
      if (cached) {
        cache.useCacheBlock();
      }
    }
  }
  final parts = message.parts;
  final lastText = parts.lastIndexWhere(
    (part) => part is TextPart && part.text.isNotEmpty,
  );
  for (final (i, part) in parts.indexed) {
    switch (part) {
      case TextPart(:final text) when text.isNotEmpty:
        final cached = control != null && i == lastText;
        blocks.add(
          AnthropicContentBlock(
            type: 'text',
            text: text,
            cacheControl: cached ? control : null,
          ),
        );
        if (cached) {
          cache.useCacheBlock();
        }
      case MediaPart(:final media):
        blocks.add(_mediaBlock(media));
      default:
        break;
    }
  }
  return blocks;
}

List<AnthropicContentBlock> _toolResultBlocks(
  ToolResponseMessage message,
  AnthropicCacheControl? control,
  AnthropicCacheEligibilityResolver cache,
) {
  final responses = message.responses;
  final blocks = [
    for (final (i, result) in responses.indexed)
      AnthropicContentBlock(
        type: 'tool_result',
        toolUseId: result.id,
        content: result.hasMedia ? _toolResultContent(result) : result.result,
        isError: result.isError ? true : null,
        cacheControl: i == responses.length - 1 ? control : null,
      ),
  ];
  if (control != null) {
    cache.useCacheBlock();
  }
  return blocks;
}

// A result with files as the tool_result's blocks, in order: its text,
// its images and documents.
List<AnthropicContentBlock> _toolResultContent(ToolResultPart result) => [
  for (final part in result.content)
    ?switch (part) {
      TextPart(:final text) when text.isNotEmpty => AnthropicContentBlock(
        type: 'text',
        text: text,
      ),
      MediaPart(:final media) => _mediaBlock(media),
      _ => null,
    },
];

AnthropicContentBlock _mediaBlock(Media media) {
  final type = switch (media.mimeType) {
    final mime when mime.startsWith('image/') => 'image',
    'application/pdf' => 'document',
    final mime when mime.startsWith('text/plain') => 'document',
    final mime => throw ArgumentError.value(
      media,
      'media',
      'Anthropic takes images, PDF and plain text, not $mime',
    ),
  };
  // Plain text goes as its text (a `text` source); the API takes a
  // base64 or URL document only for a PDF.
  final plainText = media.mimeType.startsWith('text/plain');
  final source = switch (media) {
    Media(:final bytes?) when plainText => AnthropicSource(
      type: 'text',
      mediaType: 'text/plain',
      data: utf8.decode(bytes),
    ),
    Media(:final bytes?) => AnthropicSource(
      type: 'base64',
      mediaType: media.mimeType,
      data: base64Encode(bytes),
    ),
    Media(uri: _?) when plainText => throw ArgumentError.value(
      media,
      'media',
      'Anthropic takes plain text as its text, not at an address',
    ),
    Media(:final uri?) => AnthropicSource(type: 'url', url: '$uri'),
    _ => throw ArgumentError.value(media, 'media', 'has neither bytes nor uri'),
  };
  return AnthropicContentBlock(type: type, source: source);
}

AnthropicContentBlock? _assistantBlock(MessagePart part) => switch (part) {
  TextPart(:final text) when text.isNotEmpty => AnthropicContentBlock(
    type: 'text',
    text: text,
  ),
  ReasoningPart(
    :final text,
    payload: OpaquePayload(
      provider: anthropicProvider,
      :final Map<String, Object?> value,
    ),
  ) =>
    switch (value['redacted']) {
      final String data => AnthropicContentBlock(
        type: 'redacted_thinking',
        data: data,
      ),
      _ => AnthropicContentBlock(
        type: 'thinking',
        thinking: text,
        signature: value['signature'] as String?,
      ),
    },
  ToolCallPart(partial: true) => null,
  ToolCallPart(:final id, :final name, :final arguments) =>
    AnthropicContentBlock(
      type: 'tool_use',
      id: id,
      name: name,
      input: toolCallArgumentsObject(arguments),
    ),
  UnknownPart(
    payload: OpaquePayload(
      provider: anthropicProvider,
      :final Map<String, Object?> value,
    ),
  ) =>
    _rawBlock(value),
  // Reasoning of another provider, files: not sent to Anthropic.
  _ => null,
};

AnthropicContentBlock _rawBlock(Map<String, Object?> value) =>
    AnthropicContentBlock(
      type: value['type']! as String,
      extra: {
        for (final MapEntry(:key, value: v) in value.entries)
          if (key != 'type') key: v,
      },
    );

/// The block as its JSON properties, for a block of a kind this version
/// does not know (a server tool's use and result, a container upload), so
/// that it goes back as it came.
Map<String, Object?> _rawOf(AnthropicContentBlock block) => {
  'type': block.type,
  'id': ?block.id,
  'name': ?block.name,
  'input': ?block.input,
  'text': ?block.text,
  'source': ?_rawSource(block.source),
  'title': ?block.title,
  'context': ?block.context,
  'citations': ?block.citations,
  'content': ?block.content,
  'tool_use_id': ?block.toolUseId,
  'is_error': ?block.isError,
  'thinking': ?block.thinking,
  'signature': ?block.signature,
  'data': ?block.data,
  ...block.extra,
};

Map<String, Object?>? _rawSource(AnthropicSource? source) => source == null
    ? null
    : {
        'type': source.type,
        'media_type': ?source.mediaType,
        'data': ?source.data,
        'url': ?source.url,
        if (source.content case final content?)
          'content': [for (final block in content) _rawOf(block)],
        ...source.extra,
      };

/// The part of an answer's [block].
MessagePart anthropicPart(AnthropicContentBlock block) => switch (block.type) {
  'text' => TextPart(block.text ?? ''),
  'thinking' => ReasoningPart(
    block.thinking ?? '',
    payload: OpaquePayload(anthropicProvider, {'signature': block.signature}),
  ),
  'redacted_thinking' => ReasoningPart(
    '',
    payload: OpaquePayload(anthropicProvider, {'redacted': block.data}),
  ),
  'tool_use' => ToolCallPart(
    id: block.id ?? '',
    name: block.name ?? '',
    arguments: jsonEncode(block.input ?? const {}),
  ),
  final type => UnknownPart(
    type,
    OpaquePayload(anthropicProvider, _rawOf(block)),
  ),
};

// The citations of a text [block] of an answer.
Iterable<AnthropicCitation> _citationsOf(AnthropicContentBlock block) sync* {
  if (block.type != 'text' || block.citations is! List) {
    return;
  }
  for (final citation in block.citations! as List) {
    if (citation is Map) {
      if (AnthropicCitation.fromJson(citation.cast()) case final found?) {
        yield found;
      }
    }
  }
}

// The pages of a web search's result [block] (none when it is an error).
Iterable<AnthropicWebSearchResult> _webSearchResultsOf(
  AnthropicContentBlock block,
) sync* {
  if (block.type != 'web_search_tool_result' || block.content is! List) {
    return;
  }
  for (final result in block.content! as List) {
    if (result is Map && result['type'] == 'web_search_result') {
      yield AnthropicWebSearchResult(
        title: result['title'] as String? ?? '',
        url: result['url'] as String? ?? '',
        pageAge: result['page_age'] as String?,
      );
    }
  }
}

// The response metadata of the citations and the web search results, by
// Spring AI's keys.
Map<String, Object?> _values(
  List<AnthropicCitation> citations,
  List<AnthropicWebSearchResult> webSearchResults,
) => {
  if (citations.isNotEmpty) ...{
    'citations': List<AnthropicCitation>.unmodifiable(citations),
    'citationCount': citations.length,
  },
  if (webSearchResults.isNotEmpty)
    'web-search-results': List<AnthropicWebSearchResult>.unmodifiable(
      webSearchResults,
    ),
};

/// The kind of end of [stopReason].
FinishReasonCategory anthropicCategory(String? stopReason) =>
    switch (stopReason) {
      'end_turn' || 'stop_sequence' => FinishReasonCategory.completed,
      'max_tokens' ||
      'model_context_window_exceeded' => FinishReasonCategory.truncated,
      'tool_use' => FinishReasonCategory.toolCall,
      'refusal' => FinishReasonCategory.filtered,
      null => FinishReasonCategory.unspecified,
      _ => FinishReasonCategory.other,
    };

/// [usage] as the starter counts it: the prompt tokens include the cached
/// ones (as Spring AI 2.0.3 counts them).
Usage anthropicUsage(AnthropicUsage? usage, {int? inputTokens}) {
  if (usage == null && inputTokens == null) {
    return Usage.empty;
  }
  final read = usage?.cacheReadInputTokens;
  final write = usage?.cacheCreationInputTokens;
  return Usage(
    promptTokens:
        (usage?.inputTokens ?? inputTokens ?? 0) + (read ?? 0) + (write ?? 0),
    completionTokens: usage?.outputTokens ?? 0,
    cacheReadInputTokens: read,
    cacheWriteInputTokens: write,
    nativeUsage: usage,
  );
}

/// [message] as a chat response: a part per block, and in the metadata
/// the [rateLimit] of its headers, the citations of its text
/// (`citations`, `citationCount`) and the pages of its web searches
/// (`web-search-results`).
///
/// Spring AI (Java): `AnthropicChatModel.buildGenerations` and `from`.
ChatResponse anthropicResponse(
  AnthropicMessage message, {
  AiRateLimit rateLimit = AiRateLimit.empty,
}) {
  final content = message.content ?? const <AnthropicContentBlock>[];
  final citations = [for (final block in content) ..._citationsOf(block)];
  final webSearchResults = [
    for (final block in content) ..._webSearchResultsOf(block),
  ];
  return ChatResponse(
    [
      Generation(
        AssistantMessage([for (final block in content) anthropicPart(block)]),
        metadata: ChatGenerationMetadata(
          finishReason: message.stopReason,
          category: anthropicCategory(message.stopReason),
        ),
      ),
    ],
    metadata: ChatResponseMetadata(
      id: message.id,
      model: message.model,
      usage: anthropicUsage(message.usage),
      rateLimit: rateLimit,
      values: _values(citations, webSearchResults),
    ),
  );
}

/// The events of a streamed answer as chat responses, each with what is
/// new: the text and thinking as they come, a tool call's arguments in
/// pieces and then whole, a block of another kind (a server tool's use,
/// with its input, and result) whole when it ends, and at the end the
/// reason, the usage, the citations and the web search results.
final class AnthropicStreamDecoder
    extends StreamTransformerBase<AnthropicStreamEvent, ChatResponse> {
  /// The decoder.
  const AnthropicStreamDecoder();

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<AnthropicStreamEvent> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<AnthropicStreamEvent> stream) async* {
    String? id;
    String? model;
    int? inputTokens;
    AnthropicUsage? inputUsage;
    final calls = <int, ({String id, String name, StringBuffer arguments})>{};
    final others = <int, ({Map<String, Object?> raw, StringBuffer input})>{};
    final citations = <AnthropicCitation>[];
    final webSearchResults = <AnthropicWebSearchResult>[];

    ChatResponse parts(List<MessagePart> parts) => ChatResponse(
      [Generation(AssistantMessage(parts))],
      metadata: ChatResponseMetadata(id: id, model: model),
    );

    await for (final event in stream) {
      switch (event.type) {
        case 'message_start':
          id = event.message?.id;
          model = event.message?.model;
          inputUsage = event.message?.usage;
          inputTokens = inputUsage?.inputTokens;
        case 'content_block_start':
          final block = event.contentBlock;
          final index = event.index ?? 0;
          switch (block?.type) {
            case 'tool_use':
              calls[index] = (
                id: block!.id ?? '',
                name: block.name ?? '',
                arguments: StringBuffer(),
              );
              yield parts([
                ToolCallPart(
                  id: block.id ?? '',
                  name: block.name ?? '',
                  arguments: '',
                  partial: true,
                  index: index,
                ),
              ]);
            case 'text' when (block!.text ?? '').isNotEmpty:
              citations.addAll(_citationsOf(block));
              yield parts([TextPart(block.text!)]);
            case 'text' || 'thinking' || null:
              break;
            case 'redacted_thinking':
              yield parts([anthropicPart(block!)]);
            default:
              webSearchResults.addAll(_webSearchResultsOf(block!));
              // Sent whole when it stops: a server tool's use still gets
              // its input as deltas.
              others[index] = (raw: _rawOf(block), input: StringBuffer());
          }
        case 'content_block_delta':
          final delta = event.delta;
          final index = event.index ?? 0;
          switch (delta?.type) {
            case 'text_delta':
              yield parts([TextPart(delta!.text ?? '')]);
            case 'thinking_delta':
              yield parts([ReasoningPart(delta!.thinking ?? '')]);
            case 'signature_delta':
              yield parts([
                ReasoningPart(
                  '',
                  payload: OpaquePayload(anthropicProvider, {
                    'signature': delta!.signature,
                  }),
                ),
              ]);
            case 'citations_delta':
              if (delta!.citation case final json?) {
                if (AnthropicCitation.fromJson(json) case final citation?) {
                  citations.add(citation);
                }
              }
            case 'input_json_delta':
              final piece = delta!.partialJson ?? '';
              if (others[index] case final other?) {
                other.input.write(piece);
              } else if (calls[index] case final call?) {
                call.arguments.write(piece);
                yield parts([
                  ToolCallPart(
                    id: call.id,
                    name: call.name,
                    arguments: piece,
                    partial: true,
                    index: index,
                  ),
                ]);
              }
          }
        case 'content_block_stop':
          final index = event.index ?? 0;
          if (calls.remove(index) case final call?) {
            yield parts([
              ToolCallPart(
                id: call.id,
                name: call.name,
                arguments: call.arguments.toString(),
                index: index,
              ),
            ]);
          } else if (others.remove(index) case final other?) {
            final raw = other.input.isEmpty
                ? other.raw
                : {...other.raw, 'input': _inputOf(other.input.toString())};
            yield parts([
              UnknownPart(
                raw['type']! as String,
                OpaquePayload(anthropicProvider, raw),
              ),
            ]);
          }
        case 'message_delta':
          final reason = event.delta?.stopReason;
          yield ChatResponse(
            [
              Generation(
                AssistantMessage(const []),
                metadata: ChatGenerationMetadata(
                  finishReason: reason,
                  category: anthropicCategory(reason),
                ),
              ),
            ],
            metadata: ChatResponseMetadata(
              id: id,
              model: model,
              usage: anthropicUsage(
                AnthropicUsage(
                  inputTokens: event.usage?.inputTokens ?? inputTokens,
                  outputTokens: event.usage?.outputTokens,
                  cacheCreationInputTokens:
                      event.usage?.cacheCreationInputTokens ??
                      inputUsage?.cacheCreationInputTokens,
                  cacheReadInputTokens:
                      event.usage?.cacheReadInputTokens ??
                      inputUsage?.cacheReadInputTokens,
                ),
              ),
              values: _values(citations, webSearchResults),
            ),
          );
        case 'error':
          throw anthropicException(event.error);
      }
    }
  }
}

// The input a server tool's use streamed, as JSON; the text itself when it
// is not JSON, so that nothing is lost.
Object? _inputOf(String json) {
  try {
    return jsonDecode(json);
  } on FormatException {
    return json;
  }
}

/// The message of [entity], a successful answer of the Messages API: an
/// error the answer carries fails the call as a stream's `error` event
/// does ([anthropicException]); an answer without `content` is a
/// [NonTransientAiException] that names the call, the status, the content
/// type and the size, never the body. Content that is there and empty is
/// the model's to read.
///
/// Spring AI (Java): `AnthropicChatModel.internalCall`, whose SDK refuses
/// an answer without `content`.
AnthropicMessage anthropicMessage(ResponseEntity<AnthropicMessage> entity) {
  final answer = SuccessfulAnswer('The Anthropic message', entity);
  final message = answer.body;
  if (message.error case final error?) {
    throw anthropicException(error);
  }
  if (message.content == null) {
    throw answer.lacking('content');
  }
  return message;
}

/// The failure an [error] of the API (an `error` event of a stream, or a
/// successful answer's) is: worth another try when Anthropic is
/// overloaded, limits the rate or fails itself.
Exception anthropicException(AnthropicError? error) {
  final type = error?.type;
  final text = '${type ?? 'error'}: ${error?.message ?? 'no message'}';
  return switch (type) {
    'overloaded_error' ||
    'rate_limit_error' ||
    'api_error' ||
    'timeout_error' => TransientAiException(text, cause: error),
    _ => NonTransientAiException(text, cause: error),
  };
}
