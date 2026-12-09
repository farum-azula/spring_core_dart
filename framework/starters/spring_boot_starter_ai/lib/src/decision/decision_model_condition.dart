import 'package:spring_boot_dart/spring_boot_dart.dart';

/// Registers a decision module's beans only when `spring.ai.model.decision`
/// names [model] or holds `*`: the module's build switch, read again at run
/// time, so a build with every module (a test's) gets the model only when
/// the application names it.
///
/// The property is one value or a list (`systemone`, `systemone,openai`,
/// `[systemone, openai]`), as `spring.ai.model.chat` is.
///
/// ```dart
/// @Configuration()
/// @ConditionalOnDecisionModel('systemone')
/// class SystemOneConfiguration {}
/// ```
///
/// Spring AI (Java): `@ConditionalOnProperty(name =
/// SpringAIModelProperties.DECISION_MODEL, havingValue = "systemone")`,
/// which takes a single value.
final class ConditionalOnDecisionModel implements Condition {
  /// Requires [model] in `spring.ai.model.decision`.
  const ConditionalOnDecisionModel(this.model);

  /// The provider's name in the list (`systemone`).
  final String model;

  /// The property that lists the decision models.
  static const property = 'spring.ai.model.decision';

  @override
  bool matches(ConditionContext context) =>
      Binder.get(context.environment as ConfigurableEnvironment)
          .bind(property, const ListType<String>(ClassType<String>()))
          .orElse(const [])
          .map((name) => name.trim().toLowerCase())
          .any((name) => name == model || name == '*');

  @override
  String toString() => '@ConditionalOnDecisionModel ($property names $model)';
}
