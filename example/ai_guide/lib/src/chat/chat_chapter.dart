// Chat: a ChatClient on the chat model the properties name (Ollama).
//
//   dart run bin/main.dart --spring.profiles.active=chat
//
// Declarative: a bean gets the ChatClientBuilder (set up from the
// properties and the application's customizers) and keeps a client with
// its defaults (Librarian). Programmatic: a client made in code on the
// ChatModel bean, with a Prompt of its own messages and options.
import 'dart:io';

import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/chat/librarian.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Runs both ways when the application starts.
@Component()
@Profile(['chat'])
@Log()
class ChatChapter implements ApplicationRunner {
  ChatChapter(this.librarian, this.chatModel);

  final Librarian librarian;
  final ChatModel chatModel;

  @override
  Future<void> run(ApplicationArguments args) async {
    log.info('A call: ${await librarian.recommend('rainy')}');

    // A stream: its tokens written as they come. A logger writes whole
    // records, a line each, so the tokens go to the console itself.
    var chunks = 0;
    log.info('A stream:');
    await librarian.recommendStreaming('quiet').forEach((token) {
      chunks++;
      stdout.write(token);
    });
    stdout.writeln();
    log.info('the stream ended after $chunks chunks');

    // Programmatic: a client of the model, a prompt of messages and the
    // provider's own options, and the response's metadata.
    final response = await ChatClient.create(chatModel)
        .promptOf(
          Prompt(
            [
              SystemMessage('You answer with one word.'),
              UserMessage('The colour of the sky on a clear day?'),
            ],
            options: const OllamaChatOptions(temperature: 0),
          ),
        )
        .call()
        .chatResponse();
    final usage = response!.metadata.usage;
    log.info(
      'Programmatic, with options and usage: ${response.text} (model '
      '${response.metadata.model}, ${usage.promptTokens} tokens in, '
      '${usage.completionTokens} out)',
    );
  }
}
