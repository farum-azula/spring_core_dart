import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of an embedding model's observation: the request with the
/// model's default options under its own, the provider and the response.
///
/// Spring AI (Java): `EmbeddingModelObservationContext`.
final class EmbeddingModelObservationContext
    extends ModelObservationContext<EmbeddingRequest, EmbeddingResponse> {
  /// The context of [request] to [provider] (an `AiProvider` value).
  EmbeddingModelObservationContext(
    EmbeddingRequest request, {
    required String provider,
  }) : super(
         request,
         AiOperationMetadata(AiOperationType.embedding.value, provider),
       );

  /// The embedding model context of the observation of [context]; `null`
  /// for another observation.
  static EmbeddingModelObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final EmbeddingModelObservationContext embedding => embedding,
        _ => null,
      };
}

/// What an embedding model's observation is called and tagged with.
///
/// Spring AI (Java): `EmbeddingModelObservationConvention`.
abstract interface class EmbeddingModelObservationConvention
    implements AiObservationConvention<EmbeddingModelObservationContext> {}

/// Spring AI's names and tags of an embedding model's observation:
/// `gen_ai.client.operation`, contextual name `embedding <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system`,
///   `gen_ai.request.model` and `gen_ai.response.model` (`none` when
///   unknown).
/// - High cardinality: the dimensions asked for, the input and total
///   tokens.
///
/// Spring AI (Java): `DefaultEmbeddingModelObservationConvention`.
class DefaultEmbeddingModelObservationConvention
    implements EmbeddingModelObservationConvention {
  /// The convention.
  const DefaultEmbeddingModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(EmbeddingModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    EmbeddingModelObservationContext context,
  ) => {
    AiObservationAttributes.aiOperationType.value:
        context.operationMetadata.operationType,
    AiObservationAttributes.aiProvider.value:
        context.operationMetadata.provider,
    AiObservationAttributes.requestModel.value: _text(
      context.request.options?.model,
    ),
    AiObservationAttributes.responseModel.value: _text(context.response?.model),
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    EmbeddingModelObservationContext context,
  ) {
    final usage = context.response?.usage;
    return {
      AiObservationAttributes.requestEmbeddingDimensions.value: ?context
          .request
          .options
          ?.dimensions
          ?.toString(),
      if (usage != null) ...{
        AiObservationAttributes.usageInputTokens.value: '${usage.promptTokens}',
        AiObservationAttributes.usageTotalTokens.value: '${usage.totalTokens}',
      },
    };
  }

  static String _text(String? value) =>
      value == null || value.isEmpty ? 'none' : value;
}

/// The observations of an embedding model's calls: what every provider's
/// model runs its work in.
///
/// With `ObservationRegistry.noop`, or a registry without handlers, the
/// work runs as it is.
///
/// Spring AI (Java): what each model does with
/// `EmbeddingModelObservationDocumentation.EMBEDDING_MODEL_OPERATION`.
final class EmbeddingModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  EmbeddingModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    EmbeddingModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention =
           convention ?? const DefaultEmbeddingModelObservationConvention();

  /// The provider, such as `mistral_ai`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final EmbeddingModelObservationConvention convention;

  /// The response [work] gives to [request], in an observation; the
  /// request's options are merged over [defaultOptions] for its tags.
  Future<EmbeddingResponse> call(
    EmbeddingRequest request,
    EmbeddingOptions defaultOptions,
    Future<EmbeddingResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = EmbeddingModelObservationContext(
      EmbeddingRequest(
        request.inputs,
        options: defaultOptions.mergedWith(request.options),
      ),
      provider: provider,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }
}

/// Counts the tokens of every embedding model call into an
/// [AiMeterRegistry] (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `EmbeddingModelMeterObservationHandler`.
final class EmbeddingModelMeterObservationHandler extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const EmbeddingModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (EmbeddingModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.usage,
        context,
        meterRegistry,
      );
    }
  }
}
