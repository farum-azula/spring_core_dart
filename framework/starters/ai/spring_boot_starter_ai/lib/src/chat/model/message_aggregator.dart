import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';

/// Gathers the responses of a stream into one, as if the model had
/// answered whole.
///
/// - Text and reasoning deltas join the part before them when it is of
///   their kind, so the order of the answer's parts stays; a reasoning
///   part with a payload (a signature) closes its block.
/// - The pieces of a tool call (same `index`, else same `id`) join into
///   one call: a partial piece adds its arguments, a whole one replaces
///   them; at the end every call is whole.
/// - The last reason to end wins; the usage is the largest count seen
///   (providers send running totals); the id and model are the first,
///   the rate limits the last reported.
///
/// Spring AI (Java): `MessageAggregator`.
abstract final class MessageAggregator {
  /// The responses of [stream] as one.
  static Future<ChatResponse> aggregate(Stream<ChatResponse> stream) async {
    final aggregator = _Aggregator();
    await stream.forEach(aggregator.add);
    return aggregator.result();
  }

  /// [stream] as it comes, and [onComplete] called with the whole response
  /// once it ends: for an advisor or an observation that needs the whole
  /// answer without holding the stream back. A cancel reaches [stream] at
  /// once ([onComplete] is not called then).
  static Stream<ChatResponse> aggregating(
    Stream<ChatResponse> stream,
    void Function(ChatResponse whole) onComplete,
  ) => StreamLoop.run((loop) async {
    final aggregator = _Aggregator();
    await loop.forEach(stream, (response) {
      aggregator.add(response);
      loop.add(response);
    });
    if (!loop.cancelled) {
      onComplete(aggregator.result());
    }
  });
}

final class _Aggregator {
  final List<_GenerationParts> _generations = [];
  String? _id;
  String? _model;
  Usage _usage = Usage.empty;
  AiRateLimit _rateLimit = AiRateLimit.empty;
  final Map<String, Object?> _values = {};

  void add(ChatResponse response) {
    final metadata = response.metadata;
    _id ??= metadata.id;
    _model ??= metadata.model;
    if (!metadata.rateLimit.isEmpty) {
      _rateLimit = metadata.rateLimit;
    }
    _values.addAll(metadata.values);
    _usage = _largest(_usage, metadata.usage);
    for (var i = 0; i < response.results.length; i++) {
      while (_generations.length <= i) {
        _generations.add(_GenerationParts());
      }
      _generations[i].add(response.results[i]);
    }
  }

  ChatResponse result() => ChatResponse(
    [for (final generation in _generations) generation.result()],
    metadata: ChatResponseMetadata(
      id: _id,
      model: _model,
      usage: _usage,
      rateLimit: _rateLimit,
      values: Map.unmodifiable(_values),
    ),
  );

  static Usage _largest(Usage a, Usage b) {
    int? max(int? x, int? y) =>
        x == null ? y : (y == null ? x : (x > y ? x : y));
    return Usage(
      promptTokens: max(a.promptTokens, b.promptTokens)!,
      completionTokens: max(a.completionTokens, b.completionTokens)!,
      totalTokens: max(a.totalTokens, b.totalTokens),
      cacheReadInputTokens: max(a.cacheReadInputTokens, b.cacheReadInputTokens),
      cacheWriteInputTokens: max(
        a.cacheWriteInputTokens,
        b.cacheWriteInputTokens,
      ),
      nativeUsage: b.nativeUsage ?? a.nativeUsage,
    );
  }
}

final class _GenerationParts {
  final List<MessagePart> _parts = [];
  final Map<String, Object?> _messageMetadata = {};
  String? _finishReason;
  FinishReasonCategory _category = FinishReasonCategory.unspecified;
  final Map<String, Object?> _values = {};

  void add(Generation generation) {
    _messageMetadata.addAll(generation.output.metadata);
    final metadata = generation.metadata;
    if (metadata.finishReason case final reason?) {
      _finishReason = reason;
    }
    if (metadata.category != FinishReasonCategory.unspecified) {
      _category = metadata.category;
    }
    _values.addAll(metadata.values);
    generation.output.parts.forEach(_addPart);
  }

  void _addPart(MessagePart part) {
    final last = _parts.lastOrNull;
    switch (part) {
      case TextPart(:final text) when last is TextPart:
        _parts.last = TextPart(last.text + text);
      // A payload (a signature) closes a reasoning block: what follows it
      // is another block.
      case ReasoningPart(:final text, :final payload)
          when last is ReasoningPart && last.payload == null:
        _parts.last = ReasoningPart(
          last.text + text,
          payload: payload ?? last.payload,
        );
      case final ToolCallPart call:
        final at = _indexOfCall(call);
        if (at == null) {
          _parts.add(call);
        } else {
          final known = _parts[at] as ToolCallPart;
          _parts[at] = ToolCallPart(
            id: known.id.isNotEmpty ? known.id : call.id,
            name: known.name.isNotEmpty ? known.name : call.name,
            arguments: call.partial
                ? known.arguments + call.arguments
                : call.arguments,
            partial: call.partial,
            index: known.index ?? call.index,
            payload: call.payload ?? known.payload,
          );
        }
      default:
        _parts.add(part);
    }
  }

  int? _indexOfCall(ToolCallPart call) {
    for (var i = _parts.length - 1; i >= 0; i--) {
      final part = _parts[i];
      if (part is! ToolCallPart) {
        continue;
      }
      final sameIndex = call.index != null && part.index == call.index;
      final sameId = call.id.isNotEmpty && part.id == call.id;
      if (sameIndex || sameId) {
        return i;
      }
    }
    return null;
  }

  Generation result() => Generation(
    AssistantMessage([
      for (final part in _parts)
        if (part is ToolCallPart && part.partial)
          ToolCallPart(
            id: part.id,
            name: part.name,
            arguments: part.arguments,
            index: part.index,
            payload: part.payload,
          )
        else
          part,
    ], metadata: Map.unmodifiable(_messageMetadata)),
    metadata: ChatGenerationMetadata(
      finishReason: _finishReason,
      category: _category,
      values: Map.unmodifiable(_values),
    ),
  );
}
