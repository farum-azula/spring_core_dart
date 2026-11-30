import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_conversation.dart';

/// The entries of an [A2uiConversation], rebuilt as it changes: each text
/// by [textBuilder] (the user's, the model's, what was sent, an error),
/// each surface as an `A2uiSurface`, keyed by its model so it keeps its
/// state. No design library: [textBuilder] draws the bubbles.
///
/// It follows the conversation: as entries come and the model's text
/// grows, it scrolls to the newest, unless the user has scrolled up (it
/// follows again once they scroll back to the end, or send a text).
///
/// What was sent to the model and the errors it was asked to correct
/// ([A2uiEntryKind.sent], [A2uiEntryKind.error]: "error
/// VALIDATION_FAILED", the renderer's errors in the model's reply, the
/// details of an action handler's failure) are for the developer: shown
/// in debug builds only, unless [showDiagnostics] says otherwise. A
/// failure ([A2uiEntryKind.failure]: the model's server unreachable, a bad
/// key, no reply, the session not saved, an action that failed) is the
/// user's to know: always shown.
///
/// ```dart
/// A2uiConversationView(
///   conversation,
///   textBuilder: (context, entry) => ChatBubble(
///     entry.text,
///     mine: entry.kind == A2uiEntryKind.user,
///   ),
/// )
/// ```
final class A2uiConversationView extends StatefulWidget {
  /// The view of [conversation].
  const A2uiConversationView(
    this.conversation, {
    this.textBuilder = defaultText,
    this.padding = const EdgeInsets.all(8),
    this.showDiagnostics = kDebugMode,
    super.key,
  });

  /// What it shows.
  final A2uiConversation conversation;

  /// Draws a text entry.
  final Widget Function(BuildContext context, A2uiEntry entry) textBuilder;

  /// Around the entries.
  final EdgeInsets padding;

  /// Whether the entries of what was sent to the model and of the errors
  /// it was asked to correct are shown: by default in debug builds only
  /// (`kDebugMode`); `true` shows them always, `false` never. A failure is
  /// shown either way.
  final bool showDiagnostics;

  /// A text entry as plain text, the user's to the end.
  static Widget defaultText(BuildContext context, A2uiEntry entry) => Align(
    alignment: entry.kind == A2uiEntryKind.user
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(entry.text),
    ),
  );

  @override
  State<A2uiConversationView> createState() => _A2uiConversationViewState();
}

final class _A2uiConversationViewState extends State<A2uiConversationView> {
  // How near the end the user may leave the view and still be at its end.
  static const _slack = 24.0;

  final _scroll = ScrollController();
  // Whether the view keeps the newest entry in sight.
  var _follow = true;
  var _count = 0;

  @override
  void initState() {
    super.initState();
    widget.conversation.addListener(_changed);
    _count = widget.conversation.entries.length;
    _toEnd();
  }

  @override
  void didUpdateWidget(A2uiConversationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.conversation, widget.conversation)) {
      oldWidget.conversation.removeListener(_changed);
      widget.conversation.addListener(_changed);
      _count = widget.conversation.entries.length;
      _follow = true;
      _toEnd();
    }
  }

  @override
  void dispose() {
    widget.conversation.removeListener(_changed);
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    final entries = widget.conversation.entries;
    // A text the user sent: they look at the end again.
    if (entries.length > _count &&
        entries.skip(_count).any((entry) => entry.kind == A2uiEntryKind.user)) {
      _follow = true;
    }
    _count = entries.length;
    setState(() {});
    _toEnd();
  }

  // After the frame that lays the new entries out.
  void _toEnd() {
    if (_follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jump());
    }
  }

  // When following: to the end of what is laid out.
  void _jump() {
    if (!mounted || !_follow || !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    if (position.pixels < position.maxScrollExtent) {
      position.jumpTo(position.maxScrollExtent);
    }
  }

  // A scroll (the user's, or the view's own to the end) decides whether
  // the view follows; a change of size alone (a surface that grew, the
  // entries laid out further) keeps it at the end.
  bool _scrolled(Notification notification) {
    switch (notification) {
      case ScrollUpdateNotification(depth: 0, :final metrics) ||
          ScrollEndNotification(depth: 0, :final metrics):
        _follow = metrics.pixels >= metrics.maxScrollExtent - _slack;
      case ScrollMetricsNotification(depth: 0):
        _jump();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: _scrolled,
    child: ListView(
      controller: _scroll,
      padding: widget.padding,
      children: [
        for (final entry in widget.conversation.entries)
          if (entry.surface case final surface?)
            A2uiSurface(key: ObjectKey(surface), surface: surface)
          else if (widget.showDiagnostics || !_diagnostic(entry.kind))
            widget.textBuilder(context, entry),
      ],
    ),
  );

  static bool _diagnostic(A2uiEntryKind kind) =>
      kind == A2uiEntryKind.sent || kind == A2uiEntryKind.error;
}
