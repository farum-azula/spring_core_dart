import 'package:a2ui_agent/a2ui_agent.dart' as agent;
import 'package:a2ui_core/a2ui_core.dart';
import 'package:spring_boot_starter_ai/a2ui.dart' show A2uiCatalogSchema;
import 'package:spring_boot_starter_ai/a2ui_agent.dart' show A2uiAgent;
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart'
    show ModelCapabilities;
import 'package:spring_boot_starter_flutter_ai/src/a2ui_reply_format.dart';

/// The formats of A2UI's agent package (`a2ui_agent`), the same a server's
/// `A2uiAgent` has its model write in: the starter's `a2uiReplyFormat` bean.
///
/// ```dart
/// import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
/// import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
///
/// // The compact format, whatever the model's window.
/// A2uiConversation compactConversation(ChatClient chat, A2uiCatalog catalog) =>
///     A2uiConversation(
///       chat,
///       catalog,
///       format: const A2uiAgentReplyFormat(ExpressFormatFactory()),
///     );
/// ```
final class A2uiAgentReplyFormat implements A2uiReplyFormat {
  /// The format of [factory]; without one, by the model's window: A2UI's
  /// compact Express under `A2uiConversation.smallWindow` tokens, A2UI's
  /// JSON (`A2uiAgent.defaultFormat`) otherwise.
  const A2uiAgentReplyFormat([this.factory]);

  /// The format named (`DirectJsonFormatFactory`, `ExpressFormatFactory`, or
  /// a notation of your own, a subclass of `InferenceFormatFactory`); `null`
  /// for the one of the model's window.
  final agent.InferenceFormatFactory? factory;

  @override
  A2uiReplySession open(
    A2uiCatalogSchema catalog, {
    ModelCapabilities? capabilities,
    Set<String>? components,
  }) => _AgentReplySession(
    agent.A2uiGenerator(
      catalogs: A2uiAgent.catalogsOf(catalog, components: components),
      inferenceFormatFactory: factory ?? A2uiAgent.formatFor(capabilities),
    ).createProcessor(
      A2uiRendererCapabilities.forCatalogIds([
        catalog.basic.id,
        catalog.implementation.id,
      ], version: A2uiProtocolVersion.v1_0),
    ),
  );
}

final class _AgentReplySession implements A2uiReplySession {
  _AgentReplySession(this._processor) : _state = _processor.createState();

  final agent.A2uiRequestProcessor _processor;
  final agent.RendererState _state;

  @override
  String get prompt => _processor.promptSnippet;

  @override
  A2uiReplyReader read() =>
      _AgentReplyReader(_processor.openContinuingStream(state: _state));

  @override
  List<List<AgentToRendererMessage>> blocksOf(String reply) => [
    for (final part in _processor.parser.unwrap(reply))
      if (part is agent.RawA2uiPart) ?_compiled(part),
  ];

  List<AgentToRendererMessage>? _compiled(agent.RawA2uiPart block) {
    try {
      return _processor.parser.compile(block.a2uiRaw);
    } on Object {
      // The reader reported it as it streamed.
      return null;
    }
  }

  @override
  void apply(List<AgentToRendererMessage> messages) => _state.transaction(
    () => _state.checkTopology(_state.apply(messages)),
  );

  @override
  void dispose() => _state.dispose();
}

final class _AgentReplyReader implements A2uiReplyReader {
  _AgentReplyReader(this._stream);

  // `null` once it could not go on.
  agent.ContinuingResponseStream? _stream;

  @override
  List<A2uiReplyPart> add(String chunk) => _read((s) => s.feed(chunk));

  @override
  List<A2uiReplyPart> close() => _read((s) => s.close());

  List<A2uiReplyPart> _read(
    List<agent.StreamPart> Function(agent.ContinuingResponseStream stream) read,
  ) {
    final stream = _stream;
    if (stream == null) {
      return const [];
    }
    try {
      return [for (final part in read(stream)) _partOf(part)];
    } on Object catch (error) {
      _stream = null;
      return [
        // What the failing chunk made ready was applied to the surfaces, so
        // the renderer gets it too.
        if (error is A2uiError)
          for (final part in error.partialResults) _partOf(part),
        A2uiReplyError(error),
      ];
    }
  }

  static A2uiReplyPart _partOf(agent.StreamPart part) => switch (part) {
    agent.TextPart(:final text) => A2uiReplyText(text),
    agent.A2uiPart(:final a2ui) => A2uiReplyMessages(a2ui),
    // A block the surfaces refused: the stream goes on after it.
    agent.ErrorPart(:final error) => A2uiReplyError(
      error,
      surfaceId: error.surfaceId ?? '',
    ),
  };
}
