import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/filter.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// Which sessions' tool indexes are dropped, so an index does not grow
/// with every session forever.
///
/// Spring AI (Java): `ToolIndexEvictionStrategy` (`onAccess`,
/// `onRemoved`).
abstract interface class ToolIndexEvictionStrategy {
  /// The sessions to drop now that [sessionId] is used.
  Set<String> onAccess(String sessionId);

  /// [sessionId]'s index was dropped.
  void onRemoved(String sessionId);
}

/// The least recently used sessions past [maxSessions].
///
/// Spring AI (Java): `LruEvictionStrategy` (1000 sessions by default).
final class LruEvictionStrategy implements ToolIndexEvictionStrategy {
  /// The strategy of [maxSessions].
  LruEvictionStrategy(this.maxSessions);

  /// The most sessions kept.
  final int maxSessions;

  final _order = <String>{};

  @override
  Set<String> onAccess(String sessionId) {
    _order
      ..remove(sessionId)
      ..add(sessionId);
    if (_order.length <= maxSessions) {
      return const {};
    }
    final oldest = _order.first;
    _order.remove(oldest);
    return {oldest};
  }

  @override
  void onRemoved(String sessionId) => _order.remove(sessionId);
}

/// The sessions not used for [ttl].
///
/// Spring AI (Java): `TtlEvictionStrategy`.
final class TtlEvictionStrategy implements ToolIndexEvictionStrategy {
  /// The strategy of [ttl].
  TtlEvictionStrategy(this.ttl);

  /// How long an unused session is kept.
  final Duration ttl;

  final _lastAccess = <String, DateTime>{};

  @override
  Set<String> onAccess(String sessionId) {
    final now = DateTime.now();
    _lastAccess[sessionId] = now;
    final expired = {
      for (final MapEntry(:key, :value) in _lastAccess.entries)
        if (key != sessionId && now.difference(value) >= ttl) key,
    };
    _lastAccess.removeWhere((key, _) => expired.contains(key));
    return expired;
  }

  @override
  void onRemoved(String sessionId) => _lastAccess.remove(sessionId);
}

/// The sessions any of [strategies] drops.
///
/// Spring AI (Java): `CompositeEvictionStrategy`.
final class CompositeEvictionStrategy implements ToolIndexEvictionStrategy {
  /// The strategy of [strategies].
  const CompositeEvictionStrategy(this.strategies);

  /// The strategies.
  final List<ToolIndexEvictionStrategy> strategies;

  @override
  Set<String> onAccess(String sessionId) => {
    for (final strategy in strategies) ...strategy.onAccess(sessionId),
  };

  @override
  void onRemoved(String sessionId) {
    for (final strategy in strategies) {
      strategy.onRemoved(sessionId);
    }
  }
}

/// Every session's index dropped at once (one index a request).
///
/// Spring AI (Java): `AlwaysEvictStrategy`.
final class AlwaysEvictStrategy implements ToolIndexEvictionStrategy {
  /// The strategy.
  const AlwaysEvictStrategy();

  @override
  Set<String> onAccess(String sessionId) => {sessionId};

  @override
  void onRemoved(String sessionId) {}
}

/// No session dropped.
///
/// Spring AI (Java): `NeverEvictStrategy`.
final class NeverEvictStrategy implements ToolIndexEvictionStrategy {
  /// The strategy.
  const NeverEvictStrategy();

  @override
  Set<String> onAccess(String sessionId) => const {};

  @override
  void onRemoved(String sessionId) {}
}

/// Tools found by meaning: each tool's description a document of
/// [vectorStore] (with the session in its metadata), a search by the
/// query's vector at a similarity of at least 0.2.
///
/// Spring AI (Java): `VectorToolIndex` (`METADATA_TOOL_NAME`,
/// `METADATA_TOOL_DESCRIPTION`, 10 results, a 0.2 threshold).
final class VectorToolIndex implements ToolIndex {
  /// The index on [vectorStore].
  VectorToolIndex(this.vectorStore);

  /// The metadata key of a tool's name.
  static const metadataToolName = 'toolName';

  /// The metadata key of a tool's description.
  static const metadataToolDescription = 'toolDescription';

  static const _metadataId = 'id';
  static const _metadataSessionId = 'sessionId';
  static const _defaultMaxResults = 10;
  static const _defaultSimilarityThreshold = 0.2;

  /// The store of the tools.
  final VectorStore vectorStore;

  final _sessionToolIds = <String, List<String>>{};

  @override
  Future<void> indexTools(String sessionId, List<ToolReference> tools) async {
    if (tools.isEmpty) {
      return;
    }
    final ids = [for (final _ in tools) randomUuid()];
    await vectorStore.add([
      for (final (i, tool) in tools.indexed)
        Document(
          tool.summary,
          id: ids[i],
          metadata: {
            _metadataSessionId: sessionId,
            _metadataId: ids[i],
            metadataToolName: tool.toolName,
            metadataToolDescription: tool.summary,
          },
        ),
    ]);
    (_sessionToolIds[sessionId] ??= []).addAll(ids);
  }

  @override
  Future<void> clearIndex(String sessionId) async {
    if (_sessionToolIds.remove(sessionId) case final ids?) {
      await vectorStore.delete(ids);
    }
  }

  @override
  Future<ToolSearchResponse> search(ToolSearchRequest request) async {
    const b = FilterExpressionBuilder();
    final documents = await vectorStore.similaritySearch(
      SearchRequest(
        query: request.query,
        topK: request.maxResults ?? _defaultMaxResults,
        similarityThreshold: _defaultSimilarityThreshold,
        filterExpression: b.eq(_metadataSessionId, request.sessionId),
      ),
    );
    final found = [
      for (final document in documents)
        ToolReference(
          toolName: '${document.metadata[metadataToolName]}',
          summary: '${document.metadata[metadataToolDescription]}',
          relevanceScore: document.score ?? 0,
        ),
    ];
    return ToolSearchResponse(
      toolReferences: found,
      totalMatches: found.length,
      searchMetadata: SearchMetadata(
        searchType: 'VectorToolIndex',
        query: request.query,
      ),
    );
  }
}
