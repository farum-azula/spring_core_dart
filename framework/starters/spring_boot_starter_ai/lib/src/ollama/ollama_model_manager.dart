import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, SpringLog;
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_models_api.dart';

/// When a model is downloaded before it is used.
///
/// Spring AI (Java): `PullModelStrategy`.
enum PullModelStrategy {
  /// Always: a newer version of the model replaces the one Ollama has.
  always,

  /// Only when Ollama does not have the model.
  whenMissing,

  /// Never: the model must be there (`ollama pull` it first).
  never,
}

/// How a model's `OllamaModelManager` pulls: the [pullModelStrategy], the
/// [additionalModels] pulled with the model, how long a pull may wait for
/// its next line of progress ([timeout]) and how many times a failed pull
/// is tried again ([maxRetries]).
///
/// Spring AI (Java): `ModelManagementOptions`.
final class ModelManagementOptions {
  /// The options of these values; by default nothing is pulled.
  const ModelManagementOptions({
    this.pullModelStrategy = PullModelStrategy.never,
    this.additionalModels = const [],
    this.timeout = const Duration(minutes: 5),
    this.maxRetries = 0,
  });

  /// When the model is downloaded. Default: [PullModelStrategy.never].
  final PullModelStrategy pullModelStrategy;

  /// Models pulled with the model, as [pullModelStrategy] says.
  final List<String> additionalModels;

  /// How long a pull may wait for its next line of progress.
  final Duration timeout;

  /// How many times a failed pull is tried again, 5 seconds after the
  /// first failure and twice as long after each other.
  final int maxRetries;

  /// Whether these options pull anything.
  bool get pullsModels => pullModelStrategy != PullModelStrategy.never;
}

/// Pulls, finds and deletes Ollama's models through [api].
///
/// Spring AI (Java): `OllamaModelManager`.
final class OllamaModelManager {
  /// The manager on [api], reading the progress with [mapper].
  OllamaModelManager(
    this.api,
    this.mapper, [
    this.options = const ModelManagementOptions(),
  ]);

  static const _log = SpringLog('spring.ai.ollama');

  /// The client the calls go through.
  final OllamaModelsApi api;

  /// What reads the progress of a pull.
  final ObjectMapper mapper;

  /// How it pulls.
  final ModelManagementOptions options;

  /// Pulls [model] and the [ModelManagementOptions.additionalModels], as
  /// [ModelManagementOptions.pullModelStrategy] says; `null` (nothing to
  /// wait for) when that is [PullModelStrategy.never].
  Future<void>? initialize(String? model) {
    if (!options.pullsModels) {
      return null;
    }
    return () async {
      for (final name in options.additionalModels) {
        await pullModel(name);
      }
      if (model != null && model.isNotEmpty) {
        await pullModel(model);
      }
    }();
  }

  /// Whether Ollama has [model] (`model` is `model:latest`). A successful
  /// answer without `models` is a `NonTransientAiException` that names the
  /// call, the status, the content type and the size, never the body: it
  /// is not read as no models, which would pull the model again or skip
  /// its deletion.
  Future<bool> isModelAvailable(String model) async {
    final wanted = _normalized(model);
    final answer = SuccessfulAnswer(
      'The Ollama model list',
      await api.listModels(),
    );
    final models = answer.body.models ?? (throw answer.lacking('models'));
    return models.any((m) => m.name == wanted);
  }

  /// Deletes [model], when Ollama has it.
  Future<void> deleteModel(String model) async {
    if (!await isModelAvailable(model)) {
      _log.info('Model $model not found');
      return;
    }
    await api.deleteModel(OllamaDeleteModelRequest(model: model));
    _log.info('Deleted the model $model');
  }

  /// Pulls [model] as [strategy] says (by default the options'); fails
  /// when Ollama does not have it afterwards.
  Future<void> pullModel(String model, [PullModelStrategy? strategy]) async {
    final chosen = strategy ?? options.pullModelStrategy;
    if (chosen == PullModelStrategy.never) {
      return;
    }
    if (chosen == PullModelStrategy.whenMissing &&
        await isModelAvailable(model)) {
      return;
    }
    _log.info("Pulling the model '$model'");
    for (var attempt = 0; ; attempt++) {
      try {
        await _pull(model);
        break;
      } on Object catch (error) {
        if (attempt >= options.maxRetries) {
          rethrow;
        }
        _log.warning("Pulling '$model' failed ($error); trying again");
        await Future<void>.delayed(const Duration(seconds: 5) * (1 << attempt));
      }
    }
    if (!await isModelAvailable(model)) {
      throw StateError(
        "Failed to pull the model '$model': Ollama does not list it after "
        'the pull',
      );
    }
    _log.info("Pulled the model '$model'");
  }

  Future<void> _pull(String model) async {
    String? status;
    final lines = api
        .pullModel(OllamaPullModelRequest(model: model))
        .timeout(options.timeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (line.trim().isEmpty) {
        continue;
      }
      final progress = mapper.readValue<OllamaProgressResponse>(line);
      if (progress.error case final error?) {
        throw StateError("Pulling '$model' failed: $error");
      }
      if (progress.status case final now? when now != status) {
        status = now;
        _log.info("Pulling the model '$model': $now");
      }
      if (status == 'success') {
        return;
      }
    }
  }

  static String _normalized(String model) {
    final name = model.trim();
    return name.contains(':') ? name : '$name:latest';
  }
}
