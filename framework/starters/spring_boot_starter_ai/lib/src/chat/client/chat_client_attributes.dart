/// The keys of the values a `ChatClient` puts into a request's context.
///
/// Spring AI (Java): `ChatClientAttributes`.
abstract final class ChatClientAttributes {
  /// The format instructions of `entity<T>()`, added to the user message
  /// by the model's advisor.
  static const outputFormat = 'spring.ai.chat.client.output.format';

  /// The JSON Schema of `entity<T>()` for a provider's own structured
  /// output (a `Map` or its JSON text).
  static const structuredOutputSchema =
      'spring.ai.chat.client.structured.output.schema';

  /// `true`: the provider's own structured output is asked for.
  static const structuredOutputNative =
      'spring.ai.chat.client.structured.output.native';

  /// `false`: no `ToolCallingAdvisor` is added by the client.
  static const toolCallingAdvisorAutoRegister =
      'spring.ai.chat.client.tool.calling.advisor.auto-register';
}

/// The advisor params a `ChatClient` itself reads.
///
/// Spring AI (Java): `AdvisorParams`.
abstract final class AdvisorParams {
  /// The params that ask for the provider's own structured output, as
  /// `entity<T>(useProviderStructuredOutput: true)` does; set on a
  /// client's defaults, they ask for it on every `entity<T>()` call:
  ///
  /// ```dart
  /// @Introspected()
  /// class Book {
  ///   Book(this.title, this.author);
  ///   final String title;
  ///   final String author;
  /// }
  ///
  /// Future<Book> suggestBook(ChatClient chat) => chat
  ///     .prompt('Suggest a book about the sea')
  ///     .advisors([], params: AdvisorParams.enableNativeStructuredOutput)
  ///     .call()
  ///     .entity<Book>();
  /// ```
  static const Map<String, Object?> enableNativeStructuredOutput = {
    ChatClientAttributes.structuredOutputNative: true,
  };

  /// `false` leaves the client's `ToolCallingAdvisor` out of this call:
  /// the tool calls the model asks for come back in the response, unrun.
  ///
  /// ```dart
  /// Future<ChatResponse?> askWithoutToolLoop(ChatClient chat) => chat
  ///     .prompt('What is the weather in Paris?')
  ///     .advisors([], params: {
  ///       AdvisorParams.toolCallingAdvisorAutoRegister: false,
  ///     })
  ///     .call()
  ///     .chatResponse();
  /// ```
  static const String toolCallingAdvisorAutoRegister =
      ChatClientAttributes.toolCallingAdvisorAutoRegister;
}
