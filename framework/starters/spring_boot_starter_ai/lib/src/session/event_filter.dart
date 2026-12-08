import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/session/compaction.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';

/// How much of a session's log an [EventFilter] keeps.
///
/// Spring AI (Java): `EventFilter.Window` (`ALL`, `last(n)`).
sealed class EventWindow {
  const EventWindow();

  /// The last [n] events (more than 0), moved back to a turn's start.
  factory EventWindow.last(int n) = LastEvents;

  /// Every event.
  static const EventWindow all = _AllEvents();
}

final class _AllEvents extends EventWindow {
  const _AllEvents();
}

/// The last [n] events of a log.
final class LastEvents extends EventWindow {
  /// The last [n] (more than 0).
  LastEvents(this.n) {
    if (n <= 0) {
      throw ArgumentError.value(n, 'lastN', 'must be greater than 0');
    }
  }

  /// How many.
  final int n;
}

/// Which events of a session's log are read: by message type, by event
/// type, without the synthetic ones, the active view (what the newest
/// compaction left), and the last few.
///
/// ```dart
/// final recent = EventFilter(
///   messageTypes: {MessageType.user, MessageType.assistant},
///   window: EventWindow.last(20),
/// );
/// ```
///
/// Spring AI (Java): `EventFilter` (`all()`, `active()`, `lastN(n)`,
/// `merge`, `matches`, `apply`, `applyWindow`).
final class EventFilter {
  /// The filter; empty sets mean every type.
  EventFilter({
    Set<MessageType>? messageTypes,
    Set<EventType>? eventTypes,
    this.excludeSynthetic = false,
    this.activeView = false,
    this.window = EventWindow.all,
  }) : messageTypes = messageTypes == null || messageTypes.isEmpty
           ? null
           : Set.unmodifiable(messageTypes),
       eventTypes = eventTypes == null || eventTypes.isEmpty
           ? null
           : Set.unmodifiable(eventTypes);

  /// Every event.
  factory EventFilter.all() => EventFilter();

  /// The messages of the active view: what the model is given.
  factory EventFilter.active() =>
      EventFilter(activeView: true, eventTypes: {EventType.message});

  /// The last [n] events.
  factory EventFilter.lastN(int n) => EventFilter(window: EventWindow.last(n));

  /// The message types kept, or `null` for all.
  final Set<MessageType>? messageTypes;

  /// The event types kept, or `null` for all.
  final Set<EventType>? eventTypes;

  /// Whether the framework's own events (summaries) are left out.
  final bool excludeSynthetic;

  /// Whether only what the newest compaction left is read.
  final bool activeView;

  /// How much is kept.
  final EventWindow window;

  /// This filter with [other]'s settings over it: its types and window
  /// when it sets them, either's [excludeSynthetic] and [activeView].
  EventFilter merge(EventFilter other) => EventFilter(
    messageTypes: other.messageTypes ?? messageTypes,
    eventTypes: other.eventTypes ?? eventTypes,
    excludeSynthetic: other.excludeSynthetic || excludeSynthetic,
    activeView: other.activeView || activeView,
    window: other.window is _AllEvents ? window : other.window,
  );

  /// This filter with another [window].
  EventFilter withWindow(EventWindow window) => EventFilter(
    messageTypes: messageTypes,
    eventTypes: eventTypes,
    excludeSynthetic: excludeSynthetic,
    activeView: activeView,
    window: window,
  );

  /// Whether [event] passes the type and synthetic checks.
  bool matches(SessionEvent event) {
    if (excludeSynthetic && event.isSynthetic) {
      return false;
    }
    if (eventTypes case final types? when !types.contains(event.type)) {
      return false;
    }
    return switch (messageTypes) {
      null => true,
      final types => event.hasMessage && types.contains(event.messageType),
    };
  }

  /// The events of [events] (a whole log, oldest first) this filter keeps.
  List<SessionEvent> apply(List<SessionEvent> events) => applyWindow([
    for (final event
        in activeView ? CompactionBoundary.project(events) : events)
      if (matches(event)) event,
  ]);

  /// The last of [matched] by [window]: moved back to the user message
  /// that starts the turn, so no turn is cut in the middle (when messages
  /// are read).
  List<SessionEvent> applyWindow(List<SessionEvent> matched) {
    if (window case LastEvents(:final n) when matched.length > n) {
      var from = matched.length - n;
      if (!matched[from].isTurnStart &&
          (eventTypes == null || eventTypes!.contains(EventType.message))) {
        for (var i = from - 1; i >= 0; i--) {
          if (matched[i].isTurnStart) {
            from = i;
            break;
          }
        }
      }
      return List.unmodifiable(matched.sublist(from));
    }
    return List.unmodifiable(matched);
  }
}

/// Whether a session search needs [EventQuery.keywords] all or any.
///
/// Spring AI (Java): `EventQuery.MatchMode`.
enum MatchMode {
  /// One of them.
  any,

  /// Every one.
  all,
}

/// A keyword search of a session's messages: the conversation's own
/// (not the synthetic ones), case ignored, oldest first, a page at a time.
///
/// Spring AI (Java): `EventQuery` (`DEFAULT_PAGE_SIZE` 10, `MAX_PAGE_SIZE`
/// 100, `MAX_MATCHES` 1000, `MAX_KEYWORDS` 20, `MAX_KEYWORD_LENGTH` 200).
final class EventQuery {
  /// The search of [keywords] (blank ones dropped, at least one left).
  EventQuery(
    List<String> keywords, {
    this.matchMode = MatchMode.any,
    Set<MessageType>? messageTypes,
    DateTime? since,
    this.page = 0,
    this.pageSize = defaultPageSize,
  }) : keywords = List.unmodifiable({
         for (final keyword in keywords)
           if (keyword.trim().isNotEmpty) keyword.trim(),
       }),
       messageTypes = messageTypes == null || messageTypes.isEmpty
           ? null
           : Set.unmodifiable(messageTypes),
       since = since == null
           ? null
           : DateTime.fromMicrosecondsSinceEpoch(
               since.microsecondsSinceEpoch,
               isUtc: true,
             ) {
    if (this.keywords.isEmpty) {
      throw ArgumentError(
        'keywords must hold at least one keyword that is not blank',
      );
    }
    if (this.keywords.length > maxKeywords) {
      throw ArgumentError('keywords must hold at most $maxKeywords keywords');
    }
    if (this.keywords.any((k) => k.length > maxKeywordLength)) {
      throw ArgumentError(
        'a keyword must be at most $maxKeywordLength characters long',
      );
    }
    if (this.keywords.any((k) => k.contains('\x00'))) {
      throw ArgumentError('a keyword must not hold a NUL character');
    }
    if (page < 0) {
      throw ArgumentError.value(page, 'page', 'must not be negative');
    }
    if (pageSize <= 0 || pageSize > maxPageSize) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'must be between 1 and $maxPageSize',
      );
    }
    if ((page + 1) * pageSize > maxMatches) {
      throw ArgumentError(
        'page $page is beyond the first $maxMatches matches a search reads',
      );
    }
  }

  /// The search of one [keyword].
  factory EventQuery.keyword(String keyword) => EventQuery([keyword]);

  /// The matches of a page unless given.
  static const defaultPageSize = 10;

  /// The most matches of a page.
  static const maxPageSize = 100;

  /// The most matches a search reads.
  static const maxMatches = 1000;

  /// The most keywords.
  static const maxKeywords = 20;

  /// The longest keyword.
  static const maxKeywordLength = 200;

  /// The keywords, trimmed, each once.
  final List<String> keywords;

  /// Whether a message needs all of them or one.
  final MatchMode matchMode;

  /// The message types searched, or `null` for all.
  final Set<MessageType>? messageTypes;

  /// The oldest time searched (to the microsecond), or `null`.
  final DateTime? since;

  /// The page, from 0.
  final int page;

  /// The matches of a page.
  final int pageSize;

  /// How many matches are read for this page.
  int get limit => (page + 1) * pageSize;

  /// Whether [event] is a match: a conversation message of the types
  /// asked, not before [since], with the keywords.
  bool matches(SessionEvent event) {
    if (event.type != EventType.message ||
        !event.hasMessage ||
        event.isSynthetic) {
      return false;
    }
    if (messageTypes case final types?
        when !types.contains(event.messageType)) {
      return false;
    }
    if (since case final since? when event.timestamp.isBefore(since)) {
      return false;
    }
    final text = event.message.text;
    bool found(String keyword) => indexOfIgnoreCase(text, keyword) >= 0;
    return matchMode == MatchMode.all
        ? keywords.every(found)
        : keywords.any(found);
  }

  /// Where [keyword] is in [text], case ignored, or -1.
  static int indexOfIgnoreCase(String text, String keyword) =>
      text.toLowerCase().indexOf(keyword.toLowerCase());

  /// This query's page of [events] (a whole log, oldest first).
  List<SessionEvent> apply(List<SessionEvent> events) {
    final found = <SessionEvent>[];
    for (final event in events) {
      if (matches(event)) {
        found.add(event);
        if (found.length == limit) {
          break;
        }
      }
    }
    return pageOf(found);
  }

  /// This query's page of [matches].
  List<SessionEvent> pageOf(List<SessionEvent> matches) {
    final from = page * pageSize;
    if (from >= matches.length) {
      return const [];
    }
    final to = from + pageSize < matches.length
        ? from + pageSize
        : matches.length;
    return List.unmodifiable(matches.sublist(from, to));
  }
}

/// Whether a message is written to a session's log.
///
/// Spring AI (Java): `MessageFilter` (`all()`, `skipEmptyMessages()`,
/// `byMessageType`, `containsText`, `and`, `or`, `negate`).
abstract interface class MessageFilter {
  /// The filter of [test].
  const factory MessageFilter(bool Function(Message message) test) =
      _MessageFilter;

  /// The messages of [types].
  factory MessageFilter.byMessageType(Set<MessageType> types) {
    if (types.isEmpty) {
      throw ArgumentError('types must not be empty');
    }
    return _MessageFilter((m) => types.contains(m.messageType));
  }

  /// The messages with [keyword] in their text, case ignored.
  factory MessageFilter.containsText(String keyword) {
    if (keyword.trim().isEmpty) {
      throw ArgumentError('keyword must not be blank');
    }
    final lower = keyword.toLowerCase();
    return _MessageFilter((m) => m.text.toLowerCase().contains(lower));
  }

  /// Every message.
  static const MessageFilter all = _MessageFilter(_always);

  /// Every message but an assistant's empty one (no text, no tool calls,
  /// no files).
  static const MessageFilter skipEmptyMessages = _MessageFilter(_notEmpty);

  /// Whether [message] is written.
  bool shouldPersist(Message message);

  /// This filter and [other] both.
  MessageFilter and(MessageFilter other);

  /// This filter or [other].
  MessageFilter or(MessageFilter other);

  /// The opposite of this filter.
  MessageFilter negate();
}

bool _always(Message message) => true;

bool _notEmpty(Message message) =>
    !(message is AssistantMessage &&
        message.text.trim().isEmpty &&
        !message.hasToolCalls &&
        message.media.isEmpty);

final class _MessageFilter implements MessageFilter {
  const _MessageFilter(this._test);

  final bool Function(Message message) _test;

  @override
  bool shouldPersist(Message message) => _test(message);

  @override
  MessageFilter and(MessageFilter other) =>
      _MessageFilter((m) => _test(m) && other.shouldPersist(m));

  @override
  MessageFilter or(MessageFilter other) =>
      _MessageFilter((m) => _test(m) || other.shouldPersist(m));

  @override
  MessageFilter negate() => _MessageFilter((m) => !_test(m));
}
