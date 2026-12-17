import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:a2ui_agent/a2ui_agent.dart' as agent;
import 'package:a2ui_core/a2ui_core.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/a2ui/a2ui_catalog_schema.dart';
import 'package:spring_boot_starter_ai/src/a2ui_protocol/a2ui_messages.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/local/local_chat_model.dart'
    show ModelCapabilities;
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/session/session_service.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show EventStream;

/// The A2UI agent of a server: a conversation with a model that answers
/// with the [catalog]'s surfaces, for a client elsewhere that draws them
/// (a Flutter app's `A2uiConversation.remote`, or any A2UI renderer).
///
/// Each [reply] takes the client's turn (an [A2uiClientMessage]: the
/// user's text, or the renderer's action, errors or function call, with
/// the data model of its surfaces and the catalogs it draws), sends it to
/// [chat] with the history and a system text of the agent's own
/// ([instructions], the catalogs' prompt, then [dataModelInstructions]),
/// and streams the reply back as [A2uiAgentEvent]s: the model's text as it
/// comes, and each A2UI message for the client's renderer once A2UI's
/// state accepted it. A message after which a surface would draw a media
/// URL of an origin `spring.ai.a2ui.media.allowed-origins` does not allow,
/// or hold a URL a catalog marks (`"x-a2ui-url"`) of an origin the media
/// or the link origins (`spring.ai.a2ui.links.allowed-origins`) do not
/// allow ([A2uiCatalogSchema.disallowedUrls], its components' properties
/// as resolved, data bindings too) never reaches the client: the surface is
/// held back from then on, and sent again whole (deleted, then created as
/// it stands) once the model has corrected it. At the reply's end the
/// surfaces it touched are checked against the catalog
/// ([A2uiCatalogSchema.validate]: each component's data against its
/// class's constraints, each media URL), and what fails goes back to the
/// model in a turn of its own (at most [maxErrorTurns] in a row), its
/// corrections streamed in the same reply; a surface still held back
/// then is never sent.
///
/// The agent imposes no endpoint, path or security: an application's
/// controller calls [reply] and streams its events as server-sent events.
/// The agent issues each conversation's id itself (128 random bits, in
/// the first event of a new conversation's first reply), and continues
/// only a conversation it issued: a client's turn without an id starts a
/// new one, and an id it did not issue is refused. Each conversation has
/// the owner its first turn gave [reply] (the authenticated user's name),
/// and is continued for that owner alone: another owner's turn is refused
/// exactly as an unknown id is, so a client learns nothing of another's
/// conversations.
///
/// ```dart
/// // Declarative: the starter's a2uiAgent bean behind a controller, each
/// // conversation the authenticated user's.
/// @RestController()
/// @RequestMapping('/assistant')
/// class AssistantController {
///   AssistantController(this._agent);
///
///   final A2uiAgent _agent;
///
///   @PostMapping()
///   EventStream<A2uiAgentEvent> reply(
///     @RequestBody() A2uiClientMessage message,
///     Authentication authentication,
///   ) => _agent.reply(message, owner: authentication.name);
/// }
///
/// // Programmatic: an agent of a catalog, its history in a session.
/// A2uiAgent weatherAgent(
///   ChatModel model,
///   A2uiCatalogSchema catalog,
///   SessionService sessions,
/// ) => A2uiAgent(ChatClient.create(model), catalog, sessions: sessions);
/// ```
///
/// The history of each conversation is kept in [sessions] when given (a
/// Spring AI `SessionService`, which a stateless server such as an Edge
/// Function needs), its session made by the first turn with the owner as
/// its `SessionAttributes.principalName`; else in memory: the
/// [maxConversations] conversations used last, each its last
/// [maxConversationTurns] turns. A turn is kept once the model
/// replied: the client's message and the reply together. The surfaces'
/// data model goes with the latest message only, not into the history.
/// Each turn rebuilds the surfaces of the conversation from its history,
/// so a later turn may update a surface of an earlier one.
///
/// No error of the server reaches the client: a store or a provider that
/// fails is a [A2uiAgentEventKind.failure] event of a fixed text
/// ([conversationFailed], [modelFailed], [replyNotKept]) and an `errorId`,
/// under which the error is logged (`spring_boot_starter_ai.a2ui`).
///
/// What a client sends is untrusted. A message over [maxMessageBytes]
/// (`spring.ai.a2ui.max-message-size`: its text, data model and messages
/// together) is refused (a [A2uiAgentEventKind.failure] event, the model
/// not asked), and so is one whose messages are not all A2UI messages;
/// the data model of a surface the agent did not create with
/// `sendDataModel` is not passed on. A client that names a catalog the
/// agent does not have is refused; a catalog sent inline goes into the
/// model's system prompt, so it is refused unless [clientCatalogs]
/// (`spring.ai.a2ui.client-catalogs.enabled`), and then when its JSON is
/// over [clientCatalogMaxBytes], or the JSON of all of them over
/// [clientCatalogMaxTotalBytes]. The model is sent the last
/// [maxHistoryTurns] turns of the history
/// (`spring.ai.a2ui.max-history-turns`), however many the history keeps.
///
/// More: the README's "A2UI".
final class A2uiAgent {
  /// The agent of [chat] in [catalog]'s components.
  ///
  /// - [instructions]: how the model is told to answer, before the
  ///   catalogs' prompt; [defaultInstructions] by default. Whatever they
  ///   say, [dataModelInstructions] follow the prompt.
  /// - [format]: the format the model writes its surfaces in. By default
  ///   A2UI's compact Express when [capabilities] give a `contextWindow`
  ///   under [smallWindow] tokens, and [defaultFormat] otherwise.
  /// - [components]: the names of the components the model may use, of
  ///   the basic catalog and the application's; every one by default.
  /// - [catalogs]: other parties' catalogs the agent knows beside the
  ///   catalog's own (`spring.ai.a2ui.catalogs`).
  /// - [sessions]: where the history is kept; in memory without it.
  /// - [maxErrorTurns]: the most error turns in a row, 2 by default.
  /// - [clientCatalogs], [clientCatalogMaxBytes],
  ///   [clientCatalogMaxTotalBytes]: whether a client's inline catalogs are
  ///   taken, the largest one, and the most of all of a message together.
  /// - [maxMessageBytes]: the largest client message, 64KB by default.
  /// - [maxHistoryTurns]: how many turns of the history the model is
  ///   sent, the last ones; 10 by default.
  /// - [maxConversations]: how many conversations the memory keeps,
  ///   without [sessions]; the one used longest ago goes first.
  /// - [maxConversationTurns]: how many turns of a conversation the memory
  ///   keeps, without [sessions]; the oldest goes first, and the surfaces
  ///   made in it are forgotten.
  ///
  /// A limit that is not positive throws an `ArgumentError`.
  A2uiAgent(
    this.chat,
    this.catalog, {
    this.instructions = defaultInstructions,
    agent.InferenceFormatFactory? format,
    ModelCapabilities? capabilities,
    Set<String>? components,
    List<CatalogApi> catalogs = const [],
    this.sessions,
    this.maxErrorTurns = 2,
    this.clientCatalogs = false,
    this.clientCatalogMaxBytes = 32 * 1024,
    this.clientCatalogMaxTotalBytes = 64 * 1024,
    this.maxMessageBytes = 64 * 1024,
    this.maxHistoryTurns = 10,
    this.maxConversations = 1000,
    this.maxConversationTurns = 20,
  }) : _format =
           format ??
           switch (capabilities?.contextWindow) {
             final window? when window < smallWindow =>
               const agent.ExpressFormatFactory(),
             _ => defaultFormat,
           },
       _registered = [
         ...catalogsOf(catalog, components: components),
         for (final other in catalogs) agent.CatalogConfig(other),
       ] {
    for (final (value, name) in [
      (clientCatalogMaxBytes, 'clientCatalogMaxBytes'),
      (clientCatalogMaxTotalBytes, 'clientCatalogMaxTotalBytes'),
      (maxMessageBytes, 'maxMessageBytes'),
      (maxHistoryTurns, 'maxHistoryTurns'),
      (maxConversations, 'maxConversations'),
      (maxConversationTurns, 'maxConversationTurns'),
    ]) {
      if (value < 1) {
        throw ArgumentError.value(value, name, 'must be positive');
      }
    }
  }

  /// The default [instructions]: answer in a sentence or two, and show
  /// forms, choices, lists and cards as surfaces of the catalog; a new
  /// `surfaceId` for each new surface; a user turn of JSON whose `a2ui`
  /// holds the renderer's messages is an action or an error; an action is
  /// answered by updating its surface or with a new one, and an error by
  /// correcting its surface under the same `surfaceId`.
  ///
  /// Instructions of your own add to these:
  ///
  /// ```dart
  /// const weatherInstructions =
  ///     '''
  /// ${A2uiAgent.defaultInstructions}
  /// You answer questions about the weather.
  /// ''';
  /// ```
  static const defaultInstructions = '''
You are the assistant of an app that renders A2UI. Answer in a sentence or
two, and show forms, choices, lists and cards as A2UI surfaces of the app's
catalog.
- Give each new surface a new surfaceId.
- When the user acts on a surface, the next user turn is JSON whose "a2ui"
  holds the renderer's messages: an action with its name and context, or an
  error the renderer met. Answer an action by updating its surface or with a
  new one.
- Answer an error by correcting the surface it names, under the same
  surfaceId: send updateComponents for that surfaceId with the corrected
  components, or send the whole surface again, which replaces it. Do not
  give the corrected surface a new surfaceId.
''';

  /// What follows the catalogs' prompt whatever the [instructions] say,
  /// since neither format's prompt teaches it: `sendDataModel` on a
  /// surface with inputs, in both notations (`"sendDataModel": true` in
  /// A2UI's JSON, `surface("id", sendDataModel=true)` in Express), and
  /// where the user's values come back (the turn's
  /// `metadata.a2uiRendererDataModel`), as A2UI's specification has the
  /// renderer send them.
  static const dataModelInstructions = r'''
## The data model of a surface

- Set sendDataModel to true on a surface with inputs (text fields, choices,
  sliders), so the user's values come back to you: "sendDataModel": true in
  the createSurface of A2UI's JSON, surface("id", sendDataModel=true) in the
  compact format.
- Bind each input to a path of the surface's data model ({"@path": "/form/city"}
  in A2UI's JSON, $/form/city in the compact format), and give it a first
  value there.
- The renderer then sends the data model of those surfaces with each user
  turn, after the user's text or in the JSON of an action, as
  {"metadata": {"a2uiRendererDataModel": {"version": "1.0", "surfaces":
  {"<surfaceId>": {...}}}}}. Read the user's values there; an action's
  context may also carry them, by the same paths.
''';

  /// The format of an agent whose model's window is not small: A2UI's
  /// JSON, written in the reply (`DirectJsonFormatFactory`), its `text`
  /// and `label` values drawn as they stream.
  static const agent.InferenceFormatFactory defaultFormat =
      agent.DirectJsonFormatFactory(progressiveKeys: {'text', 'label'});

  /// The context window, in tokens, under which an agent's format is
  /// Express, unless the constructor's `format` says otherwise.
  static const smallWindow = 32000;

  /// The text of the [A2uiAgentEventKind.failure] event of a turn in a
  /// conversation the agent did not issue, or issued to another owner.
  static const unknownConversation =
      'The conversation is unknown: start a new one without a '
      'conversationId.';

  /// The text of the [A2uiAgentEventKind.failure] event of a turn whose
  /// conversation could not be read or made (its [sessions] failed). The
  /// event's `errorId` names the error in the server's log.
  static const conversationFailed = 'The conversation could not be continued.';

  /// The text of the [A2uiAgentEventKind.failure] event of a turn whose
  /// request to the model failed (the provider's error, a timeout). The
  /// event's `errorId` names the error in the server's log.
  static const modelFailed = 'The model could not answer.';

  /// The text of the [A2uiAgentEventKind.failure] event of a reply that
  /// was sent but could not be kept in the conversation's history, so the
  /// model will not see it again. The event's `errorId` names the error
  /// in the server's log.
  static const replyNotKept =
      'The reply was sent, but the conversation could not keep it.';

  static const _log = SpringLog('spring_boot_starter_ai.a2ui');

  static final String _version = A2uiProtocolVersion.v1_0.jsonValue;

  static final _random = Random.secure();

  // How many times a turn is appended to a session other writers append
  // to meanwhile.
  static const _appendAttempts = 3;

  /// The client each turn's request goes to. Its advisors, options and
  /// retries apply; the system text is the agent's own, which replaces the
  /// client's `defaultSystem`.
  final ChatClient chat;

  /// The catalog of the model's surfaces.
  final A2uiCatalogSchema catalog;

  /// How the model is told to answer: the system text before the
  /// catalogs' prompt.
  final String instructions;

  /// Where the history is kept: a Spring AI [SessionService], a session
  /// per conversation. `null` for memory.
  final SessionService? sessions;

  /// The most error turns in a row: turns that send the model the errors
  /// its reply met, for it to correct its surfaces. Past it, errors are
  /// still streamed as [A2uiAgentEventKind.error] events, and not sent.
  final int maxErrorTurns;

  /// Whether a client's inline catalogs are taken
  /// (`spring.ai.a2ui.client-catalogs.enabled`). `false` by default.
  final bool clientCatalogs;

  /// The largest inline catalog of a client, its JSON in UTF-8 bytes
  /// (`spring.ai.a2ui.client-catalogs.max-size`).
  final int clientCatalogMaxBytes;

  /// The most UTF-8 bytes of the JSON of all the inline catalogs of one
  /// client message together
  /// (`spring.ai.a2ui.client-catalogs.max-total-size`): all of them go
  /// into the system prompt of each turn.
  final int clientCatalogMaxTotalBytes;

  /// The largest client message: the UTF-8 bytes of its text and of the
  /// JSON of its data model and its messages, together
  /// (`spring.ai.a2ui.max-message-size`).
  final int maxMessageBytes;

  /// How many turns of the history the model is sent, the last ones
  /// (`spring.ai.a2ui.max-history-turns`). The surfaces are rebuilt from
  /// all the turns the history keeps: all of them in [sessions], the last
  /// [maxConversationTurns] in memory.
  final int maxHistoryTurns;

  /// How many conversations the memory keeps, without [sessions]
  /// (`spring.ai.a2ui.memory.max-conversations`).
  final int maxConversations;

  /// How many turns of a conversation the memory keeps, the last ones,
  /// without [sessions] (`spring.ai.a2ui.memory.max-turns`).
  final int maxConversationTurns;

  final agent.InferenceFormatFactory _format;
  final List<agent.CatalogConfig> _registered;
  final _memory = <String, _Conversation>{};

  /// The catalogs the model is told of, and its replies are checked
  /// against, of [catalog]: the application's, pruned to [components];
  /// the basic one pruned to [components] and without its media unless
  /// the catalog allows an origin, left out with none of its components
  /// kept (its functions and guidance would mislead a model that may use
  /// none of its components). The basic catalog's guidance keeps only the
  /// paragraphs and examples that name none of the components left out.
  static List<agent.CatalogConfig> catalogsOf(
    A2uiCatalogSchema catalog, {
    Set<String>? components,
  }) {
    final media = catalog.allowedMediaOrigins.isNotEmpty;
    final basic = {
      for (final name in catalog.basic.components.keys)
        if ((components?.contains(name) ?? true) &&
            (media || !A2uiCatalogSchema.mediaComponents.contains(name)))
          name,
    };
    return [
      if (basic.isNotEmpty)
        agent.CatalogConfig(
          catalog.basic,
          transformers: [
            if (basic.length < catalog.basic.components.length)
              _CatalogPruning(basic),
          ],
        ),
      agent.CatalogConfig(
        catalog.implementation,
        transformers: [
          if (components != null) _CatalogPruning(components),
        ],
      ),
    ];
  }

  /// The reply to [message] in its conversation, of [owner]: its events,
  /// as they come (see [A2uiAgent]). A message without a
  /// `conversationId` starts a new conversation of [owner], whose id is
  /// the first event ([A2uiAgentEventKind.conversation]); one with an id
  /// the agent did not issue, or issued to another owner, is refused with
  /// [unknownConversation]. Give the authenticated user's name as
  /// [owner]; `null` for an application without users. The stream never
  /// fails: a refused message, a failed request, an empty reply or a
  /// history that could not be kept is a [A2uiAgentEventKind.failure]
  /// event.
  EventStream<A2uiAgentEvent> reply(
    A2uiClientMessage message, {
    String? owner,
  }) => EventStream.of(_reply(message, owner));

  Stream<A2uiAgentEvent> _reply(
    A2uiClientMessage message,
    String? owner,
  ) async* {
    final List<CatalogApi> active;
    final List<RendererToAgentMessage> messages;
    try {
      _checkSize(message);
      active = _activeCatalogs(message.capabilities);
      messages = _clientMessages(message);
    } on _Refusal catch (refusal) {
      yield _event(A2uiAgentEventKind.failure, refusal.message);
      return;
    }
    final String conversationId;
    final List<Message> history;
    try {
      if (message.conversationId case final id?) {
        final found = await _history(id, owner);
        if (found == null) {
          yield _event(A2uiAgentEventKind.failure, unknownConversation);
          return;
        }
        conversationId = id;
        history = found;
      } else {
        conversationId = await _start(owner);
        history = [];
        yield A2uiAgentEvent(
          kind: A2uiAgentEventKind.conversation,
          conversationId: conversationId,
        );
      }
    } on Object catch (error, stackTrace) {
      yield _failure(
        conversationFailed,
        'its history could not be read or made',
        error,
        stackTrace,
      );
      return;
    }
    final processor = agent.A2uiRequestProcessor(
      activeCatalogs: active,
      formatFactory: _format,
    );
    final state = processor.createState();
    final hold = _Hold(state, catalog);
    try {
      _replay(processor, state, history);
      final system =
          '$instructions\n${processor.promptSnippet}\n\n'
          '$dataModelInstructions';
      var (sent, kept) = _userTurn(message.text, messages, message, state);
      var correcting = <String>{};
      for (var errorTurns = 0; ; errorTurns++) {
        final turn = _Turn(processor, state, hold);
        yield* turn.run(chat, system, _window(history), sent);
        if (turn.answer.isNotEmpty) {
          final keptMessages = [
            UserMessage(kept),
            AssistantMessage.text(turn.answer),
          ];
          try {
            await _keep(conversationId, owner, keptMessages);
            history.addAll(keptMessages);
          } on Object catch (error, stackTrace) {
            yield _failure(
              replyNotKept,
              'its history did not keep the reply sent',
              error,
              stackTrace,
            );
            return;
          }
        } else if (turn.complete) {
          yield _event(A2uiAgentEventKind.failure, 'The model gave no reply.');
        }
        if (!turn.complete) {
          return;
        }
        yield* turn.replace(correcting);
        for (final again in hold.release()) {
          yield A2uiAgentEvent(
            kind: A2uiAgentEventKind.message,
            message: again.toJson(),
          );
        }
        final errors = turn.errors(catalog);
        if (errors.isEmpty) {
          return;
        }
        for (final error in errors) {
          yield _event(
            A2uiAgentEventKind.error,
            '${error.code} on "${error.surfaceId}": ${error.message}',
          );
        }
        if (errorTurns >= maxErrorTurns) {
          return;
        }
        final reports = [
          for (final error in errors)
            ErrorMessage(version: _version, error: error),
        ];
        yield _event(
          A2uiAgentEventKind.sent,
          [for (final error in errors) 'error ${error.code}'].join(', '),
        );
        correcting = {
          for (final error in errors)
            if (error.surfaceId case final surfaceId? when surfaceId.isNotEmpty)
              surfaceId,
        };
        (sent, kept) = _userTurn(null, reports, null, state);
      }
    } finally {
      state.dispose();
    }
  }

  // The catalogs of a client of [capabilities]: those of the agent it
  // names (all without capabilities), and its inline ones when taken.
  List<CatalogApi> _activeCatalogs(Map<String, Object?>? capabilities) {
    if (capabilities == null) {
      return agent.resolveCatalogs(_registered, null);
    }
    final A2uiRendererCapabilities parsed;
    try {
      parsed = A2uiRendererCapabilities.fromJson(capabilities);
    } on Object catch (error) {
      throw _Refusal(
        "The client's capabilities are no A2UI renderer capabilities: "
        '${_first(error)}',
      );
    }
    final version = parsed.forVersion(A2uiProtocolVersion.v1_0);
    if (version == null) {
      throw const _Refusal(
        "The client's capabilities declare nothing for A2UI v1.0, the "
        "version of the agent's catalogs.",
      );
    }
    final inline = version.inlineCatalogs;
    if (inline.isNotEmpty) {
      if (!clientCatalogs) {
        throw _Refusal(
          'The client sent ${inline.length} inline catalog'
          '${inline.length == 1 ? '' : 's'}, which this agent does not '
          "take: a catalog goes into the model's system prompt. Turn on "
          'spring.ai.a2ui.client-catalogs.enabled to take them, or add the '
          'catalog to spring.ai.a2ui.catalogs.',
        );
      }
      var total = 0;
      for (final catalog in inline) {
        final size = utf8.encode(jsonEncode(catalog.toJson())).length;
        if (size > clientCatalogMaxBytes) {
          throw _Refusal(
            'The inline catalog ${catalog.id} of the client is $size bytes, '
            'over spring.ai.a2ui.client-catalogs.max-size '
            '($clientCatalogMaxBytes bytes).',
          );
        }
        total += size;
      }
      if (total > clientCatalogMaxTotalBytes) {
        throw _Refusal(
          'The inline catalogs of the client are $total bytes together, '
          'over spring.ai.a2ui.client-catalogs.max-total-size '
          '($clientCatalogMaxTotalBytes bytes).',
        );
      }
    }
    final known = {
      for (final config in _registered) config.catalog.id,
      if (clientCatalogs)
        for (final catalog in inline) catalog.id,
    };
    final unknown = [
      for (final id in version.supportedCatalogIds)
        if (!known.contains(id)) id,
    ];
    if (unknown.isNotEmpty) {
      throw _Refusal(
        'The client draws the catalog${unknown.length == 1 ? '' : 's'} '
        '${unknown.join(', ')}, which this agent does not have (it has '
        '${[for (final config in _registered) config.catalog.id].join(', ')}). '
        'Give the client and the server the same spring.ai.a2ui.catalog-id, '
        'or add the catalog to spring.ai.a2ui.catalogs.',
      );
    }
    try {
      return agent.resolveCatalogs(
        _registered,
        parsed,
        acceptsInlineCatalogs: clientCatalogs,
      );
    } on Object catch (error) {
      throw _Refusal(_first(error));
    }
  }

  // Refuses [message] when its text, data model and messages are over
  // [maxMessageBytes] together.
  void _checkSize(A2uiClientMessage message) {
    var size = 0;
    if (message.text case final text?) {
      size += utf8.encode(text).length;
    }
    if (message.dataModel case final dataModel?) {
      size += utf8.encode(jsonEncode(dataModel)).length;
    }
    if (message.messages.isNotEmpty) {
      size += utf8.encode(jsonEncode(message.messages)).length;
    }
    if (size > maxMessageBytes) {
      throw _Refusal(
        'The client message is $size bytes (its text, data model and '
        'messages), over spring.ai.a2ui.max-message-size '
        '($maxMessageBytes bytes).',
      );
    }
  }

  // The last [maxHistoryTurns] turns of [history], each from its user
  // message on.
  List<Message> _window(List<Message> history) {
    var turns = 0;
    for (var i = history.length - 1; i >= 0; i--) {
      if (history[i] is UserMessage && ++turns == maxHistoryTurns) {
        return history.sublist(i);
      }
    }
    return history;
  }

  // The renderer's messages of [message], each an A2UI message; a turn of
  // neither text nor messages is refused.
  static List<RendererToAgentMessage> _clientMessages(
    A2uiClientMessage message,
  ) {
    if (message.messages.isEmpty &&
        (message.text == null || message.text!.trim().isEmpty)) {
      throw const _Refusal('The client message has no text and no messages.');
    }
    try {
      return [
        for (final json in message.messages)
          RendererToAgentMessage.fromJson(json),
      ];
    } on Object catch (error) {
      throw _Refusal(
        'A message of the client is no A2UI message: ${_first(error)}',
      );
    }
  }

  // The turn the model gets, with the data model of the surfaces the
  // agent created with sendDataModel, and as it is kept: [text], or the
  // JSON of [messages].
  static (String, String) _userTurn(
    String? text,
    List<RendererToAgentMessage> messages,
    A2uiClientMessage? client,
    agent.RendererState state,
  ) {
    final dataModel = switch (client?.dataModel?['surfaces']) {
      final Map<String, Object?> surfaces => {
        for (final MapEntry(key: surfaceId, :value) in surfaces.entries)
          if (state.getSurface(surfaceId)?.sendDataModel ?? false)
            surfaceId: value,
      },
      _ => const <String, Object?>{},
    };
    final metadata = <String, Object?>{
      if (dataModel.isNotEmpty)
        'metadata': {
          'a2uiRendererDataModel': {'version': _version, 'surfaces': dataModel},
        },
    };
    if (messages.isEmpty) {
      return (
        metadata.isEmpty ? text! : '$text\n\n${jsonEncode(metadata)}',
        text!,
      );
    }
    final a2ui = {'a2ui': RendererToAgentMessagePayload(messages).toJson()};
    return (jsonEncode({...a2ui, ...metadata}), jsonEncode(a2ui));
  }

  // The surfaces of [history]'s replies, applied to [state] as the client
  // applied them: a surface sent again whole replaces the one of its id.
  static void _replay(
    agent.A2uiRequestProcessor processor,
    agent.RendererState state,
    List<Message> history,
  ) {
    for (final message in history) {
      if (message is! AssistantMessage) {
        continue;
      }
      for (final part in processor.parser.unwrap(message.text)) {
        if (part is! agent.RawA2uiPart) {
          continue;
        }
        try {
          final messages = processor.parser.compile(part.a2uiRaw);
          final again = [
            for (final message in messages) ...[
              if (message is CreateSurfaceMessage &&
                  state.getSurface(message.surfaceId) != null)
                DeleteSurfaceMessage(
                  version: _version,
                  surfaceId: message.surfaceId,
                ),
              message,
            ],
          ];
          state.transaction(() => state.checkTopology(state.apply(again)));
        } on Object {
          // A block the client refused too: it changed nothing.
        }
      }
    }
  }

  // A new conversation of [owner]: its id, 128 random bits, and its
  // session (the owner its principalName) or its place in the memory.
  Future<String> _start(String? owner) async {
    final id = _hex(16);
    if (sessions case final sessions?) {
      await sessions.create(
        CreateSessionRequest(
          id: id,
          metadata: {SessionAttributes.principalName: ?owner},
        ),
      );
      return id;
    }
    _memory[id] = _Conversation(owner);
    while (_memory.length > maxConversations) {
      _memory.remove(_memory.keys.first);
    }
    return id;
  }

  // The history of the conversation [conversationId] of [owner]: its
  // session's, or the memory's. `null` when there is no such
  // conversation, it has expired, or it is another owner's.
  Future<List<Message>?> _history(String conversationId, String? owner) async {
    if (sessions case final sessions?) {
      final session = await sessions.findById(conversationId);
      if (session == null ||
          SessionAttributes.principalNameOf(session) != owner ||
          (session.expiresAt?.isBefore(DateTime.now()) ?? false)) {
        return null;
      }
      final messages = await sessions.getActiveMessages(conversationId);
      return List.of(messages);
    }
    final kept = _memory[conversationId];
    if (kept == null || kept.owner != owner) {
      return null;
    }
    // The conversation used last goes last, the one used longest ago
    // first.
    _memory
      ..remove(conversationId)
      ..[conversationId] = kept;
    return List.of(kept.messages);
  }

  // Keeps [messages] (the client's message and the reply) in the
  // conversation's history: appended to the session in one append, or to
  // the memory, which then drops the turns before its last
  // [maxConversationTurns].
  Future<void> _keep(
    String conversationId,
    String? owner,
    List<Message> messages,
  ) async {
    if (sessions case final sessions?) {
      final events = [
        for (final message in messages)
          SessionEvent(sessionId: conversationId, message: message),
      ];
      for (var attempt = 1; ; attempt++) {
        final version = await sessions.getEventVersion(conversationId);
        if (await sessions.appendEvents(conversationId, events, version)) {
          return;
        }
        if (attempt == _appendAttempts) {
          throw StateError(
            'the session $conversationId changed $attempt times while it '
            'was appended to',
          );
        }
      }
    }
    final kept = (_memory[conversationId] ??= _Conversation(owner)).messages
      ..addAll(messages);
    var turns = 0;
    for (var i = kept.length - 1; i > 0; i--) {
      if (kept[i] is UserMessage && ++turns == maxConversationTurns) {
        kept.removeRange(0, i);
        return;
      }
    }
  }

  static A2uiAgentEvent _event(A2uiAgentEventKind kind, String text) =>
      A2uiAgentEvent(kind: kind, text: text);

  // The failure event of [error]: the fixed [text] and a new id, the
  // error logged under that id with [what] failed. What the error says (a
  // store's answer, a provider's) stays on the server.
  static A2uiAgentEvent _failure(
    String text,
    String what,
    Object error,
    StackTrace stackTrace,
  ) {
    final errorId = _hex(8);
    _log.error(
      'An A2UI conversation could not be continued: $what (error $errorId)',
      error: error,
      stackTrace: stackTrace,
      fields: {'errorId': errorId},
    );
    return A2uiAgentEvent(
      kind: A2uiAgentEventKind.failure,
      text: text,
      errorId: errorId,
    );
  }

  // [bytes] random bytes, in hex.
  static String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  static String _first(Object error) => switch (error) {
    A2uiError(:final message) => message,
    _ => '$error',
  }.split('\n').first;
}

/// One request to the model and its reply, read as it streams into
/// [state]: its text and messages as events (those the hold lets through),
/// the blocks the state refused, the surfaces it touched.
final class _Turn {
  _Turn(this._processor, this._state, this._hold);

  final agent.A2uiRequestProcessor _processor;
  final agent.RendererState _state;
  final _Hold _hold;
  final _refused = <A2uiRendererError>[];
  final _touched = <String>{};
  final _created = <String>{};
  final _reply = StringBuffer();
  bool complete = false;

  String get answer => '$_reply';

  Stream<A2uiAgentEvent> run(
    ChatClient chat,
    String system,
    List<Message> history,
    String sent,
  ) async* {
    agent.ContinuingResponseStream? stream = _processor.openContinuingStream(
      state: _state,
    );
    try {
      await for (final chunk
          in chat
              .prompt()
              .system(system)
              .messages(history)
              .user(sent)
              .stream()
              .content()) {
        _reply.write(chunk);
        final (next, events) = _read(stream, (s) => s.feed(chunk));
        stream = next;
        yield* Stream.fromIterable(events);
      }
    } on Object catch (error, stackTrace) {
      try {
        stream?.close();
      } on Object {
        // The stream is dropped with the failed turn.
      }
      yield A2uiAgent._failure(
        A2uiAgent.modelFailed,
        'the request to the model failed',
        error,
        stackTrace,
      );
      return;
    }
    complete = true;
    final (_, events) = _read(stream, (s) => s.close());
    yield* Stream.fromIterable(events);
  }

  // The events of what [read] gives of [stream], and the stream to feed
  // next: none once it failed, what the failing chunk made ready applied.
  (agent.ContinuingResponseStream?, List<A2uiAgentEvent>) _read(
    agent.ContinuingResponseStream? stream,
    List<agent.StreamPart> Function(agent.ContinuingResponseStream stream) read,
  ) {
    if (stream == null) {
      return (null, const []);
    }
    final events = <A2uiAgentEvent>[];
    try {
      for (final part in read(stream)) {
        _part(part, events);
      }
      return (stream, events);
    } on Object catch (error) {
      if (error is A2uiError) {
        for (final part in error.partialResults) {
          _part(part, events);
        }
      }
      _refuse(error, '');
      return (null, events);
    }
  }

  void _part(agent.StreamPart part, List<A2uiAgentEvent> events) {
    switch (part) {
      case agent.TextPart(:final text):
        events.add(A2uiAgentEvent(kind: A2uiAgentEventKind.text, text: text));
      case agent.A2uiPart(:final a2ui):
        for (final message in a2ui) {
          if (_surfaceOf(message) case final surfaceId?) {
            _touched.add(surfaceId);
            if (message is CreateSurfaceMessage) {
              _created.add(surfaceId);
            }
          }
          if (_hold.passes(message)) {
            events.add(
              A2uiAgentEvent(
                kind: A2uiAgentEventKind.message,
                message: message.toJson(),
              ),
            );
          }
        }
      case agent.ErrorPart(:final error):
        _refuse(error, error.surfaceId ?? '');
    }
  }

  // The surfaces of [correcting] the reply sent again whole (the state
  // refused it: the surface exists): each deleted and created anew from
  // its block of the reply, the client told so.
  Stream<A2uiAgentEvent> replace(Set<String> correcting) async* {
    if (correcting.isEmpty) {
      return;
    }
    final replaced = <String>{};
    for (final part in _processor.parser.unwrap(answer)) {
      if (part is! agent.RawA2uiPart) {
        continue;
      }
      final List<AgentToRendererMessage> messages;
      try {
        messages = _processor.parser.compile(part.a2uiRaw);
      } on Object {
        continue;
      }
      final index = messages.indexWhere(
        (message) =>
            message is CreateSurfaceMessage &&
            correcting.contains(message.surfaceId) &&
            !_created.contains(message.surfaceId) &&
            !replaced.contains(message.surfaceId),
      );
      if (index < 0) {
        continue;
      }
      final surfaceId = (messages[index] as CreateSurfaceMessage).surfaceId;
      replaced.add(surfaceId);
      final again = [
        DeleteSurfaceMessage(
          version: A2uiProtocolVersion.v1_0.jsonValue,
          surfaceId: surfaceId,
        ),
        ...messages.skip(index),
      ];
      try {
        _state.transaction(() => _state.checkTopology(_state.apply(again)));
      } on Object catch (error) {
        _refuse(error, surfaceId);
        continue;
      }
      _refused.removeWhere((error) => error.surfaceId == surfaceId);
      _touched.add(surfaceId);
      for (final message in again) {
        if (_hold.passes(message)) {
          yield A2uiAgentEvent(
            kind: A2uiAgentEventKind.message,
            message: message.toJson(),
          );
        }
      }
    }
  }

  // What the reply met: the blocks the state refused, then what [catalog]
  // finds on each surface it touched; each once.
  List<A2uiRendererError> errors(A2uiCatalogSchema catalog) {
    final seen = <String>{};
    return [
      for (final error in [
        ..._refused,
        for (final surfaceId in _touched)
          if (_state.getSurface(surfaceId) case final surface?)
            ...catalog.validate(surface),
      ])
        if (seen.add(jsonEncode(error))) error,
    ];
  }

  // A block the state refused.
  void _refuse(Object error, String surfaceId) {
    final failure = error is A2uiError ? error : A2uiError('$error');
    final path = failure is A2uiValidationError ? failure.path : null;
    final pathless =
        failure.code == A2uiRendererError.validationFailedCode &&
        (path == null || path.isEmpty);
    _refused.add(
      A2uiRendererError(
        code: pathless ? 'UNKNOWN_ERROR' : failure.code,
        surfaceId: surfaceId,
        message: failure.message,
        path: pathless ? null : path,
      ),
    );
  }

  static String? _surfaceOf(AgentToRendererMessage message) =>
      switch (message) {
        CreateSurfaceMessage(:final surfaceId) ||
        UpdateComponentsMessage(:final surfaceId) ||
        UpdateDataModelMessage(:final surfaceId) ||
        DeleteSurfaceMessage(:final surfaceId) => surfaceId,
        _ => null,
      };
}

/// The surfaces of a reply held back from the client: those on which,
/// once a message was applied to [_state], the renderer would load a URL
/// the [_catalog] does not allow ([A2uiCatalogSchema.disallowedUrls]).
/// None of their messages reaches the client until the model has
/// corrected them; then each is sent again whole.
final class _Hold {
  _Hold(this._state, this._catalog);

  final agent.RendererState _state;
  final A2uiCatalogSchema _catalog;
  final _held = <String>{};

  /// Whether [message], applied to the state, goes to the client: a
  /// deletion always (a renderer ignores the deletion of a surface it
  /// does not have); else not when its surface is held back, or would now
  /// draw a URL not allowed, which holds it back.
  bool passes(AgentToRendererMessage message) {
    final surfaceId = _Turn._surfaceOf(message);
    if (surfaceId == null) {
      return true;
    }
    if (message is DeleteSurfaceMessage) {
      _held.remove(surfaceId);
      return true;
    }
    if (_held.contains(surfaceId)) {
      return false;
    }
    final surface = _state.getSurface(surfaceId);
    if (surface != null && _catalog.disallowedUrls(surface).isNotEmpty) {
      _held.add(surfaceId);
      return false;
    }
    return true;
  }

  /// The surfaces held back that draw no URL not allowed any more, each
  /// sent again whole: deleted, then created as the state holds it (its
  /// components and data model).
  Iterable<AgentToRendererMessage> release() sync* {
    for (final surfaceId in List.of(_held)) {
      final surface = _state.getSurface(surfaceId);
      if (surface != null && _catalog.disallowedUrls(surface).isNotEmpty) {
        continue;
      }
      _held.remove(surfaceId);
      if (surface == null) {
        continue;
      }
      final data = surface.dataModel.get('/');
      yield DeleteSurfaceMessage(
        version: A2uiAgent._version,
        surfaceId: surfaceId,
      );
      yield CreateSurfaceMessage(
        version: A2uiAgent._version,
        surfaceId: surfaceId,
        catalogId: surface.defaultCatalog?.id,
        sendDataModel: surface.sendDataModel,
        components: [
          for (final component in surface.componentsModel.all)
            component.toJson().cast<String, Object?>(),
        ],
        dataModel: data is Map<String, Object?> && data.isNotEmpty
            ? data
            : null,
        metadata: surface.metadata,
      );
    }
  }
}

/// A conversation kept in memory: its [owner] and its [messages].
final class _Conversation {
  _Conversation(this.owner);

  final String? owner;
  final messages = <Message>[];
}

/// A client message the agent refuses: its [message] is the failure
/// event's text.
final class _Refusal implements Exception {
  const _Refusal(this.message);

  final String message;
}

/// A catalog pruned to [components] (A2UI's `ComponentPruningTransformer`),
/// its instructions to the blocks that name none of the components left
/// out: a paragraph, a list item, an example (its fenced code whole); a
/// heading stays when a block under it does. A2UI's basic catalog says
/// "use Row and Column" and shows forms of `TextField`s: a model that may
/// use neither is not told so.
final class _CatalogPruning extends agent.CatalogTransformer {
  const _CatalogPruning(this.components);

  final Set<String> components;

  @override
  Catalog<C, F> transform<C extends ComponentApi, F extends FunctionApi>(
    Catalog<C, F> catalog,
  ) {
    final pruned = agent.ComponentPruningTransformer(
      components,
    ).transform(catalog);
    final instructions = catalog.instructions;
    final dropped = {
      for (final name in catalog.components.keys)
        if (!pruned.components.containsKey(name)) name,
    };
    if (instructions == null || dropped.isEmpty) {
      return pruned;
    }
    return Catalog<C, F>(
      id: pruned.id,
      components: pruned.components.values.toList(),
      functions: pruned.functions.values.toList(),
      themeSchema: pruned.themeSchema,
      schemaId: pruned.schemaId,
      title: pruned.title,
      description: pruned.description,
      protocolVersion: pruned.protocolVersion,
      instructions: _instructions(instructions, dropped),
      schemaDialect: pruned.schemaDialect,
      definitions: pruned.definitions,
    );
  }

  static String? _instructions(String instructions, Set<String> dropped) {
    final names = RegExp('\\b(${dropped.map(RegExp.escape).join('|')})\\b');
    final blocks = <String>[];
    final block = <String>[];
    var fenced = false;
    for (final line in instructions.split('\n')) {
      if (line.trimLeft().startsWith('```')) {
        fenced = !fenced;
      }
      if (!fenced && line.trim().isEmpty) {
        if (block.isNotEmpty) {
          blocks.add(block.join('\n'));
          block.clear();
        }
        continue;
      }
      block.add(line);
    }
    if (block.isNotEmpty) {
      blocks.add(block.join('\n'));
    }
    final kept = <String>[];
    final headings = <String>[];
    for (final text in blocks) {
      if (_level(text) case final level?) {
        headings
          ..removeWhere((heading) => _level(heading)! >= level)
          ..add(text);
      } else if (!names.hasMatch(text)) {
        kept
          ..addAll(headings)
          ..add(text);
        headings.clear();
      }
    }
    return kept.isEmpty ? null : kept.join('\n\n');
  }

  // The level of a markdown heading (a line of its own), or `null`.
  static int? _level(String block) => switch (RegExp(
    r'^(#+)\s',
  ).firstMatch(block)) {
    final match? when !block.contains('\n') => match[1]!.length,
    _ => null,
  };
}
