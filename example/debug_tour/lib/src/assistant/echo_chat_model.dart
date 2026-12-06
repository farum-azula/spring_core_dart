import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// The app's chat model: an on-device model of its own that answers with
/// what it was told, so the app runs with no network and no key. With no
/// provider in `spring.ai.model.chat`, it is the model the
/// `ChatClientBuilder` bean is built on.
@Component()
class EchoChatModel extends LocalChatModel {
  /// A model ready at once: there is nothing to load.
  EchoChatModel() : super(readiness: const ModelAvailable());

  @override
  ModelCapabilities get capabilities =>
      const ModelCapabilities(contextWindow: 8192);

  @override
  Future<void> prepare([ProgressSink? progress]) async =>
      readiness = const ModelAvailable();

  @override
  Stream<ChatResponse> generate(Prompt prompt) => Stream.value(
    ChatResponse([
      Generation(
        AssistantMessage.text('You wrote: ${prompt.userMessage?.text ?? ''}'),
      ),
    ]),
  );
}
