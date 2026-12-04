import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ByteArrayResource, Resource, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/template_renderer.dart';

/// A template that renders to text.
///
/// Spring AI (Java): `PromptTemplateStringActions` (`render()`,
/// `render(Map)`).
abstract interface class PromptTemplateStringActions {
  /// The text with its variables filled by [values].
  String render([Map<String, Object?> values = const {}]);
}

/// A template that renders to a prompt.
///
/// Spring AI (Java): `PromptTemplateActions` (`create()`,
/// `create(ChatOptions)`, `create(Map)`, `create(Map, ChatOptions)`).
abstract interface class PromptTemplateActions
    implements PromptTemplateStringActions {
  /// The prompt of the rendered text, with [options].
  Prompt create([Map<String, Object?> values = const {}, ChatOptions? options]);
}

/// A template that renders to one message.
///
/// Spring AI (Java): `PromptTemplateMessageActions` (`createMessage()`,
/// `createMessage(List<Media>)`, `createMessage(Map)`).
abstract interface class PromptTemplateMessageActions {
  /// The message of the rendered text, followed by [media].
  Message createMessage([
    Map<String, Object?> values = const {},
    List<Media> media = const [],
  ]);
}

/// A template that renders to several messages.
///
/// Spring AI (Java): `PromptTemplateChatActions` (`createMessages()`,
/// `createMessages(Map)`).
abstract interface class PromptTemplateChatActions {
  /// The messages of the rendered templates, in order.
  List<Message> createMessages([Map<String, Object?> values = const {}]);
}

/// A text with `{name}` placeholders that becomes a message or a prompt.
///
/// ```dart
/// const template = PromptTemplate('Five books about {topic}, {style}.');
/// final Prompt prompt = template.create({
///   'topic': 'space',
///   'style': 'short',
/// });
/// ```
///
/// A template is often a resource: `@Value('classpath:prompts/books.st')`
/// in Spring, `@Value('resources:prompts/books.st') Resource` here, read
/// with [fromResource] (a resource is read asynchronously).
///
/// A value that is a `Resource` is rendered as its text: the resource is
/// read synchronously (a file, an embedded resource, bytes), an empty
/// text when it does not exist, `[Unable to render resource: <its
/// description>]` when reading fails. A resource that cannot be read
/// synchronously (a URL, a Flutter asset) is a `StateError`: read its
/// text and give the text.
///
/// Spring AI (Java): `PromptTemplate` (`PromptTemplate(Resource)`,
/// `render`, `createMessage`, `create`, `mutate()`; `add(name, value)`
/// has no counterpart, a template being immutable: [copyWith]).
class PromptTemplate
    implements PromptTemplateActions, PromptTemplateMessageActions {
  /// The template [template] with default [variables], rendered by
  /// [renderer].
  const PromptTemplate(
    this.template, {
    this.variables = const {},
    this.renderer = const StTemplateRenderer(),
  });

  /// The template that is the text of [resource] (decoded with
  /// [encoding]), with default [variables], rendered by [renderer]. An
  /// empty text is an [ArgumentError].
  ///
  /// Spring AI (Java): `new PromptTemplate(Resource)`,
  /// `PromptTemplate.builder().resource(Resource)`.
  static Future<PromptTemplate> fromResource(
    Resource resource, {
    Map<String, Object?> variables = const {},
    TemplateRenderer renderer = const StTemplateRenderer(),
    Encoding encoding = utf8,
  }) async => PromptTemplate(
    await readTemplate(resource, encoding),
    variables: variables,
    renderer: renderer,
  );

  /// The text of [resource] as a template: an empty text is an
  /// [ArgumentError].
  static Future<String> readTemplate(
    Resource resource, [
    Encoding encoding = utf8,
  ]) async {
    final text = await resource.readAsString(encoding: encoding);
    if (text.trim().isEmpty) {
      throw ArgumentError.value(
        resource.description,
        'resource',
        'template cannot be null or empty',
      );
    }
    return text;
  }

  static const _log = SpringLog('spring.ai.chat.prompt');

  /// The text with its placeholders.
  final String template;

  /// The values used when a call gives none for a variable.
  final Map<String, Object?> variables;

  /// What fills the placeholders.
  final TemplateRenderer renderer;

  /// The text with the placeholders filled by [values] (over the default
  /// [variables]); a `Resource` value is its text.
  @override
  String render([Map<String, Object?> values = const {}]) => renderer.render(
    template,
    {
      for (final MapEntry(:key, :value) in {...variables, ...values}.entries)
        key: value is Resource ? _renderResource(key, value) : value,
    },
  );

  /// A user message of the rendered text, followed by [media].
  @override
  Message createMessage([
    Map<String, Object?> values = const {},
    List<Media> media = const [],
  ]) => UserMessage(render(values), media: media);

  /// A prompt of [createMessage], with [options].
  @override
  Prompt create([
    Map<String, Object?> values = const {},
    ChatOptions? options,
  ]) => Prompt([createMessage(values)], options: options);

  /// This template with another [template], [variables] or [renderer].
  ///
  /// Spring AI (Java): `mutate()`.
  PromptTemplate copyWith({
    String? template,
    Map<String, Object?>? variables,
    TemplateRenderer? renderer,
  }) => PromptTemplate(
    template ?? this.template,
    variables: variables ?? this.variables,
    renderer: renderer ?? this.renderer,
  );

  static String _renderResource(String name, Resource resource) {
    if (resource is ByteArrayResource) {
      return utf8.decode(resource.readAsBytesSync());
    }
    if (!resource.exists()) {
      return '';
    }
    if (!resource.supportsSyncRead) {
      throw StateError(
        "The variable '$name' is ${resource.description}, which cannot be "
        'read synchronously: read its text and give the text',
      );
    }
    try {
      return resource.readAsStringSync();
    } on Exception catch (error) {
      _log.warning(
        'Failed to render resource: ${resource.description}',
        error: error,
      );
      return '[Unable to render resource: ${resource.description}]';
    }
  }
}

/// A [PromptTemplate] whose message is a system message (its media left
/// out).
///
/// Spring AI (Java): `SystemPromptTemplate`.
class SystemPromptTemplate extends PromptTemplate {
  /// The template [template].
  const SystemPromptTemplate(
    super.template, {
    super.variables,
    super.renderer,
  });

  /// The template that is the text of [resource], as
  /// [PromptTemplate.fromResource].
  ///
  /// Spring AI (Java): `new SystemPromptTemplate(Resource)`.
  static Future<SystemPromptTemplate> fromResource(
    Resource resource, {
    Map<String, Object?> variables = const {},
    TemplateRenderer renderer = const StTemplateRenderer(),
    Encoding encoding = utf8,
  }) async => SystemPromptTemplate(
    await PromptTemplate.readTemplate(resource, encoding),
    variables: variables,
    renderer: renderer,
  );

  @override
  Message createMessage([
    Map<String, Object?> values = const {},
    List<Media> media = const [],
  ]) => SystemMessage(render(values));

  @override
  SystemPromptTemplate copyWith({
    String? template,
    Map<String, Object?>? variables,
    TemplateRenderer? renderer,
  }) => SystemPromptTemplate(
    template ?? this.template,
    variables: variables ?? this.variables,
    renderer: renderer ?? this.renderer,
  );
}

/// A [PromptTemplate] whose message is the model's: an example answer, a
/// turn of a conversation written by the application.
///
/// Spring AI (Java): `AssistantPromptTemplate`.
class AssistantPromptTemplate extends PromptTemplate {
  /// The template [template].
  const AssistantPromptTemplate(
    super.template, {
    super.variables,
    super.renderer,
  });

  /// The template that is the text of [resource], as
  /// [PromptTemplate.fromResource].
  ///
  /// Spring AI (Java): `new AssistantPromptTemplate(Resource)`.
  static Future<AssistantPromptTemplate> fromResource(
    Resource resource, {
    Map<String, Object?> variables = const {},
    TemplateRenderer renderer = const StTemplateRenderer(),
    Encoding encoding = utf8,
  }) async => AssistantPromptTemplate(
    await PromptTemplate.readTemplate(resource, encoding),
    variables: variables,
    renderer: renderer,
  );

  /// An assistant message of the rendered text, followed by [media].
  @override
  Message createMessage([
    Map<String, Object?> values = const {},
    List<Media> media = const [],
  ]) => AssistantMessage([
    TextPart(render(values)),
    for (final file in media) MediaPart(file),
  ]);

  @override
  AssistantPromptTemplate copyWith({
    String? template,
    Map<String, Object?>? variables,
    TemplateRenderer? renderer,
  }) => AssistantPromptTemplate(
    template ?? this.template,
    variables: variables ?? this.variables,
    renderer: renderer ?? this.renderer,
  );
}

/// Templates that make the messages of one prompt, in order: a system
/// template, a user template, an example answer.
///
/// ```dart
/// final chat = ChatPromptTemplate([
///   const SystemPromptTemplate('You recommend {genre} books.'),
///   const PromptTemplate('Something for a {mood} evening'),
/// ]);
/// final Prompt prompt = chat.create({
///   'genre': 'science fiction',
///   'mood': 'calm',
/// });
/// ```
///
/// Spring AI (Java): `ChatPromptTemplate`.
class ChatPromptTemplate
    implements PromptTemplateActions, PromptTemplateChatActions {
  /// The prompt of [templates].
  ChatPromptTemplate(List<PromptTemplate> templates)
    : templates = List.unmodifiable(templates);

  /// The templates, one per message.
  final List<PromptTemplate> templates;

  /// Every template rendered with [values], joined without separators.
  @override
  String render([Map<String, Object?> values = const {}]) => [
    for (final template in templates) template.render(values),
  ].join();

  @override
  List<Message> createMessages([Map<String, Object?> values = const {}]) => [
    for (final template in templates) template.createMessage(values),
  ];

  /// The prompt of [createMessages], with [options].
  @override
  Prompt create([
    Map<String, Object?> values = const {},
    ChatOptions? options,
  ]) => Prompt(createMessages(values), options: options);
}
