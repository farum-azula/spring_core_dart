import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart';

/// Changes every `ChatClientBuilder` the starter gives out: a default
/// advisor, a default system text, the tools every client has.
///
/// ```dart
/// @Configuration()
/// class ChatClientSetup {
///   @Bean()
///   ChatClientBuilderCustomizer logging() => ChatClientBuilderCustomizer.of(
///     (builder) => builder.defaultAdvisors([const SimpleLoggerAdvisor()]),
///   );
/// }
/// ```
///
/// Spring AI (Java): `ChatClientCustomizer`.
abstract interface class ChatClientBuilderCustomizer {
  /// The customizer that runs [customize].
  const factory ChatClientBuilderCustomizer.of(
    void Function(ChatClientBuilder builder) customize,
  ) = _FunctionCustomizer;

  /// Changes [builder].
  void customize(ChatClientBuilder builder);
}

final class _FunctionCustomizer implements ChatClientBuilderCustomizer {
  const _FunctionCustomizer(this._customize);

  final void Function(ChatClientBuilder builder) _customize;

  @override
  void customize(ChatClientBuilder builder) => _customize(builder);
}

/// Sets up a builder as the starter's `ChatClientBuilder` bean is: with
/// every `ChatClientBuilderCustomizer` bean, in their order. For a client
/// of another model than the main one:
///
/// ```dart
/// @Configuration()
/// class ChatClients {
///   @Bean()
///   ChatClient ollamaChat(
///     ChatClientBuilderConfigurer configurer,
///     @Qualifier('ollamaChatModel') ChatModel model,
///   ) => configurer.configure(ChatClient.builder(model)).build();
/// }
/// ```
///
/// A bare `ChatClient.builder(model)` has none of the customizers.
///
/// Spring AI (Java): `ChatClientBuilderConfigurer`.
final class ChatClientBuilderConfigurer {
  /// The configurer applying [customizers], in order.
  ChatClientBuilderConfigurer(Iterable<ChatClientBuilderCustomizer> customizers)
    : customizers = List.unmodifiable(customizers);

  /// The customizers, in order.
  final List<ChatClientBuilderCustomizer> customizers;

  /// [builder] after every customizer.
  ChatClientBuilder configure(ChatClientBuilder builder) {
    for (final customizer in customizers) {
      customizer.customize(builder);
    }
    return builder;
  }
}
