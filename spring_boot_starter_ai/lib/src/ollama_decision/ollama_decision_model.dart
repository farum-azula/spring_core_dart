import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show InitializingBean, ObjectMapper, ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_model_manager.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision_api.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_decision_mapper.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_messages.dart';

/// The decision model on Ollama's `/v1/systemone` ([OllamaDecisionApi]),
/// the System One protocol: the questions of a prompt, by name, answered
/// with probabilities about its text, fields or conversation, as
/// [SystemOneDecisionMapper] maps them. Only models with the `decision`
/// capability answer (Ollama 0.35 or later). Ollama sends no request id,
/// so a response has none.
///
/// As a bean, the model pulls its model at startup as its
/// [ModelManagementOptions] say (by default it pulls nothing). A call is
/// tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`, operation `decision`) in the registry the
/// model is given.
///
/// Spring AI (Java): `OllamaDecisionModel` (on `SystemOneClient`, whose
/// own retries `spring.ai.systemone.retry.*` are not those of the other
/// models; here the starter's `retryTemplate`, as every other model).
final class OllamaDecisionModel extends DecisionModel
    implements InitializingBean {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the progress of a pull.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OllamaDecisionModel(
    this._api,
    this.defaultOptions,
    ObjectMapper mapper, {
    ModelManagementOptions modelManagementOptions =
        const ModelManagementOptions(),
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    DecisionModelObservationConvention? observationConvention,
  }) : modelManager = OllamaModelManager(_api, mapper, modelManagementOptions),
       retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = DecisionModelObservations(
         AiProvider.ollama.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OllamaDecisionApi _api;

  /// The options a prompt's own options are merged over.
  final OllamaDecisionOptions defaultOptions;

  /// What pulls the model.
  final OllamaModelManager modelManager;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final DecisionModelObservations _observations;

  /// Pulls the default model and the additional ones, as the
  /// [ModelManagementOptions] say; nothing to wait for when they pull
  /// nothing.
  @override
  FutureOr<void> afterPropertiesSet() =>
      modelManager.initialize(defaultOptions.model);

  @override
  Future<DecisionResponse> call(DecisionPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final body = request(prompt, options);
      final entity = await RetryUtils.execute(
        retryTemplate,
        () => _api.systemOne(body),
      );
      final response =
          entity.body ??
          (throw StateError('The decision response had no body'));
      return SystemOneDecisionMapper.response(prompt, response);
    });
  }

  /// The request of [prompt] with [options], the default options under
  /// the prompt's own.
  SystemOneRequest request(
    DecisionPrompt prompt,
    OllamaDecisionOptions options,
  ) {
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Ollama decision model: set spring.ai.ollama.decision.model '
        "(such as nimble) or the prompt's model option",
      );
    }
    return SystemOneRequest(
      model: model,
      state: SystemOneDecisionMapper.state(prompt.input),
      questions: SystemOneDecisionMapper.questions(prompt),
      keepAlive: options.keepAlive,
    );
  }
}

/// The options of Ollama's decision model: the model, and how long it
/// stays loaded.
///
/// Spring AI (Java): `OllamaDecisionOptions` (the model only; with the
/// `keep_alive` of Ollama's API besides).
class OllamaDecisionOptions extends DecisionOptions {
  /// Options with these values; `null` leaves a value to Ollama.
  const OllamaDecisionOptions({super.model, this.keepAlive});

  /// How long the model stays loaded after the request, such as `5m`.
  final String? keepAlive;

  @override
  OllamaDecisionOptions mergedWith(DecisionOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OllamaDecisionOptions ? over : null;
    return OllamaDecisionOptions(
      model: over.model ?? model,
      keepAlive: own?.keepAlive ?? keepAlive,
    );
  }
}
