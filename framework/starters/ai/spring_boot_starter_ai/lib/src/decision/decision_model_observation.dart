import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of a decision model's observation: the prompt with the
/// model's default options under its own, the provider and the response.
///
/// Spring AI (Java): `DecisionModelObservationContext`.
final class DecisionModelObservationContext
    extends ModelObservationContext<DecisionPrompt, DecisionResponse> {
  /// The context of [prompt] to [provider] (an `AiProvider` value).
  DecisionModelObservationContext(
    DecisionPrompt prompt, {
    required String provider,
  }) : super(
         prompt,
         AiOperationMetadata(AiOperationType.decision.value, provider),
       );

  /// The decision context of the observation of [context]; `null` for
  /// another observation.
  static DecisionModelObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final DecisionModelObservationContext decision => decision,
        _ => null,
      };
}

/// What a decision model's observation is called and tagged with.
///
/// Spring AI (Java): `DecisionModelObservationConvention`.
abstract interface class DecisionModelObservationConvention
    implements AiObservationConvention<DecisionModelObservationContext> {}

/// Spring AI's names and tags of a decision model's observation:
/// `gen_ai.client.operation`, contextual name `decision <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system`,
///   `gen_ai.request.model` and `gen_ai.response.model` (`none` when
///   unknown).
/// - High cardinality: the response's id, the input, output and total
///   tokens.
///
/// Spring AI (Java): `DefaultDecisionModelObservationConvention`.
class DefaultDecisionModelObservationConvention
    implements DecisionModelObservationConvention {
  /// The convention.
  const DefaultDecisionModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(DecisionModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    DecisionModelObservationContext context,
  ) => {
    AiObservationAttributes.aiOperationType.value:
        context.operationMetadata.operationType,
    AiObservationAttributes.aiProvider.value:
        context.operationMetadata.provider,
    AiObservationAttributes.requestModel.value: _text(
      context.request.options?.model,
    ),
    AiObservationAttributes.responseModel.value: _text(
      context.response?.metadata.model,
    ),
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    DecisionModelObservationContext context,
  ) {
    final metadata = context.response?.metadata;
    return {
      if (metadata?.id case final id? when id.isNotEmpty)
        AiObservationAttributes.responseId.value: id,
      if (metadata?.usage case final usage?) ...{
        AiObservationAttributes.usageInputTokens.value: '${usage.promptTokens}',
        AiObservationAttributes.usageOutputTokens.value:
            '${usage.completionTokens}',
        AiObservationAttributes.usageTotalTokens.value: '${usage.totalTokens}',
      },
    };
  }

  static String _text(String? value) =>
      value == null || value.isEmpty ? 'none' : value;
}

/// The observations of a decision model's calls: what every provider's
/// model runs its work in.
///
/// With `ObservationRegistry.noop`, or a registry without handlers, the
/// work runs as it is.
///
/// Spring AI (Java): what each model does with
/// `DecisionModelObservationDocumentation.DECISION_MODEL_OPERATION`.
final class DecisionModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  DecisionModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    DecisionModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention =
           convention ?? const DefaultDecisionModelObservationConvention();

  /// The provider, such as `openai`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final DecisionModelObservationConvention convention;

  /// The response [work] gives to [prompt], in an observation; [options]
  /// are the options the call runs with, the defaults under the prompt's
  /// own, so the model's name is always a tag.
  Future<DecisionResponse> call(
    DecisionPrompt prompt,
    DecisionOptions options,
    Future<DecisionResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = DecisionModelObservationContext(
      DecisionPrompt(prompt.input, prompt.questions, options: options),
      provider: provider,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }
}

/// Counts the tokens of every decision model call into an
/// [AiMeterRegistry] (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `DecisionModelMeterObservationHandler`.
final class DecisionModelMeterObservationHandler extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const DecisionModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (DecisionModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.metadata.usage,
        context,
        meterRegistry,
      );
    }
  }
}
