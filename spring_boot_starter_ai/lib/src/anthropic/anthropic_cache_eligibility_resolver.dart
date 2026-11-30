import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_cache_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// Whether a content of a request gets a prompt cache breakpoint, and of
/// which time to live: by the strategy of the [AnthropicCacheOptions], the
/// content's length, and the 4 breakpoints a request takes at most. One
/// resolver serves one request: it counts the breakpoints placed
/// ([useCacheBlock]).
///
/// Spring AI (Java): `CacheEligibilityResolver` (and the package's
/// `CacheBreakpointTracker`).
final class AnthropicCacheEligibilityResolver {
  /// The resolver of one request cached as [options] say.
  AnthropicCacheEligibilityResolver(this.options)
    : _eligible = switch (options.strategy) {
        AnthropicCacheStrategy.none ||
        AnthropicCacheStrategy.toolsOnly => const {},
        AnthropicCacheStrategy.systemOnly ||
        AnthropicCacheStrategy.systemAndTools => const {MessageType.system},
        AnthropicCacheStrategy.conversationHistory =>
          MessageType.values.toSet(),
      };

  static const _log = SpringLog('spring.ai.anthropic');

  /// The caching of the request.
  final AnthropicCacheOptions options;

  final Set<MessageType> _eligible;

  final _tracker = _CacheBreakpointTracker();

  /// Whether the request is cached at all (a strategy other than
  /// [AnthropicCacheStrategy.none]).
  ///
  /// Spring AI (Java): `CacheEligibilityResolver.isCachingEnabled`.
  bool get isCachingEnabled => options.strategy != AnthropicCacheStrategy.none;

  /// The breakpoint of a message of [type] whose eligible content is
  /// [content], or `null` when the strategy does not cache that kind, the
  /// content is shorter than the kind's minimum, or the 4 breakpoints are
  /// used.
  ///
  /// Spring AI (Java): `CacheEligibilityResolver.resolve`.
  AnthropicCacheControl? resolve(MessageType type, String? content) {
    final length = options.contentLength(content);
    final minLength = options.minContentLengthOf(type);
    if (!isCachingEnabled ||
        !_eligible.contains(type) ||
        length < minLength ||
        _tracker.allBreakpointsAreUsed) {
      _log.debug(
        () =>
            'Caching not enabled for messageType=${type.name}, '
            'contentLength=$length, minContentLength=$minLength, '
            'cacheStrategy=${options.strategy.name}, '
            'usedBreakpoints=${_tracker.count}',
      );
      return null;
    }
    return _control(options.ttlOf(type));
  }

  /// The breakpoint of the last tool definition, of the system messages'
  /// time to live, or `null` when the strategy does not cache the tools
  /// or the 4 breakpoints are used.
  ///
  /// Spring AI (Java): `CacheEligibilityResolver.resolveToolCacheControl`.
  AnthropicCacheControl? resolveToolCacheControl() {
    if (options.strategy
        case AnthropicCacheStrategy.none || AnthropicCacheStrategy.systemOnly) {
      _log.debug(
        () =>
            'Caching not enabled for tool definition, '
            'cacheStrategy=${options.strategy.name}',
      );
      return null;
    }
    return _ifFree('tool definition');
  }

  /// The breakpoint of the last citation document, of the system messages'
  /// time to live: documents are stable reference material, cached under
  /// every strategy that caches the system prompt; not under
  /// [AnthropicCacheStrategy.toolsOnly], where a breakpoint on a document
  /// would cache the system prompt before it too. `null` when not cached
  /// or the 4 breakpoints are used.
  ///
  /// Spring AI (Java):
  /// `CacheEligibilityResolver.resolveCitationDocumentCacheControl`.
  AnthropicCacheControl? resolveCitationDocumentCacheControl() {
    if (options.strategy
        case AnthropicCacheStrategy.none || AnthropicCacheStrategy.toolsOnly) {
      _log.debug(
        () =>
            'Caching not enabled for citation documents, '
            'cacheStrategy=${options.strategy.name}',
      );
      return null;
    }
    return _ifFree('citation documents');
  }

  /// Counts a breakpoint placed; past the 4th, warns once.
  ///
  /// Spring AI (Java): `CacheEligibilityResolver.useCacheBlock`.
  void useCacheBlock() => _tracker.use();

  AnthropicCacheControl? _ifFree(String what) {
    if (_tracker.allBreakpointsAreUsed) {
      _log.debug(
        () =>
            'Caching not enabled for $what, '
            'usedBreakpoints=${_tracker.count}',
      );
      return null;
    }
    return _control(options.ttlOf(MessageType.system));
  }

  static AnthropicCacheControl _control(AnthropicCacheTtl ttl) =>
      AnthropicCacheControl(ttl: ttl.value);
}

// The breakpoints of one request: Anthropic takes 4 at most.
final class _CacheBreakpointTracker {
  static const _log = SpringLog('spring.ai.anthropic');

  static const _limit = 4;

  int count = 0;

  bool _warned = false;

  bool get allBreakpointsAreUsed => count >= _limit;

  void use() {
    if (count < _limit) {
      count++;
    } else if (!_warned) {
      _log.warning(
        'Anthropic cache breakpoint limit (4) reached. Additional '
        'cache_control directives will be ignored. Consider using fewer '
        'cache strategies or simpler content structure.',
      );
      _warned = true;
    }
  }
}
