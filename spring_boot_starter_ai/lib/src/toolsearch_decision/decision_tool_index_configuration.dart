import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/decision_tool_index.dart';
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';
import 'package:spring_boot_starter_ai/src/toolsearch_autoconfigure/tool_search_properties.dart';

/// The `DecisionToolIndex` of tool search on the application's
/// `DecisionModel`, when
/// `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `decision`; an application's own `ToolIndex` replaces it.
///
/// Spring AI (Java): `ToolSearchAdvisorAutoConfiguration
/// .DecisionToolIndexConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.tool-search-advisor.tool-index-type',
  havingValue: 'decision',
)
class DecisionToolIndexConfiguration {
  /// The index the decision model picks from, with the thresholds of
  /// `decision.*`; without a `DecisionModel` bean, or with a threshold out
  /// of 0 to 1, the start fails saying so.
  @Bean()
  @ConditionalOnMissingBean(ToolIndex)
  ToolIndex decisionToolIndex(
    DecisionModel? decisionModel,
    ToolSearchProperties properties,
  ) {
    final model =
        decisionModel ??
        (throw StateError(
          "'spring.ai.chat.client.tool-search-advisor.tool-index-type="
          "decision' requires a DecisionModel bean in the application "
          'context, but none was found. Name a decision model in '
          'spring.ai.model.decision (openai, ollama, systemone) or declare '
          'one.',
        ));
    final decision = properties.decision;
    _checkUnit(
      'spring.ai.chat.client.tool-search-advisor.decision.'
      'applicability-threshold',
      decision.applicabilityThreshold,
    );
    _checkUnit(
      'spring.ai.chat.client.tool-search-advisor.decision.minimum-relevance',
      decision.minimumRelevance,
    );
    return DecisionToolIndex(
      model,
      applicabilityThreshold: decision.applicabilityThreshold,
      minimumRelevance: decision.minimumRelevance,
    );
  }

  static void _checkUnit(String key, double value) {
    if (!(value >= 0 && value <= 1)) {
      throw StateError("'$key' must be between 0 and 1");
    }
  }
}
