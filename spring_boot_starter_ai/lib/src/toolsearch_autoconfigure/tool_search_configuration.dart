import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index_eviction.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_search_tool_calling_advisor.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_autoconfigure/tool_search_properties.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// The clients' tool loop with tool search: the `ToolIndex` of
/// `tool-index-type` (an application's own replaces it) and the
/// `ToolSearchToolCallingAdvisor` every `ChatClientBuilder` takes.
///
/// Spring AI (Java): `ToolSearchAdvisorAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.tool-search-advisor.enabled',
  havingValue: 'true',
)
class ToolSearchConfiguration {
  /// The `tool-index-type` values of the built-in indexes.
  static const knownToolIndexTypes = {'regex', 'lucene', 'vector', 'decision'};

  static const _log = SpringLog('spring.ai.chat.client');

  /// The index by words.
  @Bean()
  @ConditionalOnMissingBean(ToolIndex)
  @ConditionalOnProperty(
    'spring.ai.chat.client.tool-search-advisor.tool-index-type',
    havingValue: 'regex',
    matchIfMissing: true,
  )
  ToolIndex regexToolIndex() => RegexToolIndex();

  /// The index by meaning, on the application's `VectorStore`.
  @Bean()
  @ConditionalOnMissingBean(ToolIndex)
  @ConditionalOnProperty(
    'spring.ai.chat.client.tool-search-advisor.tool-index-type',
    havingValue: 'vector',
  )
  ToolIndex vectorToolIndex(VectorStore? vectorStore) => VectorToolIndex(
    vectorStore ??
        (throw StateError(
          'spring.ai.chat.client.tool-search-advisor.tool-index-type: '
          'vector needs a VectorStore bean, and there is none',
        )),
  );

  /// The tool loop of every client, asking the application's
  /// `ToolExecutionEligibilityChecker` bean (if any) which answers it runs.
  @Bean()
  @Primary()
  ToolCallingAdvisor toolSearchToolCallingAdvisor(
    ToolCallingManager manager,
    ToolIndex? toolIndex,
    ToolSearchProperties properties,
    ToolExecutionEligibilityChecker? eligibilityChecker,
  ) {
    final type = properties.toolIndexType;
    if (!knownToolIndexTypes.contains(type.toLowerCase())) {
      _log.warning(
        "Unknown 'spring.ai.chat.client.tool-search-advisor.tool-index-type' "
        "value: '$type'. Known built-in values are: $knownToolIndexTypes. If "
        'this is intentional, ensure a matching ToolIndex bean is declared '
        'in the application context.',
      );
    }
    final eviction = properties.eviction;
    final lru = LruEvictionStrategy(eviction.lruMaxSessions);
    final suffix = properties.systemMessageSuffix;
    return ToolSearchToolCallingAdvisor(
      toolIndex:
          toolIndex ??
          (throw StateError(
            'No ToolIndex for the tool-index-type '
            '${properties.toolIndexType} of '
            'spring.ai.chat.client.tool-search-advisor (regex, lucene, '
            'vector and decision are built in; declare a ToolIndex bean for '
            'another)',
          )),
      manager: manager,
      order: properties.advisorOrder,
      referenceToolNameAccumulation: properties.referenceToolNameAccumulation,
      sessionIdKeyName: properties.sessionIdKeyName,
      maxResults: properties.maxResults,
      systemMessageSuffix: suffix == null || suffix.trim().isEmpty
          ? ToolSearchToolCallingAdvisor.defaultSystemMessageSuffix
          : suffix,
      evictionStrategy: switch (eviction.ttl) {
        null => lru,
        final ttl => CompositeEvictionStrategy([lru, TtlEvictionStrategy(ttl)]),
      },
      eligibilityChecker:
          eligibilityChecker ?? const DefaultToolExecutionEligibilityChecker(),
    );
  }
}
