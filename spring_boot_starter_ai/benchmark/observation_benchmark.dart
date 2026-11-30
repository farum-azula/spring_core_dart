// What the observations and the retries cost a call: a ChatClient call
// (its advisors, the tool loop, the model) and a provider's model call
// path on an answer that is already there, with no registry
// (ObservationRegistry.noop), with a registry without handlers (the
// `observationRegistry` bean of an application that has none), and with
// one handler (observed).
//
//   dart compile exe benchmark/observation_benchmark.dart -o /tmp/observe
//   /tmp/observe
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

const _rounds = 200000;

final _answer = ChatResponse([Generation(AssistantMessage.text('Dune.'))]);

final class _InstantModel implements ChatModel {
  @override
  Future<ChatResponse> call(Prompt prompt) async => _answer;

  @override
  Stream<ChatResponse> stream(Prompt prompt) => Stream.value(_answer);

  @override
  ChatOptions get defaultOptions => const ChatOptions(model: 'm');
}

final class _Counting extends ObservationHandler {
  int stopped = 0;

  @override
  void onStop(ObservationContext context) => stopped++;
}

Future<double> _nanosPerCall(Future<Object?> Function() call) async {
  for (var i = 0; i < _rounds ~/ 10; i++) {
    await call();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _rounds; i++) {
    await call();
  }
  return watch.elapsedMicroseconds * 1000 / _rounds;
}

Future<void> main() async {
  final registries = {
    'no registry (noop)': ObservationRegistry.noop,
    'registry without handlers': ObservationRegistry(),
    'registry with a handler': ObservationRegistry(handlers: [_Counting()]),
  };
  final model = _InstantModel();
  final prompt = Prompt.text('A book?');
  const options = ChatOptions(model: 'm');

  stdout.writeln('Model call path (work only, the shared helper, + retry):');
  final bare = await _nanosPerCall(() => model.call(prompt));
  stdout.writeln('  the work alone: ${bare.toStringAsFixed(0)} ns');
  for (final MapEntry(key: name, value: registry) in registries.entries) {
    final observations = ChatModelObservations('ollama', registry: registry);
    final observed = await _nanosPerCall(
      () => observations.call(prompt, options, () => model.call(prompt)),
    );
    final retried = await _nanosPerCall(
      () => observations.call(
        prompt,
        options,
        () => RetryUtils.execute(
          RetryUtils.defaultRetryTemplate,
          () => model.call(prompt),
        ),
      ),
    );
    stdout.writeln(
      '  $name: ${observed.toStringAsFixed(0)} ns '
      '(+${(observed - bare).toStringAsFixed(0)}), with the retry '
      '${retried.toStringAsFixed(0)} ns',
    );
  }

  stdout.writeln('ChatClient call (2 advisors, the model):');
  for (final MapEntry(key: name, value: registry) in registries.entries) {
    final chat = ChatClient.builder(
      model,
      observationRegistry: registry,
    ).build();
    final perCall = await _nanosPerCall(
      () => chat.prompt('A book?').call().chatResponse(),
    );
    stdout.writeln('  $name: ${perCall.toStringAsFixed(0)} ns');
  }
}
