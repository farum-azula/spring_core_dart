import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// Where Anthropic's chat model places prompt cache breakpoints. Anthropic
/// takes 4 breakpoints in a request at most, and caches in the order of
/// the request: the tools, then the system prompt, then the messages.
///
/// Spring AI (Java): `AnthropicCacheStrategy`.
enum AnthropicCacheStrategy {
  /// No caching: every request is read anew. The default.
  none,

  /// The tool definitions only: a breakpoint on the last tool.
  toolsOnly,

  /// The system prompt only: a breakpoint on its block (the tools before
  /// it are cached with it).
  systemOnly,

  /// The system prompt and the tools: a breakpoint on the last tool and
  /// one on the system prompt.
  systemAndTools,

  /// The whole conversation up to the last user message: a breakpoint on
  /// its last text block (and on the system prompt and the tools), so the
  /// cache grows with the conversation.
  conversationHistory,
}

/// How long a cached prompt is kept.
///
/// Spring AI (Java): `AnthropicCacheTtl`.
enum AnthropicCacheTtl {
  /// Five minutes (`5m`), Anthropic's default.
  fiveMinutes('5m'),

  /// One hour (`1h`), written at a higher price.
  oneHour('1h');

  AnthropicCacheTtl(this.value);

  /// The `ttl` the API reads.
  final String value;
}

/// The prompt caching of Anthropic's chat model: the [strategy], how long
/// each kind of message is kept ([messageTypeTtl]), how long its content
/// must be to be cached ([messageTypeMinContentLengths], measured by
/// [contentLength]), whether several system messages are cached as blocks
/// of their own ([multiBlockSystemCaching]) and whether the last tool
/// results are cached ([cacheToolResults]). Off unless a strategy is set.
///
/// ```dart
/// const options = AnthropicChatOptions(
///   cacheOptions: AnthropicCacheOptions(
///     strategy: AnthropicCacheStrategy.systemAndTools,
///     messageTypeTtl: {MessageType.system: AnthropicCacheTtl.oneHour},
///   ),
/// );
/// ```
///
/// Spring AI (Java): `AnthropicCacheOptions`.
final class AnthropicCacheOptions {
  /// The caching of these settings.
  const AnthropicCacheOptions({
    this.strategy = AnthropicCacheStrategy.none,
    this.contentLength = characters,
    this.messageTypeTtl = const {},
    this.messageTypeMinContentLengths = const {},
    this.multiBlockSystemCaching = false,
    this.cacheToolResults = false,
  });

  /// No caching (strategy [AnthropicCacheStrategy.none]).
  ///
  /// Spring AI (Java): `AnthropicCacheOptions.disabled()`.
  static const disabled = AnthropicCacheOptions();

  /// The shortest content cached when no length is set for its kind.
  static const defaultMinContentLength = 1;

  /// Where the breakpoints go.
  final AnthropicCacheStrategy strategy;

  /// The length of a content, compared with the minimum length of its
  /// kind: [characters] unless set (a token count, for one).
  final int Function(String? content) contentLength;

  /// How long each kind of message is kept, [AnthropicCacheTtl.fiveMinutes]
  /// for a kind not set. The tool definitions and the citation documents
  /// are kept as long as the system messages.
  final Map<MessageType, AnthropicCacheTtl> messageTypeTtl;

  /// The shortest content of each kind of message that is cached,
  /// [defaultMinContentLength] for a kind not set.
  final Map<MessageType, int> messageTypeMinContentLengths;

  /// Whether several system messages are sent as blocks of their own, the
  /// breakpoint on the one before the last (so a last one that changes
  /// leaves the rest cached), instead of one block of them all.
  final bool multiBlockSystemCaching;

  /// Whether a breakpoint goes on the last tool result of the request, so
  /// tool outputs are cached from one round of tool calls to the next
  /// (with [AnthropicCacheStrategy.conversationHistory], the strategy
  /// that caches tool results).
  final bool cacheToolResults;

  /// How long messages of [type] are kept.
  AnthropicCacheTtl ttlOf(MessageType type) =>
      messageTypeTtl[type] ?? AnthropicCacheTtl.fiveMinutes;

  /// The shortest content of [type] that is cached.
  int minContentLengthOf(MessageType type) =>
      messageTypeMinContentLengths[type] ?? defaultMinContentLength;

  /// The length of [content] in characters, `0` for none: the default
  /// [contentLength].
  static int characters(String? content) => content?.length ?? 0;

  @override
  String toString() =>
      'AnthropicCacheOptions(strategy: ${strategy.name}'
      '${multiBlockSystemCaching ? ', multiBlockSystemCaching' : ''}'
      '${cacheToolResults ? ', cacheToolResults' : ''})';
}
