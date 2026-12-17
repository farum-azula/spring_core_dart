import 'dart:async';
import 'dart:convert';

import 'package:a2ui_agent/a2ui_agent.dart' as agent;
import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart' show ComponentImplementation;
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:spring_boot_starter_ai/a2ui.dart'
    show A2uiAgent, A2uiAgentEvent, A2uiAgentEventKind, A2uiClientMessage;
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    show
        AssistantMessage,
        ChatClient,
        Media,
        Message,
        ModelCapabilities,
        SessionEvent,
        SessionService,
        UserMessage;
import 'package:spring_boot_starter_flutter_ai/src/a2ui_catalog.dart';

/// What an [A2uiEntry] of a conversation is: the user's text, the model's
/// text, a surface the model made, what was sent back to it, an error it
/// was asked to correct, a failure. The view shows [sent] and [error]
/// (the diagnostics) in debug builds only, and the others always.
enum A2uiEntryKind {
  /// The user's text, added as soon as [A2uiConversation.send] is called.
  user,

  /// The model's text, which grows as the reply streams. The text a reply
  /// has after one of its A2UI blocks is a new entry.
  model,

  /// A surface the model made, in [A2uiEntry.surface]. The entry goes when
  /// the model deletes the surface.
  surface,

  /// A turn the conversation sent the model on its own: an action that no
  /// handler handled, the errors met, a function call of the renderer.
  /// Its text names them (`action SendRating`, `error VALIDATION_FAILED`).
  /// A diagnostic.
  sent,

  /// An error a surface met, in the model's reply or caused by the user (a
  /// value refused as they set it, an action refused as they tapped it),
  /// its text `<code> on "<surfaceId>": <message>`. It is sent to the
  /// model to correct, at most [A2uiConversation.maxErrorTurns] error
  /// turns in a row. Or the details of an action handler's failure, not
  /// sent. A diagnostic.
  error,

  /// What failed, for the user. Its text says what:
  ///
  /// - the request (the model's server unreachable, a bad key):
  ///   `The request failed: <error>`;
  /// - an empty reply: `The model gave no reply.`;
  /// - the session not saved:
  ///   `The reply is shown, but the session did not save it, so the model will not see it again: <error>`;
  /// - an action handler: `The action <Name> failed.`, its details an
  ///   [error] entry;
  /// - anything else of a turn, such as the session not read:
  ///   `The turn failed: <error>`.
  failure,
}

/// One entry of an [A2uiConversation]: its [kind] and [text], or, for a
/// surface, its [surface].
final class A2uiEntry {
  /// An entry of [kind] with [text]; its [surface] is `null`.
  A2uiEntry(this.kind, this.text) : surface = null;

  /// The entry of [surface]: its [kind] is [A2uiEntryKind.surface], its
  /// [text] empty.
  A2uiEntry.surface(SurfaceModel<ComponentImplementation> this.surface)
    : kind = A2uiEntryKind.surface,
      text = '';

  /// What it is.
  final A2uiEntryKind kind;

  /// Its text: the model's grows as the reply streams; empty for a
  /// surface.
  String text;

  /// The surface, for [A2uiEntryKind.surface], drawn with an
  /// `A2uiSurface`; `null` for every other kind.
  final SurfaceModel<ComponentImplementation>? surface;
}

/// How a reply ended.
enum _Ending { complete, failed, cancelled }

/// An error met while a reply streamed, and the surface it was met on
/// (`null` when there was none of its id).
typedef _Met = ({
  A2uiRendererError error,
  SurfaceModel<ComponentImplementation>? surface,
});

/// A conversation with a model that answers with the [catalog]'s
/// surfaces: the loop of turns on the AI starter's [ChatClient], so the
/// client's advisors, options and retries apply.
///
/// Each turn, the user's text (and media, such as a photo) and the
/// history go to [chat] with a system text of the conversation's own:
/// [instructions], then the catalog's prompt (A2UI's, from `a2ui_agent`:
/// the components, their schemas, the format and its rules). That text
/// replaces the client's `defaultSystem`. The reply is read as it
/// streams: its text and its surfaces are added to [entries] as they
/// come. The conversation also sends turns of its own, a user message of
/// JSON whose `a2ui` holds the renderer's messages: for an action that no
/// handler of the application handled, for the errors the surfaces met
/// (at most [maxErrorTurns] such turns in a row), and for a function call
/// of the renderer.
///
/// ```dart
/// // Declarative: a bean holds the conversation and disposes it with the
/// // application.
/// @Component()
/// class Librarian {
///   Librarian(ChatClientBuilder builder, A2uiCatalog catalog)
///     : conversation = A2uiConversation(builder.build(), catalog);
///
///   final A2uiConversation conversation;
///
///   Future<void> recommend() =>
///       conversation.send('Recommend three books for a rainy evening');
///
///   @PreDestroy()
///   void close() => conversation.dispose();
/// }
///
/// // Programmatic: a client of a model, and a conversation for a model of
/// // a small window, told only of the app's own components.
/// A2uiConversation libraryConversation(
///   ChatModel model,
///   A2uiCatalog catalog,
/// ) => A2uiConversation(
///   ChatClient.create(model),
///   catalog,
///   capabilities: const ModelCapabilities(contextWindow: 8192),
///   components: {
///     for (final component in catalog.components) catalog.nameOf(component),
///   },
/// );
/// ```
///
/// Show it in an `A2uiConversationView`, or listen to it (a
/// `ChangeNotifier`) and draw [entries] yourself. Turns are queued: one
/// runs at a time, and [cancel] stops the one running.
///
/// What the renderer meets while a reply streams waits for the reply's
/// end, since the reply's surfaces are half written meanwhile: a
/// component checked half written (a card before its editions, a text
/// not yet streamed) is checked again then, with [A2uiCatalog.validate],
/// and only what still fails is shown and sent; a block the A2UI state
/// refused (a value of the wrong type, an unknown component) is shown and
/// sent then, unless the reply deleted or replaced its surface after.
/// What another surface meets meanwhile does not wait. A surface the
/// model sends again whole to correct it (a `createSurface` of a surface
/// an error named) replaces it. An error shown while the model's text
/// streams does not split that text: it goes on in its entry, the error
/// after it.
///
/// A reply cut off ([cancel], or its request failed) shows and sends
/// nothing it met: the surfaces it named are unfinished, and report
/// nothing (not A2UI's own errors either, nor a component of them first
/// built later, off screen until then) until a complete reply names them
/// again. What the user does on them is still reported: a value refused
/// as they changed it, an action refused as they ran it.
///
/// With [sessions] and [sessionId] the history is the session's (Spring
/// AI's session API: the turns appended to it, those before read from it
/// before the first turn, and again on the next turn after a read that
/// failed); without, it is kept in memory. A turn is kept
/// once the model replied: the user's message and the reply together (an
/// empty reply keeps neither), also a reply cut off, as far as it came.
/// The two are appended to the session in one append
/// (`SessionService.appendEvents`, again at the log's new version when
/// another writer appended meanwhile, three tries at most), then kept in
/// memory, so the two hold the same: when the session did not save them,
/// neither is kept (a failure entry says so). The surfaces' data model
/// (of those with `sendDataModel`) goes with the latest message only, not
/// into the history.
///
/// For a model with a small window (a `contextWindow` under [smallWindow]
/// tokens in `capabilities`) the format is A2UI's compact Express, unless
/// `format` says otherwise. `components` prunes both catalogs to the
/// components named: the model is told only of those, and a reply that
/// uses another is refused like an unknown component. The basic catalog
/// keeps only the paragraphs and examples of its guidance that name none
/// of the components left out, and is left out of the prompt, functions
/// and guidance included, when none of its components is named. The
/// basic catalog's media components ([A2uiCatalog.mediaComponents]) are
/// left out unless the catalog allows a media origin.
///
/// A conversation whose model runs on a server ([A2uiConversation.remote])
/// sends each turn to the server's `A2uiAgent` instead (through the AI
/// starter's `A2uiAgentClient`, or any function that returns the agent's
/// events): the user's text, or the actions no handler of the app
/// handled and the errors the user caused, with the surfaces' data model
/// and the catalogs the app draws. The agent prompts the model, checks
/// its reply and has it correct its surfaces; the conversation draws what
/// comes back with the same [catalog] and view.
///
/// More: the README's "The conversation", "Sessions and history",
/// "Small models" and "An agent on a server".
final class A2uiConversation extends ChangeNotifier {
  /// The conversation of [chat] in [catalog]'s components.
  ///
  /// - [instructions]: how the model is told to answer, before the
  ///   catalog's prompt; [defaultInstructions] by default. Add to them
  ///   rather than replace them.
  /// - [format]: the format the model writes its surfaces in. By default
  ///   A2UI's compact Express (`ExpressFormatFactory`) when [capabilities]
  ///   give a `contextWindow` under [smallWindow] tokens, and
  ///   [defaultFormat], A2UI's JSON, otherwise.
  /// - [capabilities]: what the model can do; only its `contextWindow` is
  ///   read. The conversation does not ask the model for it.
  /// - [components]: the names of the components the model may use, of
  ///   both catalogs; every component by default.
  /// - [sessions] and [sessionId]: the Spring AI session that keeps the
  ///   history; the history is kept in memory without both.
  /// - [maxErrorTurns]: the most error turns in a row, 2 by default.
  A2uiConversation(
    ChatClient chat,
    this.catalog, {
    this.instructions = defaultInstructions,
    agent.InferenceFormatFactory? format,
    ModelCapabilities? capabilities,
    Set<String>? components,
    this.sessions,
    this.sessionId,
    this.maxErrorTurns = 2,
  }) : _chat = chat,
       _reply = null,
       _agent = agent.A2uiGenerator(
         catalogs: A2uiAgent.catalogsOf(
           catalog.schema,
           components: components,
         ),
         inferenceFormatFactory:
             format ??
             (switch (capabilities?.contextWindow) {
               final window? when window < smallWindow =>
                 const agent.ExpressFormatFactory(),
               _ => defaultFormat,
             }),
       ).createProcessor(_capabilitiesOf(catalog)) {
    _start();
  }

  /// The conversation of an agent on a server in [catalog]'s components:
  /// each turn goes to [reply] (the server's `A2uiAgent.reply`, through
  /// the AI starter's `A2uiAgentClient` or any client of the app's own),
  /// whose events are shown and drawn as they come. The agent prompts
  /// the model, keeps the history and has the model correct its
  /// surfaces; [chat], [sessions] and the prompt's options are its own.
  ///
  /// - [conversationId]: the id of a conversation the agent issued
  ///   before, to continue it (of the same user: the agent refuses
  ///   another's); by default the first turn starts a new conversation,
  ///   whose id the agent issues in its reply.
  /// - [maxErrorTurns]: the most turns in a row that send the agent the
  ///   errors the surfaces met here (an A2UI expression that failed), 2
  ///   by default; an error the user caused always goes.
  ///
  /// Each message carries the catalogs the app draws (A2UI's renderer
  /// capabilities: [A2uiCatalog.basic] and [catalog]'s own) and the data
  /// model of the surfaces created with `sendDataModel`. [send] takes no
  /// media: the agent's message has none.
  ///
  /// ```dart
  /// // Declarative: the AI starter's client of the agent, in the HTTP
  /// // service group a2ui (spring.ai.a2ui.remote-agent.enabled: true,
  /// // spring.http.serviceclient.a2ui.base-url: https://example.org/assistant).
  /// @Component()
  /// class Librarian {
  ///   Librarian(A2uiAgentClient client, A2uiCatalog catalog)
  ///     : conversation = A2uiConversation.remote(client.reply, catalog);
  ///
  ///   final A2uiConversation conversation;
  ///
  ///   @PreDestroy()
  ///   void close() => conversation.dispose();
  /// }
  ///
  /// // Programmatic: the agent in the same process (a test, or a desktop
  /// // app that runs its server inside).
  /// A2uiConversation localAgent(A2uiAgent agent, A2uiCatalog catalog) =>
  ///     A2uiConversation.remote(agent.reply, catalog);
  /// ```
  A2uiConversation.remote(
    Stream<A2uiAgentEvent> Function(A2uiClientMessage message) reply,
    this.catalog, {
    this._conversationId,
    this.maxErrorTurns = 2,
  }) : _chat = null,
       _reply = reply,
       _agent = null,
       instructions = '',
       sessions = null,
       sessionId = null {
    _start();
  }

  void _start() {
    processor = catalog.processor(
      outbound: _outbound,
      unhandled: (action) =>
          _send([ActionMessage(version: _version, action: action)]),
      handlerFailed: (action, error) {
        _entry(A2uiEntryKind.failure, 'The action ${action.name} failed.');
        _entry(A2uiEntryKind.error, 'The action ${action.name} failed: $error');
      },
    );
    processor.model.onSurfaceCreated.subscribe(_addSurface);
    processor.model.onSurfaceDeleted.subscribe(_removeSurface);
  }

  /// The default [instructions], those of an agent on a server
  /// (`A2uiAgent.defaultInstructions`): answer in a sentence or two, and
  /// show forms, choices, lists and cards as surfaces of the app's
  /// catalog; a new `surfaceId` for each new surface; a user turn of JSON
  /// whose `a2ui` holds the renderer's messages is an action or an error;
  /// an action is answered by updating its surface or with a new one, and
  /// an error by correcting its surface under the same `surfaceId`.
  /// `sendDataModel` is taught after the catalog's prompt whatever the
  /// instructions say (`A2uiAgent.dataModelInstructions`).
  ///
  /// Instructions of your own add to these:
  ///
  /// ```dart
  /// const libraryInstructions =
  ///     '''
  /// ${A2uiConversation.defaultInstructions}
  /// You are the assistant of a small town library.
  /// ''';
  /// ```
  static const defaultInstructions = A2uiAgent.defaultInstructions;

  /// The format of a conversation whose window is not small: A2UI's JSON,
  /// written in the reply (`DirectJsonFormatFactory`), its `text` and
  /// `label` values drawn as they stream.
  static const agent.InferenceFormatFactory defaultFormat =
      A2uiAgent.defaultFormat;

  static final String _version = A2uiProtocolVersion.v1_0.jsonValue;

  /// The context window, in tokens, under which a conversation's format is
  /// Express, unless the constructor's `format` says otherwise.
  static const smallWindow = A2uiAgent.smallWindow;

  // The catalogs the app draws, as A2UI's renderer capabilities.
  static A2uiRendererCapabilities _capabilitiesOf(A2uiCatalog catalog) =>
      A2uiRendererCapabilities.forCatalogIds([
        catalog.basic.id,
        catalog.implementation.id,
      ], version: A2uiProtocolVersion.v1_0);

  /// Where the history is kept, with [sessionId]: a Spring AI
  /// [SessionService]. `null` for memory.
  final SessionService? sessions;

  /// The id of the session that keeps the history, with [sessions]. The
  /// session must exist when the first turn runs: create it first.
  final String? sessionId;

  /// The client each turn's request goes to. Its advisors, options and
  /// retries apply; the system text is the conversation's own
  /// ([instructions], then the catalog's prompt), which replaces the
  /// client's `defaultSystem`. A remote conversation has none: its agent's
  /// is on the server, and this throws a [StateError].
  ChatClient get chat =>
      _chat ??
      (throw StateError(
        'A remote A2uiConversation has no ChatClient: the A2uiAgent on the '
        'server has it.',
      ));

  final ChatClient? _chat;

  // The agent's events of a turn, for a remote conversation.
  final Stream<A2uiAgentEvent> Function(A2uiClientMessage message)? _reply;

  /// The id the agent issued for a remote conversation, which each of its
  /// turns sends to continue it: `null` until the agent's first reply
  /// (unless the constructor's `conversationId` continues one), and
  /// again after the agent no longer knows it, so that the next turn
  /// starts a new conversation. Always `null` for a conversation with
  /// its own [chat].
  String? get conversationId => _conversationId;
  String? _conversationId;

  /// The catalog of the model's surfaces: its components (those the
  /// constructor's `components` names, when it does) are what the model
  /// is told of, and its [A2uiCatalog.processor] draws and checks the
  /// surfaces.
  final A2uiCatalog catalog;

  /// How the model is told to answer: the system text before the
  /// catalog's prompt. Empty for a remote conversation: the agent on the
  /// server has its own.
  final String instructions;

  /// The most error turns in a row: turns that send the model the errors
  /// met, for it to correct its surfaces. Past it, errors are still shown
  /// as [A2uiEntryKind.error] entries, and not sent. The count starts
  /// again when the user sends a text, when an action or a function call
  /// goes to the model, and when the user causes a refusal.
  final int maxErrorTurns;

  /// The renderer of the model's surfaces, made by the catalog's
  /// [A2uiCatalog.processor]. The conversation sends the model its
  /// unhandled actions, its errors and its function calls, and the data
  /// model it gives (`getRendererDataModel()`) with the next turn.
  late final MessageProcessor<ComponentImplementation> processor;

  final agent.A2uiRequestProcessor? _agent;
  late final agent.RendererState? _state = _agent?.createState();
  late final String _system =
      '$instructions\n${_agent!.promptSnippet}\n\n'
      '${A2uiAgent.dataModelInstructions}';

  /// What the conversation shows, in order: the texts, the surfaces, the
  /// diagnostics and the failures. The conversation adds to it (and
  /// removes a surface's entry when the model deletes the surface), then
  /// notifies its listeners; read it, do not change it.
  final List<A2uiEntry> entries = [];

  final List<Message> _history = [];
  var _loaded = false;
  Future<void> _queue = Future.value();
  var _queued = 0;
  var _errorTurns = 0;
  var _disposed = false;
  A2uiEntry? _modelText;
  final _reported = <String>{};
  final _unsent = <A2uiRendererError>[];
  // The turn running (cancel() lets it go), its request's subscription
  // and the end of its reply.
  Object? _running;
  StreamSubscription<Object?>? _subscription;
  Completer<_Ending>? _ending;
  // While a reply streams: what the renderer met (the catalog's checks
  // among it), and the blocks the state refused, held until its end, each
  // with the surface it was met on (none when it did not exist); the
  // surfaces the reply named, and those it created.
  var _replying = false;
  final _held = <_Met>[];
  final _refused = <_Met>[];
  final _touched = <String>{};
  final _created = <String>{};
  // The surfaces a cut-off reply named: what they meet is not reported
  // (but the user's doing) until a complete reply names them again.
  final _unfinished = Expando<bool>('A2UI unfinished surface');

  /// Whether a turn is running or waiting: the user's, an action's, an
  /// error turn. A field to ask may be disabled while it is `true`.
  bool get busy => _queued > 0;

  /// Sends the user's [text], with [media] (such as a photo, for a model
  /// that sees images), as a turn: its [A2uiEntryKind.user] entry is added
  /// at once, and the turn is queued behind those waiting. The data model
  /// of the surfaces that send it goes with this message only, not into
  /// the history.
  ///
  /// The future completes when the turn has ended, never with an error (a
  /// failure is an entry); an error turn the reply causes is queued after
  /// it. After [dispose], it does nothing. A remote conversation sends no
  /// [media]: it throws an [ArgumentError] for some.
  Future<void> send(String text, {List<Media> media = const []}) {
    if (_disposed) {
      return Future.value();
    }
    if (_reply != null && media.isNotEmpty) {
      throw ArgumentError.value(
        media,
        'media',
        'is not sent by a remote A2uiConversation: its message to the '
            'A2uiAgent holds text alone',
      );
    }
    entries.add(A2uiEntry(A2uiEntryKind.user, text));
    _errorTurns = 0;
    return _enqueue(() {
      if (_reply case final reply?) {
        return _remoteTurn(reply, _clientMessage(text: text));
      }
      final dataModel = _dataModel();
      return _turn(
        UserMessage(
          dataModel.isEmpty ? text : '$text\n\n${jsonEncode(dataModel)}',
          media: media,
        ),
        UserMessage(text, media: media),
      );
    });
  }

  /// Stops the turn running, for a stop button: its request is cancelled,
  /// the model's text so far stays (and goes into the history, the
  /// session's too), its surfaces stay as drawn, and nothing the reply
  /// met is shown or sent to the model, not even by a component of it
  /// first built later, until a complete reply names its surface again.
  /// The turns queued behind it run, and an error the user caused (a value
  /// refused as they changed it, an action refused as they ran it),
  /// meanwhile or later, on any surface, is still sent. With no turn
  /// running, it does nothing.
  void cancel() {
    if (_disposed) {
      return;
    }
    _running = null;
    _stop();
  }

  void _stop() {
    _subscription?.cancel().ignore();
    _subscription = null;
    if (_ending case final ending? when !ending.isCompleted) {
      ending.complete(_Ending.cancelled);
    }
  }

  Future<void> _enqueue(Future<void> Function() turn) {
    if (_disposed) {
      return Future.value();
    }
    _queued++;
    _notify();
    return _queue = _queue
        .then((_) => turn())
        .catchError((Object error) {
          _entry(A2uiEntryKind.failure, 'The turn failed: $error');
        })
        .whenComplete(() {
          _queued--;
          _notify();
        });
  }

  // A turn of [sent] (the user's message with the surfaces' data), kept
  // in the history as [kept]; [correcting] are the surfaces whose errors
  // it sends, which the reply may send again whole.
  Future<void> _turn(
    UserMessage sent,
    UserMessage kept, {
    Set<String> correcting = const {},
  }) async {
    final turn = _running = Object();
    if (_disposed) {
      return;
    }
    await _load();
    if (_disposed || !identical(_running, turn)) {
      return;
    }
    final history = List.of(_history);
    _reported.clear();
    _modelText = null;
    _touched.clear();
    _created.clear();
    _replying = true;
    agent.ContinuingResponseStream? stream = _agent!.openContinuingStream(
      state: _state!,
    );
    final reply = StringBuffer();
    final ending = _ending = Completer<_Ending>();
    void failed(Object error) {
      if (!ending.isCompleted) {
        _entry(A2uiEntryKind.failure, 'The request failed: $error');
        ending.complete(_Ending.failed);
      }
    }

    try {
      _subscription = chat
          .prompt()
          .system(_system)
          .messages(history)
          .user(sent.text, media: sent.media)
          .stream()
          .content()
          .listen(
            (chunk) {
              if (_disposed || ending.isCompleted) {
                return;
              }
              reply.write(chunk);
              stream = _read(stream, (s) => s.feed(chunk));
              _notify();
            },
            onError: failed,
            onDone: () {
              if (!ending.isCompleted) {
                ending.complete(_Ending.complete);
              }
            },
            cancelOnError: true,
          );
    } on Object catch (error) {
      failed(error);
    }
    final end = await ending.future;
    _subscription = null;
    _ending = null;
    final answer = '$reply';
    if (_disposed) {
      // dispose() cancelled the turn, as cancel() does: the text so far
      // goes into the session; the renderer is gone.
      if (answer.isNotEmpty) {
        await _keep([kept, AssistantMessage.text(answer)]);
      }
      return;
    }
    if (end == _Ending.complete) {
      _read(stream, (s) => s.close());
    } else {
      try {
        stream?.close();
      } on Object {
        // The stream is dropped with the failed or cancelled turn.
      }
    }
    // The history first: the reply is the conversation's however it is
    // settled.
    if (answer.isNotEmpty) {
      await _keep([kept, AssistantMessage.text(answer)]);
    } else if (end == _Ending.complete) {
      _entry(A2uiEntryKind.failure, 'The model gave no reply.');
    }
    if (!_disposed) {
      _settle(answer, correcting, end);
    }
  }

  // The session's messages, before the first turn (again after a read
  // that failed).
  Future<void> _load() async {
    if (_loaded) {
      return;
    }
    if ((sessions, sessionId) case (final sessions?, final id?)) {
      _history.insertAll(0, await sessions.getActiveMessages(id));
    }
    _loaded = true;
  }

  // Keeps [messages] (the user's message and the reply) in the history:
  // appended to the session in one append first, then to the memory, so
  // the two hold the same. When the session did not save them, neither is
  // kept, and a failure entry says so.
  Future<void> _keep(List<Message> messages) async {
    if ((sessions, sessionId) case (final sessions?, final id?)) {
      try {
        await _append(sessions, id, messages);
      } on Object catch (error) {
        _entry(
          A2uiEntryKind.failure,
          'The reply is shown, but the session did not save it, so the '
          'model will not see it again: $error',
        );
        return;
      }
    }
    _history.addAll(messages);
  }

  // Appends [messages] to the log of [id] at once, all or none; again at
  // the log's new version when another writer appended meanwhile, at most
  // [_appendAttempts] times.
  static Future<void> _append(
    SessionService sessions,
    String id,
    List<Message> messages,
  ) async {
    final events = [
      for (final message in messages)
        SessionEvent(sessionId: id, message: message),
    ];
    for (var attempt = 1; ; attempt++) {
      final version = await sessions.getEventVersion(id);
      if (await sessions.appendEvents(id, events, version)) {
        return;
      }
      if (attempt == _appendAttempts) {
        throw StateError(
          'the session $id changed $attempt times while it was appended to',
        );
      }
    }
  }

  // How many times a turn is appended to a session other writers append
  // to meanwhile.
  static const _appendAttempts = 3;

  agent.ContinuingResponseStream? _read(
    agent.ContinuingResponseStream? stream,
    List<agent.StreamPart> Function(agent.ContinuingResponseStream stream) read,
  ) {
    if (stream == null) {
      return null;
    }
    try {
      read(stream).forEach(_part);
      return stream;
    } on Object catch (error) {
      // The stream ended; what the failing chunk made ready was applied
      // to the state, so the renderer gets it too.
      if (error is A2uiError) {
        error.partialResults.forEach(_part);
      }
      _failure(error, '');
      return null;
    }
  }

  void _part(agent.StreamPart part) {
    switch (part) {
      case agent.TextPart(:final text):
        (_modelText ??= _entry(A2uiEntryKind.model)).text += text;
      case agent.A2uiPart(:final a2ui):
        a2ui.forEach(_process);
      case agent.ErrorPart(:final error):
        // A block the state refused: the stream goes on after it.
        _failure(error, error.surfaceId ?? '');
    }
  }

  void _process(AgentToRendererMessage message) {
    _modelText = null;
    final surfaceId = _surfaceOf(message);
    if (surfaceId != null) {
      _touched.add(surfaceId);
      if (message is CreateSurfaceMessage) {
        _created.add(surfaceId);
      }
    }
    try {
      processor.processMessages(AgentToRendererMessagePayload.of(message));
    } on Object catch (error) {
      _failure(error, surfaceId ?? '');
    }
  }

  static String? _surfaceOf(AgentToRendererMessage message) =>
      switch (message) {
        CreateSurfaceMessage(:final surfaceId) ||
        UpdateComponentsMessage(:final surfaceId) ||
        UpdateDataModelMessage(:final surfaceId) ||
        DeleteSurfaceMessage(:final surfaceId) => surfaceId,
        _ => null,
      };

  // The reply's end. A reply cut off (cancelled, or its request failed)
  // reports nothing it met but what the user did, and sends no error turn
  // of its own: the surfaces it named are unfinished, and report nothing
  // else until a complete reply names them again (not a component of them
  // first built later either, off screen until then, nor A2UI's own
  // errors). A complete reply: the surfaces it named are finished; a
  // surface sent again to correct it replaces the old one; the blocks the
  // state refused are reported, but those of a surface the reply then
  // deleted or replaced; of what the renderer met, the catalog's checks of
  // a component's data only as they hold now, each surface of the reply
  // checked again, the rest as it came (but a deleted surface's).
  void _settle(String reply, Set<String> correcting, _Ending end) {
    final held = List.of(_held);
    final refused = List.of(_refused);
    _held.clear();
    _refused.clear();
    _replying = false;
    for (final surfaceId in _touched) {
      if (processor.model.getSurface(surfaceId) case final surface?) {
        _unfinished[surface] = end == _Ending.complete ? null : true;
      }
    }
    if (end != _Ending.complete) {
      for (final met in held) {
        if (catalog.isUsersDoing(met.error) && _stands(met)) {
          _show(met.error);
        }
      }
      return;
    }
    _replace(reply, correcting);
    for (final met in refused) {
      if (_stands(met)) {
        _show(met.error);
      }
    }
    final recheck = <String>{};
    for (final met in held) {
      if (catalog.isViolation(met.error)) {
        if (met.error.surfaceId case final surfaceId?) {
          recheck.add(surfaceId);
        }
      } else if (_stands(met)) {
        _show(met.error);
      }
    }
    for (final surfaceId in {..._touched, ...recheck}) {
      if (processor.model.getSurface(surfaceId) case final surface?) {
        catalog.validate(surface).forEach(_show);
      }
    }
  }

  // [error] met on the surface of its id as it is now (none when there is
  // none): what it was met on.
  _Met _met(A2uiRendererError error) => (
    error: error,
    surface: processor.model.getSurface(error.surfaceId ?? ''),
  );

  // Whether [met] still stands: the surface it was met on (if any) is
  // still the one of its id, not deleted or made again since.
  bool _stands(_Met met) =>
      met.surface == null ||
      identical(
        processor.model.getSurface(met.error.surfaceId ?? ''),
        met.surface,
      );

  // The surfaces of [correcting] the reply created again (the state
  // refused it: the surface exists): each is deleted and created anew
  // from its block of the reply.
  void _replace(String reply, Set<String> correcting) {
    final replaced = <String>{};
    if (correcting.isEmpty) {
      return;
    }
    final parser = _agent!.parser;
    final state = _state!;
    for (final part in parser.unwrap(reply)) {
      if (part is! agent.RawA2uiPart) {
        continue;
      }
      final List<AgentToRendererMessage> messages;
      try {
        messages = parser.compile(part.a2uiRaw);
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
        DeleteSurfaceMessage(version: _version, surfaceId: surfaceId),
        ...messages.skip(index),
      ];
      try {
        state.transaction(() => state.checkTopology(state.apply(again)));
      } on Object catch (error) {
        _failure(error, surfaceId);
        continue;
      }
      again.forEach(_process);
    }
  }

  void _addSurface(SurfaceModel<ComponentImplementation> surface) {
    surface.onError.subscribe(_report);
    entries.add(A2uiEntry.surface(surface));
    _modelText = null;
    _notify();
  }

  void _removeSurface(String surfaceId) {
    entries.removeWhere((entry) => entry.surface?.id == surfaceId);
    _notify();
  }

  // Function calls and answers go to the model; actions come through the
  // catalog's handlers (an unhandled one by _send, not again from here),
  // errors by _report.
  void _outbound(RendererToAgentMessage message) {
    if (message is ErrorMessage || message is ActionMessage) {
      return;
    }
    _send([message]);
  }

  void _send(List<RendererToAgentMessage> messages) {
    _errorTurns = 0;
    if (_reply case final reply?) {
      _announce(messages);
      final message = _clientMessage(messages: messages);
      unawaited(_enqueue(() => _remoteTurn(reply, message)));
      return;
    }
    final (sent, kept) = _clientTurn(messages);
    unawaited(_enqueue(() => _turn(UserMessage(sent), UserMessage(kept))));
  }

  // The turn of [messages]: as sent (with the surfaces' data), as kept.
  (String, String) _clientTurn(List<RendererToAgentMessage> messages) {
    _announce(messages);
    final a2ui = {'a2ui': RendererToAgentMessagePayload(messages).toJson()};
    return (jsonEncode({...a2ui, ..._dataModel()}), jsonEncode(a2ui));
  }

  // The entry that says what [messages] tell the model.
  void _announce(List<RendererToAgentMessage> messages) {
    _entry(
      A2uiEntryKind.sent,
      [
        for (final message in messages)
          switch (message) {
            ActionMessage(:final action) => 'action ${action.name}',
            ErrorMessage(:final error) => 'error ${error.code}',
            // Words, not class names, which a release web build minifies.
            CallAgentFunctionMessage(:final callFunction) =>
              'function ${callFunction['@call'] ?? callFunction['call']}',
            RendererFunctionResponseMessage() => 'function response',
            _ => 'message',
          },
      ].join(', '),
    );
  }

  // The message of a remote conversation's turn: [text] or [messages],
  // with the surfaces' data model and the catalogs the app draws.
  A2uiClientMessage _clientMessage({
    String? text,
    List<RendererToAgentMessage> messages = const [],
  }) => A2uiClientMessage(
    conversationId: _conversationId,
    text: text,
    messages: [
      if (messages.isNotEmpty)
        for (final Object? message
            in RendererToAgentMessagePayload(messages).toJson()['messages']!
                as List<Object?>)
          (message! as Map<Object?, Object?>).cast<String, Object?>(),
    ],
    dataModel: processor.getRendererDataModel(),
    capabilities: _capabilitiesOf(catalog).toJson(),
  );

  // A turn of a remote conversation: [message] to the agent, its events
  // shown and drawn as they come. The agent checks what the model wrote
  // and has it correct its surfaces: what the renderer meets meanwhile is
  // not reported, but what the user does.
  Future<void> _remoteTurn(
    Stream<A2uiAgentEvent> Function(A2uiClientMessage message) reply,
    A2uiClientMessage message,
  ) async {
    if (_disposed) {
      return;
    }
    _modelText = null;
    _touched.clear();
    _created.clear();
    _replying = true;
    final ending = _ending = Completer<_Ending>();
    void failed(Object error) {
      if (!ending.isCompleted) {
        _entry(A2uiEntryKind.failure, 'The request failed: $error');
        ending.complete(_Ending.failed);
      }
    }

    try {
      _subscription = reply(message).listen(
        (event) {
          if (!_disposed && !ending.isCompleted) {
            _event(event);
            _notify();
          }
        },
        onError: failed,
        onDone: () {
          if (!ending.isCompleted) {
            ending.complete(_Ending.complete);
          }
        },
        cancelOnError: true,
      );
    } on Object catch (error) {
      failed(error);
    }
    final end = await ending.future;
    _subscription = null;
    _ending = null;
    final held = List.of(_held);
    _held.clear();
    _refused.clear();
    _replying = false;
    if (_disposed) {
      return;
    }
    for (final surfaceId in _touched) {
      if (processor.model.getSurface(surfaceId) case final surface?) {
        _unfinished[surface] = end == _Ending.complete ? null : true;
      }
    }
    for (final met in held) {
      if (catalog.isUsersDoing(met.error) && _stands(met)) {
        _show(met.error);
      }
    }
  }

  // An event of the agent: the id of the conversation it started, its
  // model's text and messages, what it sent the model, the errors it
  // met, a failure.
  void _event(A2uiAgentEvent event) {
    final text = event.text ?? '';
    switch (event.kind) {
      case A2uiAgentEventKind.conversation:
        _conversationId = event.conversationId;
      case A2uiAgentEventKind.text:
        (_modelText ??= _entry(A2uiEntryKind.model)).text += text;
      case A2uiAgentEventKind.message:
        final AgentToRendererMessage message;
        try {
          message = AgentToRendererMessage.fromJson(event.message ?? const {});
        } on Object catch (error) {
          _entry(
            A2uiEntryKind.failure,
            'The agent sent no A2UI message: $error',
          );
          return;
        }
        _process(message);
      case A2uiAgentEventKind.sent:
        _modelText = null;
        _entry(A2uiEntryKind.sent, text);
      case A2uiAgentEventKind.error:
        _entry(A2uiEntryKind.error, text);
      case A2uiAgentEventKind.failure:
        if (text == A2uiAgent.unknownConversation) {
          _conversationId = null;
        }
        _entry(A2uiEntryKind.failure, text);
    }
  }

  Map<String, Object?> _dataModel() => {
    if (processor.getRendererDataModel() case final dataModel?)
      'metadata': {'a2uiRendererDataModel': dataModel},
  };

  // A block the state refused, or a message the renderer could not take.
  void _failure(Object error, String surfaceId) {
    final failure = error is A2uiError ? error : A2uiError('$error');
    final path = failure is A2uiValidationError ? failure.path : null;
    final pathless =
        failure.code == A2uiRendererError.validationFailedCode &&
        (path == null || path.isEmpty);
    final refusal = A2uiRendererError(
      code: pathless ? 'UNKNOWN_ERROR' : failure.code,
      surfaceId: surfaceId,
      message: failure.message,
      path: pathless ? null : path,
    );
    if (_replying) {
      _refused.add(_met(refusal));
    } else {
      _show(refusal);
    }
  }

  // An error a surface met.
  void _report(A2uiRendererError error) {
    // While a reply streams, its surfaces are half written: what they
    // meet waits for the reply's end. What another surface meets (the
    // user's doing, such as a refused binding or action) does not, so a
    // reply cut off does not drop it.
    if (_replying && _touched.contains(error.surfaceId)) {
      _held.add(_met(error));
      return;
    }
    // A surface a cut-off reply left unfinished reports only what the
    // user does on it.
    if (processor.model.getSurface(error.surfaceId ?? '') case final surface?
        when (_unfinished[surface] ?? false) && !catalog.isUsersDoing(error)) {
      return;
    }
    // A remote conversation's agent checked the components' data itself.
    if (_reply != null && catalog.isViolation(error)) {
      return;
    }
    _show(error);
  }

  // Shows [error] and sends it to the model; the reply's text streaming
  // meanwhile stays in its entry.
  void _show(A2uiRendererError error) {
    if (_disposed) {
      return;
    }
    // A refusal the user caused (a value written, an action's context) is
    // a new action each time: reported every time, and, as an action
    // sent to the model does, it starts the count of error turns again.
    if (catalog.isUsersDoing(error)) {
      _errorTurns = 0;
    } else if (!_reported.add(jsonEncode(error))) {
      return;
    }
    _entry(
      A2uiEntryKind.error,
      '${error.code} on "${error.surfaceId}": ${error.message}',
    );
    _unsent.add(error);
    unawaited(_enqueue(_sendErrors));
  }

  Future<void> _sendErrors() async {
    if (_disposed || _unsent.isEmpty) {
      return;
    }
    final errors = [
      for (final error in _unsent)
        ErrorMessage(version: _version, error: error),
    ];
    final correcting = {
      for (final error in _unsent)
        if (error.surfaceId case final surfaceId? when surfaceId.isNotEmpty)
          surfaceId,
    };
    _unsent.clear();
    if (_errorTurns >= maxErrorTurns) {
      return;
    }
    _errorTurns++;
    if (_reply case final reply?) {
      _announce(errors);
      await _remoteTurn(reply, _clientMessage(messages: errors));
      return;
    }
    final (sent, kept) = _clientTurn(errors);
    await _turn(UserMessage(sent), UserMessage(kept), correcting: correcting);
  }

  A2uiEntry _entry(A2uiEntryKind kind, [String text = '']) {
    final entry = A2uiEntry(kind, text);
    entries.add(entry);
    _notify();
    return entry;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Cancels the turn running as [cancel] does (its text so far goes into
  /// the session, so a conversation on it later has what the user saw),
  /// drops the turns queued, and lets the renderer and its surfaces go.
  /// Once is enough; again does nothing. A conversation held by a bean is
  /// disposed in its `@PreDestroy` method.
  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _stop();
    processor.dispose();
    _state?.dispose();
    super.dispose();
  }
}
