import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/session/session_advisors.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';

/// The `spring.ai.chat.client.tool-search-advisor.*` properties.
///
/// ```yaml
/// spring:
///   ai:
///     chat:
///       client:
///         tool-search-advisor:
///           enabled: true
///           tool-index-type: vector
///           max-results: 5
/// ```
///
/// Spring AI (Java): `ToolSearchAdvisorProperties`.
@ConfigurationProperties('spring.ai.chat.client.tool-search-advisor')
class ToolSearchProperties {
  /// Whether the clients' tool loop searches tools (and the module is in
  /// the build). Default: `false`.
  bool enabled = false;

  /// The index: `regex` (by words), `lucene` (by words, scored as
  /// Lucene scores them), `vector` (by meaning, on the `VectorStore`
  /// bean) or `decision` (picked by the `DecisionModel` bean, which can
  /// find none); an application's own `ToolIndex` bean replaces it.
  /// `lucene` and `decision` are in the build only when named here.
  /// Default: `regex`.
  String toolIndexType = 'regex';

  /// The most tools a search finds, unless the model asks. Default: the
  /// index's (10).
  int? maxResults;

  /// The advisor param of the session. Default:
  /// `chat_memory_conversation_id`.
  String sessionIdKeyName = SessionMemoryAdvisor.sessionIdContextKey;

  /// Whether every search of the turn adds its tools (or only the last).
  /// Default: `true`.
  bool referenceToolNameAccumulation = true;

  /// What is added to the system message. Default: Spring AI's text.
  String? systemMessageSuffix;

  /// The loop's place among the advisors. Default:
  /// `Ordered.highestPrecedence + 300`.
  int advisorOrder = ToolCallingAdvisor.defaultOrder;

  /// Which sessions' indexes are dropped.
  ToolSearchEvictionProperties eviction = ToolSearchEvictionProperties();

  /// The `lucene` index.
  ToolSearchLuceneProperties lucene = ToolSearchLuceneProperties();

  /// The `decision` index.
  ToolSearchDecisionProperties decision = ToolSearchDecisionProperties();
}

/// The `spring.ai.chat.client.tool-search-advisor.lucene.*` properties.
///
/// Spring AI (Java): `ToolSearchAdvisorProperties.Lucene`.
class ToolSearchLuceneProperties {
  /// The lowest score of a hit kept; the others are dropped. Default:
  /// 0.25.
  double minScoreThreshold = 0.25;
}

/// The `spring.ai.chat.client.tool-search-advisor.decision.*` properties.
///
/// Spring AI (Java): `ToolSearchAdvisorProperties.Decision` (2.1).
class ToolSearchDecisionProperties {
  /// How sure the decision model must be that some tool fits the request,
  /// from 0 to 1; below it no tool is returned. Default: 0.5.
  double applicabilityThreshold = 0.5;

  /// The lowest probability a tool needs to be returned, from 0 to 1; at
  /// 0 every tool the model gave a probability above zero. Default: 0.
  double minimumRelevance = 0;
}

/// The `spring.ai.chat.client.tool-search-advisor.eviction.*` properties.
class ToolSearchEvictionProperties {
  /// The most sessions indexed; the least recently used go first.
  /// Default: 1000.
  int lruMaxSessions = 1000;

  /// How long an unused session's index is kept too. Default: none.
  Duration? ttl;
}
