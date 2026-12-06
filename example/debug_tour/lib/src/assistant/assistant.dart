import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The conversation with the model, held by a bean: the assistant's screen
/// shows it, and the application ends it when it closes.
@Component()
class Assistant {
  /// A conversation on the [builder]'s chat client and the app's [catalog],
  /// told of the app's components only.
  Assistant(ChatClientBuilder builder, A2uiCatalog catalog)
    : conversation = A2uiConversation(
        builder.build(),
        catalog,
        capabilities: const ModelCapabilities(contextWindow: 8192),
        components: {for (final c in catalog.components) catalog.nameOf(c)},
      );

  /// The texts and the surfaces so far.
  final A2uiConversation conversation;

  /// Ends the conversation.
  @PreDestroy()
  void close() => conversation.dispose();
}
