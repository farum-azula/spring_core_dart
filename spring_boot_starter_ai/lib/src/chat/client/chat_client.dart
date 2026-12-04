import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, Resource, TypeInfo;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor_chains.dart';
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_attributes.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/client/content_filtered_exception.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/guardrail_refusal.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/template_renderer.dart';
import 'package:spring_boot_starter_ai/src/converter/structured_output_converter.dart';
import 'package:spring_boot_starter_ai/src/converter/structured_output_validation_advisor.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_advisor.dart';

/// The fluent API over a [ChatModel]: a prompt of system and user text,
/// messages, tools, advisors and options, called whole or streamed.
///
/// An application gets one from the `ChatClientBuilder` bean, set up with
/// its defaults:
///
/// ```dart
/// @Service()
/// class Librarian {
///   Librarian(ChatClientBuilder builder)
///     : chat = builder.defaultSystem('You recommend books.').build();
///   final ChatClient chat;
///
///   Future<String?> recommend(String mood) =>
///       chat
///           .prompt()
///           .user('Something for a {mood} evening', params: {'mood': mood})
///           .call()
///           .content();
///
///   Stream<String> recommendStreaming(String mood) =>
///       chat.prompt('Something for a $mood evening').stream().content();
/// }
/// ```
///
/// Dart has no overloads: where Spring takes a `Consumer<UserSpec>`
/// (`user(u -> u.text(text).param("mood", mood).media(media))`), the
/// methods take named arguments (`user(text, params: {'mood': mood},
/// media: media)`), `prompt(Prompt)` is [ChatClient.promptOf], and
/// `system(Resource)` / `user(Resource)` are
/// [ChatClientRequestSpec.systemResource] /
/// [ChatClientRequestSpec.userResource].
///
/// A text from a `Resource` is read when the request first runs (a
/// resource is read asynchronously in Dart; Spring reads it at once), and
/// once: every call of a client whose default it is uses the text read
/// first. A resource that cannot be read fails the call.
///
/// Each call (and each listen of a stream) is an observation
/// (`spring.ai.chat.client`), each advisor of its chain one inside it
/// (`spring.ai.advisor`), when the builder was given an
/// `ObservationRegistry` with handlers.
///
/// Spring AI (Java): `ChatClient`.
abstract interface class ChatClient {
  /// A client of [chatModel] with no defaults. Prefer the `ChatClientBuilder`
  /// bean, which carries the application's customizers and observations.
  static ChatClient create(ChatModel chatModel) => builder(chatModel).build();

  /// A builder of a client of [chatModel], its calls observed in
  /// [observationRegistry] (none by default) as the conventions say.
  static ChatClientBuilder builder(
    ChatModel chatModel, {
    ObservationRegistry? observationRegistry,
    ChatClientObservationConvention? chatClientObservationConvention,
    AdvisorObservationConvention? advisorObservationConvention,
  }) => ChatClientBuilder(
    chatModel,
    observationRegistry: observationRegistry,
    chatClientObservationConvention: chatClientObservationConvention,
    advisorObservationConvention: advisorObservationConvention,
  );

  /// A new request from this client's defaults.
  ///
  /// [userText], when given, is a user message of the request's
  /// [ChatClientRequestSpec.messages] (Spring AI's `prompt(String)`, a
  /// `new Prompt(content)`): the client's default user text, if any,
  /// still follows it, and [ChatClientRequestSpec.user] sets that text
  /// apart from it. A blank [userText] is an [ArgumentError].
  ChatClientRequestSpec prompt([String? userText]);

  /// A new request from this client's defaults, starting with the
  /// messages of [prompt] and its options merged over the client's.
  ///
  /// Spring AI (Java): `prompt(Prompt)`.
  ChatClientRequestSpec promptOf(Prompt prompt);

  /// A builder holding this client's defaults, for a client that differs.
  ChatClientBuilder mutate();
}

/// Builds a [ChatClient] and its defaults: what every request of the
/// client starts from.
///
/// The `ChatClientBuilder` bean is a new builder for each injection
/// (prototype), set up by the `ChatClientBuilderConfigurer` with the
/// application's `ChatClientBuilderCustomizer` beans.
///
/// Spring AI (Java): `ChatClient.Builder`.
final class ChatClientBuilder {
  /// A builder of a client of [chatModel], its calls observed in
  /// [observationRegistry] (none by default) as the conventions say.
  ChatClientBuilder(
    this.chatModel, {
    ObservationRegistry? observationRegistry,
    ChatClientObservationConvention? chatClientObservationConvention,
    AdvisorObservationConvention? advisorObservationConvention,
  }) {
    _defaults
      ..observationRegistry = observationRegistry ?? ObservationRegistry.noop
      ..clientConvention =
          chatClientObservationConvention ??
          const DefaultChatClientObservationConvention()
      ..advisorConvention =
          advisorObservationConvention ??
          const DefaultAdvisorObservationConvention();
  }

  ChatClientBuilder._copy(ChatClientBuilder other)
    : chatModel = other.chatModel,
      _defaults = other._defaults.copy();

  /// The model of the clients built.
  final ChatModel chatModel;

  _RequestState _defaults = _RequestState();

  /// The system text of every request; [params] fill its placeholders,
  /// [metadata] goes with the message.
  ChatClientBuilder defaultSystem(
    String text, {
    Map<String, Object?> params = const {},
    Map<String, Object?> metadata = const {},
  }) => this.._defaults.system(text, params, metadata);

  /// The system text of every request: the text of [text], decoded with
  /// [encoding] and read when the first request runs; [params] fill its
  /// placeholders, [metadata] goes with the message.
  ///
  /// Spring AI (Java): `defaultSystem(Resource)`,
  /// `defaultSystem(Resource, Charset)`.
  ChatClientBuilder defaultSystemResource(
    Resource text, {
    Encoding encoding = utf8,
    Map<String, Object?> params = const {},
    Map<String, Object?> metadata = const {},
  }) => this.._defaults.systemFrom(text, encoding, params, metadata);

  /// The user text of every request that gives none; [params] fill its
  /// placeholders, [media] follow it, [metadata] goes with the message.
  ChatClientBuilder defaultUser(
    String text, {
    Map<String, Object?> params = const {},
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) => this.._defaults.user(text, params, media, metadata);

  /// The user text of every request that gives none: the text of [text],
  /// decoded with [encoding] and read when the first request runs;
  /// [params] fill its placeholders, [media] follow it, [metadata] goes
  /// with the message.
  ///
  /// Spring AI (Java): `defaultUser(Resource)`,
  /// `defaultUser(Resource, Charset)`.
  ChatClientBuilder defaultUserResource(
    Resource text, {
    Encoding encoding = utf8,
    Map<String, Object?> params = const {},
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) => this.._defaults.userFrom(text, encoding, params, media, metadata);

  /// Advisors of every request; [params] go into the advisors' context.
  ChatClientBuilder defaultAdvisors(
    List<Advisor> advisors, {
    Map<String, Object?> params = const {},
  }) => this.._defaults.advise(advisors, params);

  /// The options of every request (a request's own options are merged
  /// over them).
  ChatClientBuilder defaultOptions(ChatOptions options) =>
      this.._defaults.options = _merged(_defaults.options, options);

  /// Tools of every request: `ToolCallback`s, `ToolCallbackProvider`s or
  /// beans with `@Tool` methods. An `AsyncToolCallbackProvider` (the MCP
  /// clients' tools) is resolved again when each request runs.
  ChatClientBuilder defaultTools(List<Object> tools) =>
      this.._defaults.addToolsOf(tools);

  /// Values given to every tool call, never sent to the model.
  ChatClientBuilder defaultToolContext(Map<String, Object?> context) =>
      this.._defaults.toolContext.addAll(context);

  /// What fills the placeholders of the system and user text.
  ChatClientBuilder defaultTemplateRenderer(TemplateRenderer renderer) =>
      this.._defaults.renderer = renderer;

  /// The advisor that runs the tool loop of every call that has no
  /// `ToolAdvisor` of its own; `null` registers none, so the calls a model
  /// asks for come back unrun (`spring.ai.chat.client.tool-calling.enabled:
  /// false`). A `ToolCallingAdvisor()` by default.
  ChatClientBuilder toolCallingAdvisor(ToolCallingAdvisor? advisor) =>
      this.._defaults.toolCallingAdvisor = advisor;

  /// What `entity<T>()` reads answers with: the application's
  /// `ObjectMapper` (the `ChatClientBuilder` bean has it), which knows its
  /// `@Introspected` classes. A new `ObjectMapper()` by default.
  ChatClientBuilder objectMapper(ObjectMapper mapper) =>
      this.._defaults.mapper = mapper;

  /// Runs [configure] on this builder (a customizer's change).
  ChatClientBuilder apply(void Function(ChatClientBuilder builder) configure) {
    configure(this);
    return this;
  }

  /// A copy of this builder.
  // Spring's name.
  // ignore: use_to_and_as_if_applicable
  ChatClientBuilder clone() => ChatClientBuilder._copy(this);

  /// The client.
  ChatClient build() => _DefaultChatClient(chatModel, _defaults.copy());
}

/// A request being described: its text, messages, tools, advisors and
/// options, and how it runs ([call], [stream]).
///
/// Spring AI (Java): `ChatClient.ChatClientRequestSpec`.
final class ChatClientRequestSpec {
  ChatClientRequestSpec._(this._chatModel, this._state);

  final ChatModel _chatModel;
  final _RequestState _state;

  /// The system text (replacing the client's default; empty text keeps
  /// it); [params] fill its placeholders and [metadata] goes with the
  /// message, both added to the default's.
  ///
  /// Spring AI (Java): `system(Consumer<PromptSystemSpec>)`.
  ChatClientRequestSpec system(
    String text, {
    Map<String, Object?> params = const {},
    Map<String, Object?> metadata = const {},
  }) => this.._state.system(text, params, metadata);

  /// The system text (replacing the client's default): the text of
  /// [text], decoded with [encoding] and read when the request runs;
  /// [params] and [metadata] as with [system].
  ///
  /// Spring AI (Java): `system(Resource)`, `system(Resource, Charset)`,
  /// `PromptSystemSpec.text(Resource)`.
  ChatClientRequestSpec systemResource(
    Resource text, {
    Encoding encoding = utf8,
    Map<String, Object?> params = const {},
    Map<String, Object?> metadata = const {},
  }) => this.._state.systemFrom(text, encoding, params, metadata);

  /// The user text (replacing the client's default; empty text keeps it);
  /// [params] fill its placeholders, [media] follow it and [metadata]
  /// goes with the message, each added to the default's.
  ///
  /// Spring AI (Java): `user(Consumer<PromptUserSpec>)`.
  ChatClientRequestSpec user(
    String text, {
    Map<String, Object?> params = const {},
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) => this.._state.user(text, params, media, metadata);

  /// The user text (replacing the client's default): the text of [text],
  /// decoded with [encoding] and read when the request runs; [params],
  /// [media] and [metadata] as with [user].
  ///
  /// Spring AI (Java): `user(Resource)`, `user(Resource, Charset)`,
  /// `PromptUserSpec.text(Resource)`.
  ChatClientRequestSpec userResource(
    Resource text, {
    Encoding encoding = utf8,
    Map<String, Object?> params = const {},
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) => this.._state.userFrom(text, encoding, params, media, metadata);

  /// Messages before the user text (a conversation so far).
  ChatClientRequestSpec messages(List<Message> messages) =>
      this.._state.messages.addAll(messages);

  /// More advisors, after the client's; [params] go into their context.
  ChatClientRequestSpec advisors(
    List<Advisor> advisors, {
    Map<String, Object?> params = const {},
  }) => this.._state.advise(advisors, params);

  /// Options of this request, merged over the client's.
  ChatClientRequestSpec options(ChatOptions options) =>
      this.._state.options = _merged(_state.options, options);

  /// Tools of this request, with the client's: `ToolCallback`s,
  /// `ToolCallbackProvider`s or beans with `@Tool` methods; an
  /// `AsyncToolCallbackProvider` (the MCP clients' tools) is resolved when
  /// the request runs. Two tools of one name are a `StateError`.
  ChatClientRequestSpec tools(List<Object> tools) =>
      this.._state.addToolsOf(tools);

  /// Values given to the tool calls of this request, with the client's.
  ChatClientRequestSpec toolContext(Map<String, Object?> context) =>
      this.._state.toolContext.addAll(context);

  /// What fills the placeholders of this request's text.
  ChatClientRequestSpec templateRenderer(TemplateRenderer renderer) =>
      this.._state.renderer = renderer;

  /// The request run once, its answer whole.
  CallResponseSpec call() => CallResponseSpec._(_chatModel, _state.copy());

  /// The request run once, its answer as it is written.
  StreamResponseSpec stream() =>
      StreamResponseSpec._(_chatModel, _state.copy());
}

/// The answer of a call, in the form asked for. The call runs when one of
/// the methods is called.
///
/// Spring AI (Java): `ChatClient.CallResponseSpec`.
final class CallResponseSpec {
  CallResponseSpec._(this._chatModel, this._state);

  final ChatModel _chatModel;
  final _RequestState _state;

  /// The answer with the advisors' context.
  Future<ChatClientResponse> chatClientResponse() {
    if (_state.prepare() case final preparing?) {
      return preparing.then(_respond);
    }
    return _respond(const []);
  }

  Future<ChatClientResponse> _respond(List<ToolCallback> resolvedTools) {
    final chain = DefaultCallAdvisorChain(
      [
        ..._state.chainAdvisors().whereType<CallAdvisor>(),
        ChatModelCallAdvisor(_chatModel),
      ],
      observationRegistry: _state.observationRegistry,
      observationConvention: _state.advisorConvention,
    );
    final request = _state.request(_chatModel, resolvedTools);
    final convention = _state.clientConvention;
    final observation = _state.observationRegistry.observation(
      convention.name,
    );
    if (observation.isNoop) {
      return chain.nextCall(request);
    }
    final context = ChatClientObservationContext(
      request,
      advisors: chain.callAdvisors,
    );
    return AiObservations.run(observation, convention, context, () async {
      final response = await chain.nextCall(request);
      context.response = response;
      return response;
    });
  }

  /// The model's response, or `null` when an advisor answered without it.
  Future<ChatResponse?> chatResponse() async =>
      (await chatClientResponse()).chatResponse;

  /// The text of the answer, or `null` when there is none.
  Future<String?> content() async {
    final response = await chatResponse();
    return response?.result?.output.text;
  }

  /// The answer as a value of [T]: the model is told the JSON Schema of
  /// [T] and its JSON is read with the client's `ObjectMapper`. A generic
  /// [T] needs its [type]: `ListType(ClassType<Book>())` for a
  /// `List<Book>` of an application's `@Introspected` class `Book`.
  ///
  /// With [validateSchema], an answer that does not fit the schema goes
  /// back to the model with what is wrong, up to 3 more times (a
  /// [StructuredOutputValidationAdvisor] is added to the call). With
  /// [useProviderStructuredOutput], a model that answers in a schema's
  /// JSON itself (its options are `StructuredOutputChatOptions`) is given
  /// the schema instead of the instructions; another model ignores it.
  ///
  /// The format instructions go into the request's context
  /// ([ChatClientAttributes.outputFormat]); the model's advisor adds them
  /// to the user message at the end of the chain, after every other
  /// advisor (a RAG advisor searches with the user's own text, a memory
  /// keeps it).
  ///
  /// Throws a [GuardrailRefusalException] for a guard's refusal, a
  /// [ContentFilteredException] for an answer a filter stopped that has
  /// no text or cannot be read, and a `StateError` for no answer at all
  /// (where Spring AI returns `null`).
  ///
  /// Spring AI (Java): `entity(Class<T>)`, `entity(ParameterizedTypeReference)`
  /// with `EntityParamSpec`'s `validateSchema()` and
  /// `useProviderStructuredOutput()`.
  Future<T> entity<T>({
    TypeInfo<T>? type,
    bool validateSchema = false,
    bool useProviderStructuredOutput = false,
  }) => entityWith<T>(
    BeanOutputConverter<T>(_state.mapper ?? ObjectMapper(), type: type),
    validateSchema: validateSchema,
    useProviderStructuredOutput: useProviderStructuredOutput,
  );

  /// The answer as [converter] reads it, as with [entity].
  Future<T> entityWith<T>(
    StructuredOutputConverter<T> converter, {
    bool validateSchema = false,
    bool useProviderStructuredOutput = false,
  }) async {
    final response = await _structured(
      converter,
      validateSchema: validateSchema,
      useProviderStructuredOutput: useProviderStructuredOutput,
    ).chatClientResponse();
    final chat = response.chatResponse;
    if (GuardrailRefusal.isRefusal(chat)) {
      throw GuardrailRefusalException(GuardrailRefusal.text(chat) ?? '');
    }
    final generation = chat?.result;
    final text = generation?.output.text;
    final filtered =
        generation?.metadata.category == FinishReasonCategory.filtered;
    if (filtered && (text == null || text.trim().isEmpty)) {
      throw ContentFilteredException(generation?.metadata.finishReason, '');
    }
    if (text == null) {
      throw StateError('The model gave no answer to read as $T');
    }
    try {
      return converter.convert(text);
    } on Object {
      if (filtered) {
        throw ContentFilteredException(generation?.metadata.finishReason, text);
      }
      rethrow;
    }
  }

  /// The model's response and the answer as a value of [T], as with
  /// [entity]; no value (`null`) for a guard's refusal, and for an answer
  /// a filter stopped that has no text or cannot be read (the response
  /// says why).
  ///
  /// Spring AI (Java): `responseEntity(Class<T>)` and
  /// `responseEntity(ParameterizedTypeReference<T>)`, a
  /// `ResponseEntity<ChatResponse, T>`; here [ChatResponseEntity], the
  /// web's `ResponseEntity` being another class.
  Future<ChatResponseEntity<T>> responseEntity<T>({
    TypeInfo<T>? type,
    bool validateSchema = false,
    bool useProviderStructuredOutput = false,
  }) => responseEntityWith<T>(
    BeanOutputConverter<T>(_state.mapper ?? ObjectMapper(), type: type),
    validateSchema: validateSchema,
    useProviderStructuredOutput: useProviderStructuredOutput,
  );

  /// The model's response and the answer as [converter] reads it, as
  /// with [responseEntity].
  Future<ChatResponseEntity<T>> responseEntityWith<T>(
    StructuredOutputConverter<T> converter, {
    bool validateSchema = false,
    bool useProviderStructuredOutput = false,
  }) async {
    final response = await _structured(
      converter,
      validateSchema: validateSchema,
      useProviderStructuredOutput: useProviderStructuredOutput,
    ).chatResponse();
    if (GuardrailRefusal.isRefusal(response)) {
      return ChatResponseEntity(response, null);
    }
    final generation = response?.result;
    final text = generation?.output.text;
    final filtered =
        generation?.metadata.category == FinishReasonCategory.filtered;
    if (text == null || (filtered && text.trim().isEmpty)) {
      return ChatResponseEntity(response, null);
    }
    try {
      return ChatResponseEntity(response, converter.convert(text));
    } on Object {
      if (filtered) {
        return ChatResponseEntity(response, null);
      }
      rethrow;
    }
  }

  // This call with [converter]'s format in the context (and its schema
  // when the provider's own structured output is asked for), checked by a
  // StructuredOutputValidationAdvisor when [validateSchema].
  CallResponseSpec _structured(
    StructuredOutputConverter<Object?> converter, {
    required bool validateSchema,
    required bool useProviderStructuredOutput,
  }) {
    final state = _state.copy();
    final schema = converter.jsonSchema;
    if (useProviderStructuredOutput) {
      state.advisorParams[ChatClientAttributes.structuredOutputNative] = true;
    }
    if (converter.format.trim().isNotEmpty) {
      state.advisorParams[ChatClientAttributes.outputFormat] = converter.format;
    }
    if (state.advisorParams[ChatClientAttributes.structuredOutputNative] ==
            true &&
        schema != null) {
      state.advisorParams[ChatClientAttributes.structuredOutputSchema] = schema;
    }
    if (validateSchema && schema != null) {
      state.advisors.add(
        StructuredOutputValidationAdvisor(
          schema,
          textCleaner: switch (converter) {
            BeanOutputConverter(:final textCleaner) => textCleaner,
            _ => BeanOutputConverter.defaultTextCleaner,
          },
        ),
      );
    }
    return CallResponseSpec._(_chatModel, state);
  }
}

/// The model's response with the value read from it.
///
/// Spring AI (Java): `ResponseEntity<ChatResponse, T>` (`response()`,
/// `entity()`).
final class ChatResponseEntity<T> {
  /// The [response] and its [entity].
  const ChatResponseEntity(this.response, this.entity);

  /// The model's response.
  final ChatResponse? response;

  /// The value of its text; `null` for a guard's refusal and an answer a
  /// filter stopped.
  final T? entity;
}

/// The answer of a streamed call, in the form asked for. The call runs
/// when the stream is listened to.
///
/// Spring AI (Java): `ChatClient.StreamResponseSpec`.
final class StreamResponseSpec {
  StreamResponseSpec._(this._chatModel, this._state);

  final ChatModel _chatModel;
  final _RequestState _state;

  /// The responses with the advisors' context.
  Stream<ChatClientResponse> chatClientResponse() =>
      _state.needsPreparing ? _afterPreparing() : _stream(const []);

  // Prepared when the stream is listened to: a failure is the stream's.
  Stream<ChatClientResponse> _afterPreparing() async* {
    yield* _stream(await _state.prepare() ?? const []);
  }

  Stream<ChatClientResponse> _stream(List<ToolCallback> resolvedTools) {
    final chain = DefaultStreamAdvisorChain(
      [
        ..._state.chainAdvisors().whereType<StreamAdvisor>(),
        ChatModelStreamAdvisor(_chatModel),
      ],
      observationRegistry: _state.observationRegistry,
      observationConvention: _state.advisorConvention,
    );
    final request = _state.request(_chatModel, resolvedTools);
    final registry = _state.observationRegistry;
    final convention = _state.clientConvention;
    if (registry.observation(convention.name).isNoop) {
      return chain.nextStream(request);
    }
    return AiObservations.stream(
      registry,
      convention,
      () => ChatClientObservationContext(
        request,
        advisors: chain.streamAdvisors,
        stream: true,
      ),
      (context) => chain.nextStream(request).map((response) {
        context.response = response;
        return response;
      }),
    );
  }

  /// The model's responses, each with what is new.
  Stream<ChatResponse> chatResponse() => chatClientResponse()
      .map((response) => response.chatResponse)
      .where((response) => response != null)
      .cast<ChatResponse>();

  /// The text as it is written, piece by piece.
  Stream<String> content() => chatResponse()
      .map((response) => response.result?.output.text ?? '')
      .where((text) => text.isNotEmpty);
}

final class _DefaultChatClient implements ChatClient {
  _DefaultChatClient(this._chatModel, this._defaults);

  final ChatModel _chatModel;
  final _RequestState _defaults;

  /// [userText] is a user message of the request's messages, as Spring
  /// AI's `prompt(String)` (`prompt(new Prompt(content))`): the client's
  /// default user text, if any, still follows it. Blank text is an
  /// [ArgumentError].
  @override
  ChatClientRequestSpec prompt([String? userText]) {
    final spec = ChatClientRequestSpec._(_chatModel, _defaults.copy());
    if (userText != null) {
      if (userText.trim().isEmpty) {
        throw ArgumentError.value(userText, 'userText', 'is blank');
      }
      spec.messages([UserMessage(userText)]);
    }
    return spec;
  }

  @override
  ChatClientRequestSpec promptOf(Prompt prompt) {
    final spec = ChatClientRequestSpec._(_chatModel, _defaults.copy())
      ..messages(prompt.messages);
    if (prompt.options case final options?) {
      spec.options(options);
    }
    return spec;
  }

  @override
  ChatClientBuilder mutate() =>
      ChatClientBuilder(_chatModel).._defaults = _defaults.copy();
}

ChatOptions _merged(ChatOptions? base, ChatOptions over) =>
    base == null ? over : base.mergedWith(over);

/// The text of a resource, read once by every copy of the state that
/// holds it (read again by the next request when reading failed).
final class _ResourceText {
  _ResourceText(this.resource, this.encoding);

  final Resource resource;
  final Encoding encoding;
  String? text;
  Future<void>? _reading;

  Future<void> read() => _reading ??= resource
      .readAsString(encoding: encoding)
      .then(
        (read) => text = read,
        onError: (Object error, StackTrace stackTrace) {
          _reading = null;
          Error.throwWithStackTrace(error, stackTrace);
        },
      );
}

/// What a request (or a client's defaults) says so far.
final class _RequestState {
  String? systemText;
  _ResourceText? systemResource;
  Map<String, Object?> systemParams = {};
  Map<String, Object?> systemMetadata = {};
  String? userText;
  _ResourceText? userResource;
  Map<String, Object?> userParams = {};
  List<Media> userMedia = [];
  Map<String, Object?> userMetadata = {};
  final List<Message> messages = [];
  final List<Advisor> advisors = [];
  final Map<String, Object?> advisorParams = {};
  ChatOptions? options;
  final List<ToolCallback> tools = [];
  // Resolved when each request runs: the MCP clients' tools.
  final List<AsyncToolCallbackProvider> toolProviders = [];
  final Map<String, Object?> toolContext = {};
  TemplateRenderer renderer = const StTemplateRenderer();
  ToolCallingAdvisor? toolCallingAdvisor = const ToolCallingAdvisor();
  ObjectMapper? mapper;
  ObservationRegistry observationRegistry = ObservationRegistry.noop;
  ChatClientObservationConvention clientConvention =
      const DefaultChatClientObservationConvention();
  AdvisorObservationConvention advisorConvention =
      const DefaultAdvisorObservationConvention();

  // Spring AI's PromptSystemSpec and PromptUserSpec: text replaced when
  // given, the rest added to what is there.
  void system(
    String text,
    Map<String, Object?> params,
    Map<String, Object?> metadata,
  ) {
    if (text.trim().isNotEmpty) {
      systemText = text;
      systemResource = null;
    }
    systemParams.addAll(params);
    systemMetadata.addAll(metadata);
  }

  void systemFrom(
    Resource text,
    Encoding encoding,
    Map<String, Object?> params,
    Map<String, Object?> metadata,
  ) {
    systemResource = _ResourceText(text, encoding);
    systemText = null;
    systemParams.addAll(params);
    systemMetadata.addAll(metadata);
  }

  void user(
    String text,
    Map<String, Object?> params,
    List<Media> media,
    Map<String, Object?> metadata,
  ) {
    if (text.trim().isNotEmpty) {
      userText = text;
      userResource = null;
    }
    userParams.addAll(params);
    userMedia.addAll(media);
    userMetadata.addAll(metadata);
  }

  void userFrom(
    Resource text,
    Encoding encoding,
    Map<String, Object?> params,
    List<Media> media,
    Map<String, Object?> metadata,
  ) {
    userResource = _ResourceText(text, encoding);
    userText = null;
    userParams.addAll(params);
    userMedia.addAll(media);
    userMetadata.addAll(metadata);
  }

  /// Whether a text of a resource is still to be read.
  bool get hasUnreadResources =>
      (systemResource != null && systemResource!.text == null) ||
      (userResource != null && userResource!.text == null);

  /// Reads the texts of the resources, or `null` when there is nothing to
  /// read.
  Future<void>? readResources() => hasUnreadResources
      ? Future.wait([?systemResource?.read(), ?userResource?.read()])
      : null;

  /// Whether a run waits for something first: a text of a resource, or
  /// the tools of [toolProviders].
  bool get needsPreparing => hasUnreadResources || toolProviders.isNotEmpty;

  /// Reads the texts of the resources and resolves the tools of
  /// [toolProviders] for this run (the tools, in order), or `null` when
  /// there is nothing to wait for.
  Future<List<ToolCallback>>? prepare() {
    final reading = readResources();
    if (reading == null && toolProviders.isEmpty) {
      return null;
    }
    return Future.wait([
      ?reading?.then((_) => const <ToolCallback>[]),
      for (final provider in toolProviders) provider.resolveToolCallbacks(),
    ]).then((results) => [for (final result in results) ...result]);
  }

  /// Adds the tools of [objects]: an [AsyncToolCallbackProvider] kept, to
  /// be resolved for each run, any other turned into its tools now.
  void addToolsOf(List<Object> objects) {
    toolProviders.addAll(objects.whereType<AsyncToolCallbackProvider>());
    addTools(
      ToolCallbacks.from([
        for (final object in objects)
          if (object is! AsyncToolCallbackProvider) object,
      ]),
    );
  }

  void advise(List<Advisor> more, Map<String, Object?> params) {
    advisors.addAll(more);
    advisorParams.addAll(params);
  }

  void addTools(List<ToolCallback> more) {
    final names = {for (final tool in tools) tool.definition.name};
    for (final tool in more) {
      if (!names.add(tool.definition.name)) {
        throw StateError(
          'Two tools are named "${tool.definition.name}": a request\'s tools '
          "and the client's default tools need unique names",
        );
      }
      tools.add(tool);
    }
  }

  _RequestState copy() => _RequestState()
    ..systemText = systemText
    ..systemResource = systemResource
    ..systemParams = {...systemParams}
    ..systemMetadata = {...systemMetadata}
    ..userText = userText
    ..userResource = userResource
    ..userParams = {...userParams}
    ..userMedia = [...userMedia]
    ..userMetadata = {...userMetadata}
    ..messages.addAll(messages)
    ..advisors.addAll(advisors)
    ..advisorParams.addAll(advisorParams)
    ..options = options
    ..tools.addAll(tools)
    ..toolProviders.addAll(toolProviders)
    ..toolContext.addAll(toolContext)
    ..renderer = renderer
    ..toolCallingAdvisor = toolCallingAdvisor
    ..mapper = mapper
    ..observationRegistry = observationRegistry
    ..clientConvention = clientConvention
    ..advisorConvention = advisorConvention;

  /// The advisors of the call: the request's, and the tool loop when none
  /// of them runs one and the call does not turn it off (its own history
  /// off when a [MemoryAdvisor] runs inside it, keeping every round).
  /// Two `ToolAdvisor`s are a `StateError`.
  ///
  /// Spring AI (Java): `autoRegisterToolCallingAdvisor` and
  /// `validateSingleToolAdvisor`.
  List<Advisor> chainAdvisors() {
    final all = [...advisors];
    if (toolCallingAdvisor case final loop?
        when advisors.whereType<ToolAdvisor>().isEmpty &&
            advisorParams[AdvisorParams.toolCallingAdvisorAutoRegister] !=
                false) {
      final memoryInside = advisors.any(
        (advisor) => advisor is MemoryAdvisor && advisor.order > loop.order,
      );
      all.add(loop.withConversationHistory(enabled: !memoryInside));
    }
    final toolAdvisors = all.whereType<ToolAdvisor>().toList();
    if (toolAdvisors.length > 1) {
      final names = [
        for (final advisor in toolAdvisors)
          '${advisor.name} (order=${advisor.order})',
      ].join(', ');
      throw StateError(
        'At most one ToolAdvisor is allowed in the advisor chain, but found '
        '${toolAdvisors.length}: [$names]',
      );
    }
    return all;
  }

  String _render(String text, Map<String, Object?> params) =>
      params.isEmpty ? text : renderer.render(text, params);

  /// The request for the advisors: the system text, the messages, the user
  /// text with its files, and the options with the tools ([resolvedTools]
  /// after the others: those of the providers resolved for this run; two
  /// tools of one name are a `StateError`).
  ChatClientRequest request(
    ChatModel chatModel, [
    List<ToolCallback> resolvedTools = const [],
  ]) {
    final systemSource = systemResource?.text ?? systemText;
    final userSource = userResource?.text ?? userText;
    final system = systemSource == null
        ? ''
        : _render(systemSource, systemParams);
    final user = userSource == null ? '' : _render(userSource, userParams);
    final allTools = resolvedTools.isEmpty
        ? tools
        : (_RequestState()
                ..addTools(tools)
                ..addTools(resolvedTools))
              .tools;
    final options = (this.options ?? const ChatOptions()).mergedWith(
      ChatOptions(
        toolCallbacks: List.unmodifiable(allTools),
        toolContext: Map.unmodifiable(toolContext),
      ),
    );
    return ChatClientRequest(
      Prompt([
        if (system.isNotEmpty) SystemMessage(system, metadata: systemMetadata),
        ...messages,
        if (user.isNotEmpty || userMedia.isNotEmpty)
          UserMessage(user, media: userMedia, metadata: userMetadata),
      ], options: options),
      context: advisorParams,
    );
  }
}
