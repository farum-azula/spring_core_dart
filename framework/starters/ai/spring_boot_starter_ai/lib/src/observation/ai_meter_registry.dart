import 'package:spring_boot_dart/spring_boot_dart.dart' show ObservationContext;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';

/// Where the AI metrics go: the counters of the tokens the models used
/// (`gen_ai.client.token.usage`, by `gen_ai.token.type` and the tags of
/// the observation).
///
/// With a bean of this type the starter counts the tokens of every chat
/// and embedding model call (the `chatModelMeterObservationHandler` and
/// `embeddingModelMeterObservationHandler` beans); without one it counts
/// nothing. Connect it to the application's metrics, or use
/// [SimpleAiMeterRegistry].
///
/// Spring AI (Java): Micrometer's `MeterRegistry`, whose bean turns the
/// meter handlers on; the framework has no meter registry yet, so the
/// starter takes this one.
abstract interface class AiMeterRegistry {
  /// Adds [amount] to the counter [name] of [tags]; [description] says
  /// what it counts.
  void increment(
    String name,
    num amount, {
    required Map<String, String> tags,
    String? description,
  });
}

/// One counter of a [SimpleAiMeterRegistry]: its [name], [tags] and
/// [count].
final class AiCounter {
  /// The counter [name] of [tags] at [count].
  const AiCounter(this.name, this.tags, this.count, {this.description});

  /// The metric's name.
  final String name;

  /// Its tags.
  final Map<String, String> tags;

  /// What was added up.
  final num count;

  /// What it counts.
  final String? description;

  @override
  String toString() => 'AiCounter($name $tags = $count)';
}

/// An [AiMeterRegistry] in memory: for tests, a debug screen, or an
/// application that reads its counters itself.
///
/// Spring AI (Java): Micrometer's `SimpleMeterRegistry`.
final class SimpleAiMeterRegistry implements AiMeterRegistry {
  /// An empty registry.
  SimpleAiMeterRegistry();

  final Map<String, AiCounter> _counters = {};

  @override
  void increment(
    String name,
    num amount, {
    required Map<String, String> tags,
    String? description,
  }) {
    final sorted = Map.fromEntries(
      tags.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    final key = '$name$sorted';
    final current = _counters[key];
    _counters[key] = AiCounter(
      name,
      Map.unmodifiable(sorted),
      (current?.count ?? 0) + amount,
      description: description ?? current?.description,
    );
  }

  /// Every counter, in the order first counted.
  List<AiCounter> get counters => List.unmodifiable(_counters.values);

  /// The sum of the counters [name] whose tags include [tags].
  num count(String name, [Map<String, String> tags = const {}]) => [
    for (final counter in _counters.values)
      if (counter.name == name &&
          tags.entries.every((tag) => counter.tags[tag.key] == tag.value))
        counter.count,
  ].fold(0, (a, b) => a + b);
}

/// Counts the tokens of a model call's [Usage] into an [AiMeterRegistry]:
/// `gen_ai.client.token.usage` once for each [AiTokenType], tagged with
/// the observation's low-cardinality key values.
///
/// Spring AI (Java): `ModelUsageMetricsGenerator`.
abstract final class ModelUsageMetricsGenerator {
  static const _description = 'Measures number of input and output tokens used';

  /// Counts [usage] into [registry] with the tags of [context].
  static void generate(
    Usage usage,
    ObservationContext context,
    AiMeterRegistry registry,
  ) {
    for (final (type, tokens) in [
      (AiTokenType.input, usage.promptTokens),
      (AiTokenType.output, usage.completionTokens),
      (AiTokenType.total, usage.totalTokens),
    ]) {
      registry.increment(
        AiObservationMetricNames.tokenUsage.value,
        tokens,
        tags: {
          AiObservationMetricAttributes.tokenType.value: type.value,
          ...context.lowCardinalityKeyValues,
        },
        description: _description,
      );
    }
  }
}
