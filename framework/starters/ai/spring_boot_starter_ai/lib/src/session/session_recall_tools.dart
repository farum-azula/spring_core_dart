import 'dart:convert';

import 'package:spring_boot_starter_ai/src/session/event_filter.dart';
import 'package:spring_boot_starter_ai/src/session/session_advisors.dart';
import 'package:spring_boot_starter_ai/src/session/session_service.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback_provider.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// The tool `conversation_search`: the model searches the session's whole
/// log by keywords, the messages a compaction took out of its view too.
/// The session id comes from the tool context, where the session advisors
/// put it with `sessionIdInToolContext: true` ([SessionAdvisors.of]);
/// without it the tool answers the model with an error text.
///
/// ```dart
/// Future<String?> askWithRecall(
///   ChatClient chat,
///   SessionService sessions,
///   String sessionId,
///   String question,
/// ) => chat
///     .prompt(question)
///     .advisors(
///       SessionAdvisors.of(sessions, sessionIdInToolContext: true),
///       params: SessionAdvisors.session(sessionId),
///     )
///     .tools([SessionRecallTools(sessions)])
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `SessionRecallTools` (`pageSize` 10, `maxTextLength`
/// 1000, its tool's name, description and answers).
final class SessionRecallTools implements ToolCallbackProvider {
  /// The tools on [sessionService].
  SessionRecallTools(
    this.sessionService, {
    this.pageSize = EventQuery.defaultPageSize,
    this.maxTextLength = defaultMaxTextLength,
  }) {
    if (pageSize <= 0 || pageSize > EventQuery.maxPageSize) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'must be between 1 and ${EventQuery.maxPageSize}',
      );
    }
    if (maxTextLength <= 0) {
      throw ArgumentError.value(
        maxTextLength,
        'maxTextLength',
        'must be positive',
      );
    }
  }

  /// The longest text of a result before it is cut to an excerpt.
  static const defaultMaxTextLength = 1000;

  /// The tool's name.
  static const toolName = 'conversation_search';

  /// The sessions.
  final SessionService sessionService;

  /// The matches of a page.
  final int pageSize;

  /// The longest text of a result.
  final int maxTextLength;

  @override
  List<ToolCallback> get toolCallbacks => [_ConversationSearch(this)];

  /// The answer to a search of [query] (keywords separated by commas),
  /// [match] (`any`, the default, or `all`) and [page] in the session of
  /// [context].
  Future<String> conversationSearch(
    String? query, {
    required ToolContext context,
    String? match,
    int? page,
  }) async {
    final sessionId = context.values[SessionMemoryAdvisor.sessionIdContextKey];
    if (sessionId == null || '$sessionId'.trim().isEmpty) {
      return 'Error: conversation_search is unavailable, no session id was '
          'provided in the tool context.';
    }
    final keywords = [
      for (final keyword in (query ?? '').split(','))
        if (keyword.trim().isNotEmpty) keyword.trim(),
    ];
    if (keywords.isEmpty) {
      return 'Error: conversation_search needs at least one keyword.';
    }
    final mode = match == null || match.trim().isEmpty
        ? 'any'
        : match.trim().toLowerCase();
    if (mode != 'any' && mode != 'all') {
      return "Error: match must be 'any' or 'all'.";
    }
    final number = page == null || page < 0 ? 0 : page;
    final EventQuery search;
    try {
      search = EventQuery(
        keywords,
        matchMode: mode == 'all' ? MatchMode.all : MatchMode.any,
        page: number,
        pageSize: pageSize,
      );
    } on ArgumentError catch (error) {
      return 'Error: ${error.message}.';
    }
    final found = await sessionService.searchEvents('$sessionId', search);
    if (found.isEmpty) {
      return number == 0 ? 'No results found.' : 'No more results.';
    }
    return jsonEncode({
      'results': [
        for (final event in found)
          {
            'timestamp': event.timestamp.toIso8601String(),
            'type': event.messageType.name,
            'text': _excerpt(event.message.text, search.keywords),
          },
      ],
      if (found.length == pageSize &&
          (number + 2) * pageSize <= EventQuery.maxMatches)
        'nextPage': number + 1,
    });
  }

  String _excerpt(String text, List<String> keywords) {
    if (text.length <= maxTextLength) {
      return text;
    }
    final matches = [
      for (final keyword in keywords)
        EventQuery.indexOfIgnoreCase(text, keyword),
    ].where((index) => index >= 0);
    final match = matches.isEmpty ? 0 : matches.reduce((a, b) => a < b ? a : b);
    var start = (match - maxTextLength ~/ 4).clamp(
      0,
      text.length - maxTextLength,
    );
    var end = start + maxTextLength;
    if (start > 0 && _isLowSurrogate(text.codeUnitAt(start))) {
      start++;
    }
    if (end < text.length && _isLowSurrogate(text.codeUnitAt(end))) {
      end--;
    }
    return '${start > 0 ? '...' : ''}${text.substring(start, end)}'
        '${end < text.length ? '...' : ''}';
  }

  static bool _isLowSurrogate(int unit) => unit & 0xFC00 == 0xDC00;
}

final class _ConversationSearch implements ToolCallback {
  const _ConversationSearch(this._tools);

  final SessionRecallTools _tools;

  @override
  ToolDefinition get definition => const ToolDefinition(
    name: SessionRecallTools.toolName,
    description:
        'Search the earlier conversation of this session for messages that '
        'contain the given keywords, ignoring case. It also finds messages '
        'that are no longer in your context. Returns one page of matches, '
        "oldest first, as JSON: 'results' with the timestamp, the type and "
        "the text of each message, and 'nextPage' when more matches may "
        'follow. A long text is cut to an excerpt around the keyword.',
    inputSchema: {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      'type': 'object',
      'properties': {
        'query': {
          'type': 'string',
          'description':
              'One or more keywords, separated by commas. Each keyword is '
              "matched as literal text, so 'invoice, refund' looks for two "
              "words and 'invoice refund' for that exact phrase.",
        },
        'match': {
          'type': 'string',
          'description':
              "'any' (the default): a message matches when it contains one "
              "of the keywords. 'all': it must contain every keyword.",
        },
        'page': {
          'type': 'integer',
          'description':
              'The page of matches, starting at 0. Omit it for the first '
              'page.',
        },
      },
      'required': ['query'],
      'additionalProperties': false,
    },
  );

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  Future<String> call(String arguments, [ToolContext? context]) async {
    final input = switch (jsonDecode(arguments.isEmpty ? '{}' : arguments)) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    return await _tools.conversationSearch(
      switch (input['query']) {
        final String query => query,
        _ => null,
      },
      match: switch (input['match']) {
        final String match => match,
        _ => null,
      },
      page: switch (input['page']) {
        final num page => page.toInt(),
        _ => null,
      },
      context: context ?? const ToolContext({}),
    );
  }
}
