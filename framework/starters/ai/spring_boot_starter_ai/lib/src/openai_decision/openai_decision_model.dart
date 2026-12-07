import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_api.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_mapper.dart';
import 'package:spring_boot_starter_ai/src/openai_decision/openai_decision_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The decision model on OpenAI's Decisions API (`POST /decisions`,
/// [OpenAiDecisionApi]): the questions of a prompt, by name, answered
/// with probabilities about its input (text, fields, a conversation,
/// images), as [OpenAiDecisionMapper] maps them. The response's id is the
/// request's `x-request-id`: the decision has none of its own.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`, operation `decision`) in the registry the
/// model is given.
///
/// Spring AI (Java): `OpenAiDecisionModel` (whose SDK client retries by
/// itself; here the starter's `retryTemplate`).
final class OpenAiDecisionModel extends DecisionModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  OpenAiDecisionModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    DecisionModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = DecisionModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OpenAiDecisionApi _api;

  /// The options a prompt's own options are merged over.
  final OpenAiDecisionOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final DecisionModelObservations _observations;

  @override
  Future<DecisionResponse> call(DecisionPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final body = request(prompt, options);
      final entity = await RetryUtils.execute(
        retryTemplate,
        () => _api.decisions(body),
      );
      final decision =
          entity.body ??
          (throw StateError('The decision response had no body'));
      return OpenAiDecisionMapper.response(
        prompt,
        decision,
        switch (entity.headers['x-request-id']?.trim()) {
          final id? when id.isNotEmpty => id,
          _ => null,
        },
      );
    });
  }

  /// The request of [prompt] with [options], the default options under
  /// the prompt's own.
  OpenAiDecisionRequest request(
    DecisionPrompt prompt,
    OpenAiDecisionOptions options,
  ) {
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI decision model: set spring.ai.openai.decision.model '
        "(such as gpt-6-luna) or the prompt's model option",
      );
    }
    return OpenAiDecisionRequest(
      model: model,
      input: OpenAiDecisionMapper.input(prompt.input),
      questions: [
        for (final MapEntry(key: name, value: question)
            in prompt.questions.entries)
          OpenAiDecisionMapper.question(name, question),
      ],
      safetyIdentifier: options.safetyIdentifier,
      promptCacheKey: options.promptCacheKey,
    );
  }
}

/// The options of OpenAI's decision model: the model, the end user's
/// safety identifier and the key of the prompt cache.
///
/// Spring AI (Java): `OpenAiDecisionOptions` (its connection settings
/// are `spring.ai.openai.decision.*` here, not options; with the
/// `prompt_cache_key` of OpenAI's API besides).
class OpenAiDecisionOptions extends DecisionOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OpenAiDecisionOptions({
    super.model,
    this.safetyIdentifier,
    this.promptCacheKey,
  });

  /// A stable, hashed id of the end user, for OpenAI's abuse checks,
  /// sent as `safety_identifier`.
  final String? safetyIdentifier;

  /// The key that groups requests of one prompt prefix for the cache,
  /// sent as `prompt_cache_key`.
  final String? promptCacheKey;

  @override
  OpenAiDecisionOptions mergedWith(DecisionOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OpenAiDecisionOptions ? over : null;
    return OpenAiDecisionOptions(
      model: over.model ?? model,
      safetyIdentifier: own?.safetyIdentifier ?? safetyIdentifier,
      promptCacheKey: own?.promptCacheKey ?? promptCacheKey,
    );
  }
}
