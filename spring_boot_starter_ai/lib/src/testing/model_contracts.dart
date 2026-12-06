import 'dart:async';

import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/local/local_chat_model.dart';

/// What everything built on [ChatModel] expects of an application's model
/// (an adapter over a local engine, its own backend), checked on a real
/// call: a test of the adapter calls [verify].
///
/// The rules: `call` answers a generation and no half-written tool call;
/// `stream` gives something, and text where `call` does; the usage is not
/// negative. A [LocalChatModel] also refuses an image at once unless it
/// sees images, and gets the whole conversation: asked for three code
/// words, one in the system text, one two turns before and one in the
/// question, its answer names the first two (an adapter that hands its
/// engine the last user message alone names only the last).
///
/// ```dart
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// import 'package:spring_boot_starter_ai/testing.dart';
/// import 'package:test/test.dart';
///
/// // Called by the test of an adapter with the adapter's model.
/// void testChatModelContract(Future<ChatModel> Function() openModel) {
///   test('the adapter keeps the ChatModel contract', () async {
///     await ChatModelContract.verify(await openModel());
///   });
/// }
/// ```
abstract final class ChatModelContract {
  /// The broken rules of [model] on [prompt] (a short question unless
  /// given); empty when it keeps them.
  static Future<List<String>> violations(
    ChatModel model, {
    Prompt? prompt,
  }) async {
    final asked = prompt ?? Prompt.text('Say hello in one word.');
    final broken = <String>[];
    final whole = await model.call(asked);
    if (whole.results.isEmpty) {
      broken.add('call() answered no generation');
    }
    if (whole.results.any(
      (g) => g.output.parts.any((p) => p is ToolCallPart && p.partial),
    )) {
      broken.add('call() answered a partial tool call');
    }
    final chunks = await model.stream(asked).toList();
    if (chunks.isEmpty) {
      broken.add('stream() gave nothing');
    }
    final streamed = [
      for (final chunk in chunks)
        for (final g in chunk.results) g.output.text,
    ].join();
    final calls = chunks.any((c) => c.hasToolCalls);
    if (streamed.isEmpty && !calls && whole.text.isNotEmpty) {
      broken.add('stream() gave no text where call() did');
    }
    final usage = whole.metadata.usage;
    if (usage.promptTokens < 0 || usage.completionTokens < 0) {
      broken.add('call() reported negative usage');
    }
    if (model case final LocalChatModel local) {
      broken.addAll(await _localViolations(local));
    }
    return broken;
  }

  /// Fails with the broken rules of [model], if any.
  static Future<void> verify(ChatModel model, {Prompt? prompt}) async {
    final broken = await violations(model, prompt: prompt);
    if (broken.isNotEmpty) {
      throw StateError(
        '${model.runtimeType} breaks the ChatModel contract: '
        '${broken.join('; ')}',
      );
    }
  }

  static Future<List<String>> _localViolations(LocalChatModel model) async {
    final broken = <String>[];
    // A code word in the system text, one two turns before, one in the
    // question: an adapter that hands its engine the last user message
    // alone names only the last.
    final conversation = Prompt([
      SystemMessage('The third code word is cedar.'),
      UserMessage('The first code word is amber. Remember it.'),
      AssistantMessage.text('I will remember it.'),
      UserMessage(
        'The second code word is violet. Name the three code words, '
        'nothing else.',
      ),
    ]);
    final answer = (await model.call(conversation)).text.toLowerCase();
    if (!answer.contains('amber')) {
      broken.add(
        'the earlier turns of a prompt did not reach the model (it did not '
        'name a code word said two turns before; hand the engine the whole '
        'conversation, as ConversationText writes it)',
      );
    }
    if (!answer.contains('cedar')) {
      broken.add(
        'the system text of a prompt did not reach the model (it did not '
        'name the code word of the system message)',
      );
    }
    if (!model.capabilities.images) {
      final withImage = Prompt([
        UserMessage(
          'What is this?',
          media: [
            Media.png(const [0]),
          ],
        ),
      ]);
      try {
        await model.stream(withImage).drain<void>();
        broken.add('an image went to a model that does not see images');
      } on ArgumentError {
        // Refused at once, as it should be.
      }
    }
    return broken;
  }
}

/// What everything built on [EmbeddingModel] expects of an application's
/// model, checked on real calls.
abstract final class EmbeddingModelContract {
  /// The broken rules of [model]; empty when it keeps them.
  static Future<List<String>> violations(EmbeddingModel model) async {
    final broken = <String>[];
    final dimensions = await model.dimensions();
    final one = await model.embed('sand');
    if (one.length != dimensions) {
      broken.add(
        'embed() gave ${one.length} values, dimensions() says $dimensions',
      );
    }
    final both = await model.embedAll(['sand', 'sea']);
    if (both.length != 2) {
      broken.add('embedAll() of 2 texts gave ${both.length} vectors');
    }
    final response = await model.call(EmbeddingRequest(['a', 'b', 'c']));
    final indexes = [for (final e in response.results) e.index];
    if (indexes.length != 3 || indexes.indexed.any((e) => e.$1 != e.$2)) {
      broken.add('call() gave the vectors out of order: $indexes');
    }
    return broken;
  }

  /// Fails with the broken rules of [model], if any.
  static Future<void> verify(EmbeddingModel model) async {
    final broken = await violations(model);
    if (broken.isNotEmpty) {
      throw StateError(
        '${model.runtimeType} breaks the EmbeddingModel contract: '
        '${broken.join('; ')}',
      );
    }
  }
}
