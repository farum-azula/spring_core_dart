import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/decision/decision.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_decision_mapper.dart';
import 'package:spring_boot_starter_ai/src/systemone/system_one_messages.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/system_one_api.dart';

/// The decision model on a server of the System One protocol
/// (`POST /v1/systemone`, [SystemOneApi]): TypeSafe's Jev models by
/// default, or Laya, llmman or another server of the protocol at its
/// base URL. The questions of a prompt, by name, are answered with
/// probabilities about its text, fields or conversation, as
/// [SystemOneDecisionMapper] maps them; TypeSafe's request id
/// (`x-typesafe-request-id`) is the response's id.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`, operation `decision`, as [provider]) in
/// the registry the model is given.
///
/// Spring AI (Java): `SystemOneDecisionModel` (on `SystemOneClient`).
final class SystemOneDecisionModel extends DecisionModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  SystemOneDecisionModel(
    this._api,
    this.defaultOptions, {
    this.provider = defaultProvider,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    DecisionModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = DecisionModelObservations(
         provider,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// TypeSafe's API root.
  static const defaultBaseUrl = 'https://api.typesafe.ai';

  /// The provider's name in the observations.
  static const defaultProvider = 'systemone';

  /// The header of TypeSafe's request id.
  static const requestIdHeader = 'x-typesafe-request-id';

  final SystemOneApi _api;

  /// The options a prompt's own options are merged over.
  final SystemOneDecisionOptions defaultOptions;

  /// The provider's name in the observations, such as `laya`.
  final String provider;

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
        () => _api.systemOne(body),
      );
      final response =
          entity.body ??
          (throw StateError('The decision response had no body'));
      return SystemOneDecisionMapper.response(
        prompt,
        response,
        switch (entity.headers[requestIdHeader]?.trim()) {
          final id? when id.isNotEmpty => id,
          _ => null,
        },
      );
    });
  }

  /// The request of [prompt] with [options], the default options under
  /// the prompt's own.
  SystemOneRequest request(
    DecisionPrompt prompt,
    SystemOneDecisionOptions options,
  ) {
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No System One decision model: set spring.ai.systemone.decision.model '
        "(such as jev-latest) or the prompt's model option",
      );
    }
    return SystemOneRequest(
      model: model,
      state: SystemOneDecisionMapper.state(prompt.input),
      questions: SystemOneDecisionMapper.questions(prompt),
    );
  }

  /// The server's models. A successful answer without `models` is a
  /// `NonTransientAiException` that names the call, the status, the
  /// content type and the size, never the body.
  Future<List<SystemOneModelInfo>> listModels() =>
      RetryUtils.execute(retryTemplate, () async {
        final answer = SuccessfulAnswer(
          'The System One model list',
          await _api.listModels(),
        );
        return answer.body.models ?? (throw answer.lacking('models'));
      });
}

/// The options of the System One decision model: the model, the only
/// setting the protocol takes per request.
///
/// Spring AI (Java): `SystemOneDecisionOptions`.
class SystemOneDecisionOptions extends DecisionOptions {
  /// Options with [model]; `null` leaves it to the default options.
  const SystemOneDecisionOptions({super.model});

  @override
  SystemOneDecisionOptions mergedWith(DecisionOptions? over) => over == null
      ? this
      : SystemOneDecisionOptions(model: over.model ?? model);
}
