import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of a transcription model's observation: the prompt with
/// the model's default options under its own, the provider, whether the
/// text is streamed, and the response.
///
/// Spring AI (Java): `TranscriptionModelObservationContext`.
final class TranscriptionModelObservationContext
    extends
        ModelObservationContext<
          AudioTranscriptionPrompt,
          AudioTranscriptionResponse
        > {
  /// The context of [prompt] to [provider] (an `AiProvider` value).
  TranscriptionModelObservationContext(
    AudioTranscriptionPrompt prompt, {
    required String provider,
    this.streaming = false,
  }) : super(
         prompt,
         AiOperationMetadata(AiOperationType.transcription.value, provider),
       );

  /// Whether the text is streamed.
  final bool streaming;

  /// The transcription context of the observation of [context]; `null`
  /// for another observation.
  static TranscriptionModelObservationContext? of(
    ObservationContext context,
  ) => switch (AiObservationContext.of(context)) {
    final TranscriptionModelObservationContext transcription => transcription,
    _ => null,
  };
}

/// What a transcription model's observation is called and tagged with.
///
/// Spring AI (Java): `TranscriptionModelObservationConvention`.
abstract interface class TranscriptionModelObservationConvention
    implements AiObservationConvention<TranscriptionModelObservationContext> {}

/// Spring AI's names and tags of a transcription model's observation:
/// `gen_ai.client.operation`, contextual name `transcription <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system` and
///   `gen_ai.request.model` (`none` when unknown).
/// - High cardinality: `gen_ai.request.stream` for a stream. The audio's
///   name is never a tag: it may be a path on the caller's machine.
///
/// Spring AI (Java): `DefaultTranscriptionModelObservationConvention`.
class DefaultTranscriptionModelObservationConvention
    implements TranscriptionModelObservationConvention {
  /// The convention.
  const DefaultTranscriptionModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(TranscriptionModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    TranscriptionModelObservationContext context,
  ) => {
    AiObservationAttributes.aiOperationType.value:
        context.operationMetadata.operationType,
    AiObservationAttributes.aiProvider.value:
        context.operationMetadata.provider,
    AiObservationAttributes.requestModel.value:
        switch (context.request.options?.model) {
          final model? when model.isNotEmpty => model,
          _ => 'none',
        },
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    TranscriptionModelObservationContext context,
  ) => {
    if (context.streaming) AiObservationAttributes.requestStream.value: 'true',
  };
}

/// The observations of a transcription model's calls and streams: what
/// every provider's model runs its work in.
///
/// With `ObservationRegistry.noop`, or a registry without handlers, the
/// work runs as it is.
///
/// Spring AI (Java): what each model does with
/// `TranscriptionModelObservationDocumentation.TRANSCRIPTION_MODEL_OPERATION`.
final class TranscriptionModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  TranscriptionModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    TranscriptionModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention =
           convention ?? const DefaultTranscriptionModelObservationConvention();

  /// The provider, such as `openai`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final TranscriptionModelObservationConvention convention;

  /// The response [work] gives to [prompt], in an observation; [options]
  /// are the options the call runs with, the defaults under the prompt's
  /// own.
  Future<AudioTranscriptionResponse> call(
    AudioTranscriptionPrompt prompt,
    AudioTranscriptionOptions options,
    Future<AudioTranscriptionResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = TranscriptionModelObservationContext(
      AudioTranscriptionPrompt(prompt.audio, options: options),
      provider: provider,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }

  /// The responses [work] streams to [prompt], in an observation for each
  /// listen; its response is what [whole] makes of the responses so far
  /// (by default their texts joined, with the last usage given).
  Stream<AudioTranscriptionResponse> stream(
    AudioTranscriptionPrompt prompt,
    AudioTranscriptionOptions options,
    Stream<AudioTranscriptionResponse> Function() work, {
    AudioTranscriptionResponse Function(
          List<AudioTranscriptionResponse> responses,
        )
        whole =
        joined,
  }) {
    if (registry.observation(convention.name).isNoop) {
      return work();
    }
    return AiObservations.stream(
      registry,
      convention,
      () => TranscriptionModelObservationContext(
        AudioTranscriptionPrompt(prompt.audio, options: options),
        provider: provider,
        streaming: true,
      ),
      (context) {
        final responses = <AudioTranscriptionResponse>[];
        return work().map((response) {
          responses.add(response);
          context.response = whole(responses);
          return response;
        });
      },
    );
  }

  /// The texts of [responses] joined, with the last usage one of them
  /// gives.
  static AudioTranscriptionResponse joined(
    List<AudioTranscriptionResponse> responses,
  ) => AudioTranscriptionResponse(
    responses.map((response) => response.text).join(),
    usage: lastUsage(responses),
  );

  /// The last usage one of [responses] gives, else none.
  static Usage lastUsage(List<AudioTranscriptionResponse> responses) =>
      responses.reversed
          .map((response) => response.usage)
          .firstWhere(
            (usage) => !identical(usage, Usage.empty),
            orElse: () => Usage.empty,
          );
}

/// Counts the tokens of every transcription model call into an
/// [AiMeterRegistry] (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `TranscriptionModelMeterObservationHandler`.
final class TranscriptionModelMeterObservationHandler
    extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const TranscriptionModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (TranscriptionModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.usage,
        context,
        meterRegistry,
      );
    }
  }
}
