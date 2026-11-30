import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// Declarative: the client of a service, its defaults set once.
@Service()
@Profile(['chat'])
class Librarian {
  Librarian(ChatClientBuilder builder)
    : chat = builder
          .defaultSystem('You are a librarian. Answer in two short sentences.')
          .build();

  final ChatClient chat;

  /// One call, the whole answer; `{mood}` filled from [mood].
  Future<String?> recommend(String mood) => chat
      .prompt()
      .user('Recommend a book for a {mood} evening.', params: {'mood': mood})
      .call()
      .content();

  /// The same, streamed: the text as the model writes it.
  Stream<String> recommendStreaming(String mood) =>
      chat.prompt('Recommend a book for a $mood evening.').stream().content();
}
