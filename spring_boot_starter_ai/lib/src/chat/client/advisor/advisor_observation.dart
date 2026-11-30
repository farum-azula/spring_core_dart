import 'package:spring_boot_dart/spring_boot_dart.dart' show ObservationContext;
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of an advisor's observation: its name and order, the
/// request it got and the response it gave (a stream's last).
///
/// Spring AI (Java): `AdvisorObservationContext`.
final class AdvisorObservationContext extends AiObservationContext {
  /// The context of the advisor [advisorName] at [order] on
  /// [chatClientRequest].
  AdvisorObservationContext(
    this.advisorName,
    this.chatClientRequest, {
    this.order = 0,
  });

  /// The advisor's name.
  final String advisorName;

  /// The request the advisor got.
  final ChatClientRequest chatClientRequest;

  /// The advisor's order.
  final int order;

  /// The response it gave; `null` before, or when it failed.
  ChatClientResponse? chatClientResponse;

  /// The advisor context of the observation of [context]; `null` for
  /// another observation.
  static AdvisorObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final AdvisorObservationContext advisor => advisor,
        _ => null,
      };
}

/// The low-cardinality keys of an advisor's observation.
///
/// Spring AI (Java): `AdvisorObservationDocumentation.
/// LowCardinalityKeyNames`.
enum AdvisorLowCardinalityKeyNames {
  /// The operation, `framework`.
  aiOperationType('gen_ai.operation.name'),

  /// The provider, `spring_ai`.
  aiProvider('gen_ai.system'),

  /// The kind of Spring AI's work, `advisor`.
  springAiKind('spring.ai.kind'),

  /// The advisor's name.
  advisorName('spring.ai.advisor.name');

  AdvisorLowCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// The high-cardinality keys of an advisor's observation.
///
/// Spring AI (Java): `AdvisorObservationDocumentation.
/// HighCardinalityKeyNames`.
enum AdvisorHighCardinalityKeyNames {
  /// The advisor's order.
  advisorOrder('spring.ai.advisor.order');

  AdvisorHighCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// What an advisor's observation is called and tagged with.
///
/// Spring AI (Java): `AdvisorObservationConvention`.
abstract interface class AdvisorObservationConvention
    implements AiObservationConvention<AdvisorObservationContext> {}

/// Spring AI's names and tags of an advisor's observation:
/// `spring.ai.advisor`, contextual name the advisor's name in snake case
/// without `_advisor` (`SimpleLoggerAdvisor` is `simple_logger`).
///
/// - Low cardinality: `gen_ai.operation.name` (`framework`),
///   `gen_ai.system` (`spring_ai`), `spring.ai.kind` (`advisor`),
///   `spring.ai.advisor.name`.
/// - High cardinality: `spring.ai.advisor.order`.
///
/// Spring AI (Java): `DefaultAdvisorObservationConvention`.
class DefaultAdvisorObservationConvention
    implements AdvisorObservationConvention {
  /// The convention of observations named [name].
  const DefaultAdvisorObservationConvention({this.name = defaultName});

  /// The observation's name by default.
  static const defaultName = 'spring.ai.advisor';

  static final _words = RegExp(
    r'(?<!(^|[\p{Lu}_$]))(?=\p{Lu})|(?<!^)(?=\p{Lu}\p{Ll})',
    unicode: true,
  );

  @override
  final String name;

  @override
  String? contextualName(AdvisorObservationContext context) => context
      .advisorName
      .split(_words)
      .map((word) => word.toLowerCase())
      .join('_')
      .replaceAll('_around_advisor', '')
      .replaceAll('_advisor', '');

  @override
  Map<String, String> lowCardinalityKeyValues(
    AdvisorObservationContext context,
  ) => {
    AdvisorLowCardinalityKeyNames.aiOperationType.value:
        AiOperationType.framework.value,
    AdvisorLowCardinalityKeyNames.aiProvider.value: AiProvider.springAi.value,
    AdvisorLowCardinalityKeyNames.springAiKind.value:
        SpringAiKind.advisor.value,
    AdvisorLowCardinalityKeyNames.advisorName.value: context.advisorName,
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    AdvisorObservationContext context,
  ) => {AdvisorHighCardinalityKeyNames.advisorOrder.value: '${context.order}'};
}
