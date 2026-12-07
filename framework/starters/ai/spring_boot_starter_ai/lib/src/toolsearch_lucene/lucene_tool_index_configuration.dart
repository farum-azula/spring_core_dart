import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/lucene_tool_index.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_autoconfigure/tool_search_properties.dart';

/// The `LuceneToolIndex` of tool search, when
/// `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `lucene`; an application's own `ToolIndex` replaces it.
///
/// Spring AI (Java): `ToolSearchAdvisorAutoConfiguration
/// .LuceneToolIndexConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.tool-search-advisor.tool-index-type',
  havingValue: 'lucene',
)
class LuceneToolIndexConfiguration {
  /// The index by words, keeping the hits of at least
  /// `lucene.min-score-threshold`.
  @Bean()
  @ConditionalOnMissingBean(ToolIndex)
  ToolIndex luceneToolIndex(ToolSearchProperties properties) =>
      LuceneToolIndex(minScoreThreshold: properties.lucene.minScoreThreshold);
}
