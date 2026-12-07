import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, ObservationRegistry;
import 'package:spring_boot_starter_ai/src/image/image_model.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_meter_registry.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// The context of an image model's observation: the prompt with the
/// model's default options under its own, the provider and the response.
///
/// Spring AI (Java): `ImageModelObservationContext`.
final class ImageModelObservationContext
    extends ModelObservationContext<ImagePrompt, ImageResponse> {
  /// The context of [prompt] to [provider] (an `AiProvider` value).
  ImageModelObservationContext(ImagePrompt prompt, {required String provider})
    : super(prompt, AiOperationMetadata(AiOperationType.image.value, provider));

  /// The image model context of the observation of [context]; `null` for
  /// another observation.
  static ImageModelObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final ImageModelObservationContext image => image,
        _ => null,
      };
}

/// What an image model's observation is called and tagged with.
///
/// Spring AI (Java): `ImageModelObservationConvention`.
abstract interface class ImageModelObservationConvention
    implements AiObservationConvention<ImageModelObservationContext> {}

/// Spring AI's names and tags of an image model's observation:
/// `gen_ai.client.operation`, contextual name `image <model>`.
///
/// - Low cardinality: `gen_ai.operation.name`, `gen_ai.system` and
///   `gen_ai.request.model` (`none` when unknown).
/// - High cardinality: the format, the size (width and height) and the
///   style asked for.
///
/// Spring AI (Java): `DefaultImageModelObservationConvention`.
class DefaultImageModelObservationConvention
    implements ImageModelObservationConvention {
  /// The convention.
  const DefaultImageModelObservationConvention();

  /// The observation's name.
  static const defaultName = 'gen_ai.client.operation';

  @override
  String get name => defaultName;

  @override
  String? contextualName(ImageModelObservationContext context) {
    final operation = context.operationMetadata.operationType;
    return switch (context.request.options?.model) {
      final model? when model.isNotEmpty => '$operation $model',
      _ => operation,
    };
  }

  @override
  Map<String, String> lowCardinalityKeyValues(
    ImageModelObservationContext context,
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
    ImageModelObservationContext context,
  ) {
    final options = context.request.options;
    return {
      if (options?.responseFormat case final format? when format.isNotEmpty)
        AiObservationAttributes.requestImageResponseFormat.value: format,
      if ((options?.width, options?.height) case (final w?, final h?))
        AiObservationAttributes.requestImageSize.value: '${w}x$h',
      if (options?.style case final style? when style.isNotEmpty)
        AiObservationAttributes.requestImageStyle.value: style,
    };
  }
}

/// The observations of an image model's calls: what every provider's
/// model runs its work in.
///
/// With `ObservationRegistry.noop`, or a registry without handlers, the
/// work runs as it is.
///
/// Spring AI (Java): what each model does with
/// `ImageModelObservationDocumentation.IMAGE_MODEL_OPERATION`.
final class ImageModelObservations {
  /// The observations of [provider]'s model (an `AiProvider` value) in
  /// [registry] (none by default), named by [convention].
  ImageModelObservations(
    this.provider, {
    ObservationRegistry? registry,
    ImageModelObservationConvention? convention,
  }) : registry = registry ?? ObservationRegistry.noop,
       convention =
           convention ?? const DefaultImageModelObservationConvention();

  /// The provider, such as `openai`.
  final String provider;

  /// Where the observations are made.
  final ObservationRegistry registry;

  /// What they are called and tagged with.
  final ImageModelObservationConvention convention;

  /// The response [work] gives to [prompt], in an observation; [options]
  /// are the options the call runs with, the defaults under the prompt's
  /// own.
  Future<ImageResponse> call(
    ImagePrompt prompt,
    ImageOptions options,
    Future<ImageResponse> Function() work,
  ) {
    final observation = registry.observation(convention.name);
    if (observation.isNoop) {
      return work();
    }
    final context = ImageModelObservationContext(
      ImagePrompt(prompt.messages, options: options),
      provider: provider,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await work();
      context.response = response;
      return response;
    });
  }
}

/// Counts the tokens of every image model call into an [AiMeterRegistry]
/// (`gen_ai.client.token.usage`).
///
/// Spring AI (Java): `ImageModelMeterObservationHandler`.
final class ImageModelMeterObservationHandler extends ObservationHandler {
  /// The handler counting into [meterRegistry].
  const ImageModelMeterObservationHandler(this.meterRegistry);

  /// Where the tokens are counted.
  final AiMeterRegistry meterRegistry;

  @override
  void onStop(ObservationContext context) {
    if (ImageModelObservationContext.of(context)?.response
        case final response?) {
      ModelUsageMetricsGenerator.generate(
        response.usage,
        context,
        meterRegistry,
      );
    }
  }
}
