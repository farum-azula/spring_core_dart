import 'package:a2ui_flutter/a2ui_flutter.dart' show A2uiSurface;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_ai/src/a2ui_conversation.dart';

/// The entries of an [A2uiConversation] as a scrolling list, rebuilt as
/// the conversation changes. Each surface is an `A2uiSurface`, keyed by
/// its surface model so it keeps its state (a text field's text, a
/// scroll) while the list around it changes. Every other entry (the
/// user's text, the model's, a failure, and the diagnostics below) is
/// drawn by [textBuilder]. The view knows no design library:
/// [textBuilder] draws the texts, [defaultText] as plain text.
///
/// It follows the conversation: as entries come and the model's text
/// grows, it scrolls to the newest. Once the user scrolls up it stops,
/// so the text that comes does not move what they read; it follows again
/// when they scroll back to the end, or send a text.
///
/// The diagnostics are for whoever builds the app: what was sent to the
/// model ([A2uiEntryKind.sent]: "action SendRating", "error
/// VALIDATION_FAILED"), and the errors it was asked to correct and the
/// details of an action handler's failure ([A2uiEntryKind.error]). They
/// are shown in debug builds only, unless [showDiagnostics] says
/// otherwise. A failure ([A2uiEntryKind.failure]: the model's server
/// unreachable, a bad key, no reply, the session not saved, an action
/// that failed) is the user's to know: always shown.
///
/// The view is a `ListView`: give it a bounded height, such as an
/// `Expanded` in a `Column`.
///
/// ```dart
/// class LibraryChat extends StatelessWidget {
///   const LibraryChat(this.conversation, {super.key});
///
///   final A2uiConversation conversation;
///
///   @override
///   Widget build(BuildContext context) => A2uiConversationView(
///     conversation,
///     padding: const EdgeInsets.all(16),
///     textBuilder: (context, entry) => Align(
///       alignment: entry.kind == A2uiEntryKind.user
///           ? AlignmentDirectional.centerEnd
///           : AlignmentDirectional.centerStart,
///       child: Container(
///         margin: const EdgeInsets.symmetric(vertical: 4),
///         padding: const EdgeInsets.all(12),
///         decoration: BoxDecoration(
///           color: entry.kind == A2uiEntryKind.failure
///               ? const Color(0xFFFFDAD6)
///               : const Color(0xFFEEEEEE),
///           borderRadius: BorderRadius.circular(12),
///         ),
///         child: Text(entry.text),
///       ),
///     ),
///   );
/// }
/// ```
///
/// More: the README's "The view".
final class A2uiConversationView extends StatefulWidget {
  /// The view of [conversation]: its texts drawn by [textBuilder]
  /// ([defaultText] by default), [padding] around the entries
  /// (`EdgeInsets.all(8)` by default), its diagnostics shown as
  /// [showDiagnostics] says (`kDebugMode` by default).
  const A2uiConversationView(
    this.conversation, {
    this.textBuilder = defaultText,
    this.padding = const EdgeInsets.all(8),
    this.showDiagnostics = kDebugMode,
    super.key,
  });

  /// The conversation it shows and listens to. When a rebuild gives the
  /// view another conversation, it shows that one and follows its newest
  /// entry.
  final A2uiConversation conversation;

  /// Draws an entry that is no surface: the user's text, the model's, a
  /// failure, and the diagnostics while they are shown; the entry's
  /// [A2uiEntry.kind] tells which.
  final Widget Function(BuildContext context, A2uiEntry entry) textBuilder;

  /// The padding of the list around the entries.
  final EdgeInsets padding;

  /// Whether the entries of what was sent to the model and of the errors
  /// it was asked to correct are shown: by default in debug builds only
  /// (`kDebugMode`); `true` shows them always, `false` never. A failure is
  /// shown either way.
  final bool showDiagnostics;

  /// The default [textBuilder]: the entry's text as a plain `Text`, the
  /// user's at the end of the line (the right in a left-to-right
  /// language) and every other at its start, 4 pixels above and below.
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
