import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of a speech model's observation: the prompt with the
/// model's default options under its own, the provider, whether the audio
/// is streamed, and the response of a call.
///
/// Spring AI (Java): `TextToSpeechModelObservationContext`.
final class TextToSpeechModelObservationContext
    extends ModelObservationContext<TextToSpeechPrompt, TextToSpeechResponse> {
  /// The context of [prompt] to [provider] (an `AiProvider` value).
  TextToSpeechModelObservationContext(
    TextToSpeechPrompt prompt, {
    required String provider,
    this.streaming = false,
  }) : super(
         prompt,
         AiOperationMetadata(AiOperationType.textToSpeech.value, provider),
       );

  /// Whether the audio is streamed.
  final bool streaming;

  /// The speech context of the observation of [context]; `null` for
  /// another observation.
  static TextToSpeechModelObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final TextToSpeechModelObservationContext speech => speech,
        _ => null,
      };
}

/// What a speech model's observation is called and tagged with.
///
/// Spring AI (Java): `TextToSpeechModelObservationConvention`.
abstract interface class TextToSpeechModelObservationConvention
    implements AiObservationConvention<TextToSpeechModelObservationContext> {}

/// Spring AI's names and tags of a speech model's observation:
/// `gen_ai.client.operation`, contextual name `text_to_speech <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system` and
///   `gen_ai.request.model` (`none` when unknown).
/// - High cardinality: the voice, the format and the speed asked for, and
///   `gen_ai.request.stream` for a stream.
///
/// Spring AI (Java): `DefaultTextToSpeechModelObservationConvention`.
class DefaultTextToSpeechModelObservationConvention
    implements TextToSpeechModelObservationConvention {
  /// The convention.
  const DefaultTextToSpeechModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(TextToSpeechModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    TextToSpeechModelObservationContext context,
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
    TextToSpeechModelObservationContext context,
  ) {
    final options = context.request.options;
    return {
      if (options?.voice case final voice? when voice.isNotEmpty)
        AiObservationAttributes.requestAudioVoice.value: voice,
      if (options?.format case final format? when format.isNotEmpty)
        AiObservationAttributes.requestAudioResponseFormat.value: format,
      if (options?.speed case final speed?)
        AiObservationAttributes.requestAudioSpeed.value: '$speed',
      if (context.streaming)
        AiObservationAttributes.requestStream.value: 'true',
    };
  }
}

/// The observations of a speech model's calls and streams: what every
/// provider's model runs its work in.
///
/// With `ObservationRegistry.noop`, or a registry without handlers, the
/// work runs as it is.
///
/// Spring AI (Java): what each model does with
/// `TextToSpeechModelObservationDocumentation.TEXT_TO_SPEECH_MODEL_OPERATION`.
final class TextToSpeechModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  TextToSpeechModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    TextToSpeechModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention =
           convention ?? const DefaultTextToSpeechModelObservationConvention();

  /// The provider, such as `openai`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final TextToSpeechModelObservationConvention convention;

  /// The response [work] gives to [prompt], in an observation; [prompt] is
  /// what the model is asked, with the options the call runs with.
  Future<TextToSpeechResponse> call(
    TextToSpeechPrompt prompt,
    Future<TextToSpeechResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = TextToSpeechModelObservationContext(
      prompt,
      provider: provider,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }

  /// The chunks of audio [work] streams to [prompt], in an observation
  /// for each listen. The chunks are not kept: the observation has no
  /// response, as in Spring AI.
  Stream<TextToSpeechResponse> stream(
    TextToSpeechPrompt prompt,
    Stream<TextToSpeechResponse> Function() work,
  ) {
    if (registry.observation(convention.name).isNoop) {
      return work();
    }
    return AiObservations.stream(
      registry,
      convention,
      () => TextToSpeechModelObservationContext(
        prompt,
        provider: provider,
        streaming: true,
      ),
      (context) => work(),
    );
  }
}

/// Counts the tokens of every speech model call into an [AiMeterRegistry]
/// (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `TextToSpeechModelMeterObservationHandler`.
final class TextToSpeechModelMeterObservationHandler
    extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const TextToSpeechModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (TextToSpeechModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.usage,
        context,
        meterRegistry,
      );
    }
  }
}
