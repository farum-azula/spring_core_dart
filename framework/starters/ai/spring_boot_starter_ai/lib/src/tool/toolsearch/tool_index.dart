import 'dart:convert';

import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_definition.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_metadata.dart';

/// A tool as an index knows it: its name, what it does, and how well it
/// matched a search.
///
/// Spring AI (Java): `ToolReference`.
final class ToolReference {
  /// The tool [toolName] doing [summary].
  const ToolReference({
    required this.toolName,
    required this.summary,
    this.relevanceScore,
  });

  /// The tool's name.
  final String toolName;

  /// What it does: its description.
  final String summary;

  /// How well it matched, or `null`.
  final double? relevanceScore;

  @override
  String toString() => 'ToolReference($toolName)';
}

/// A search of a session's tools.
///
/// Spring AI (Java): `ToolSearchRequest`.
final class ToolSearchRequest {
  /// The search of [query] among the tools of [sessionId].
  const ToolSearchRequest(
    this.sessionId,
    this.query, {
    this.maxResults,
    this.categoryFilter,
  });

  /// The session.
  final String sessionId;

  /// What the model looks for.
  final String query;

  /// The most tools found, or `null` for the index's default.
  final int? maxResults;

  /// A category the tools must be of, or `null`.
  final String? categoryFilter;
}

/// How a search was made.
///
/// Spring AI (Java): `ToolSearchResponse.SearchMetadata`.
final class SearchMetadata {
  /// The metadata.
  const SearchMetadata({
    required this.searchType,
    required this.query,
    this.searchTimeMs,
  });

  /// The index's kind.
  final String searchType;

  /// The query.
  final String query;

  /// How long it took, or `null`.
  final int? searchTimeMs;
}

/// The tools a search found, the best first.
///
/// Spring AI (Java): `ToolSearchResponse`.
final class ToolSearchResponse {
  /// The response of [toolReferences].
  ToolSearchResponse({
    List<ToolReference> toolReferences = const [],
    this.totalMatches,
    this.searchMetadata,
  }) : toolReferences = List.unmodifiable(toolReferences);

  /// The tools.
  final List<ToolReference> toolReferences;

  /// How many matched, or `null`.
  final int? totalMatches;

  /// How it was made, or `null`.
  final SearchMetadata? searchMetadata;
}

/// Where a session's tools are found by a model's description of what it
/// needs: by words ([RegexToolIndex]), by meaning (`VectorToolIndex`), by
/// a model's judgment, or the application's own.
///
/// Spring AI (Java): `ToolIndex`.
abstract interface class ToolIndex {
  /// Adds [tools] to the index of [sessionId].
  Future<void> indexTools(String sessionId, List<ToolReference> tools);

  /// The tools of [request]'s session that match it.
  Future<ToolSearchResponse> search(ToolSearchRequest request);

  /// Removes the tools of [sessionId].
  Future<void> clearIndex(String sessionId);
}

/// The tool `toolSearchTool` a model calls to find the tools it needs; it
/// answers the names found, as JSON. The session comes from the tool
/// context ([sessionIdKey]).
///
/// Spring AI (Java): `ToolSearchTool` (`TOOL_SEARCH_TOOL_SESSION_ID_KEY`,
/// its name, description and parameters).
final class ToolSearchTool implements ToolCallback {
  /// The tool searching [toolIndex], at most [maxResults] tools unless the
  /// model asks for another number.
  const ToolSearchTool(this.toolIndex, {this.maxResults});

  /// The tool context key of the session.
  static const sessionIdKey = 'toolSearchToolSessionId';

  /// The tool's name.
  static const toolName = 'toolSearchTool';

  /// The index searched.
  final ToolIndex toolIndex;

  /// The most tools found, or `null` for the index's default.
  final int? maxResults;

  @override
  ToolDefinition get definition => const ToolDefinition(
    name: toolName,
    description:
        'Search for tools in the tool registry to discover capabilities for '
        'completing the current task.\n'
        'Use this when you need functionality not provided by your '
        'currently available tools.\n'
        'The search queries against tool names, descriptions, and parameter '
        'information to find the most relevant tools.\n'
        'Returns references to matching tools which will be expanded into '
        'full definitions you can then invoke.\n',
    inputSchema: {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      'type': 'object',
      'properties': {
        'query': {
          'type': 'string',
          'description':
              'A natural language search query describing the tool '
              'capability you need. Be specific and include relevant '
              'keywords.',
        },
        'maxResults': {
          'type': 'integer',
          'description':
              'Maximum number of tool references to return (1-10). Default '
              'is 5.',
        },
        'categoryFilter': {
          'type': 'string',
          'description':
              'Optional filter to narrow search to a specific tool category.',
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
    final sessionId =
        context?.values[sessionIdKey] ??
        (throw StateError('The tool context has no $sessionIdKey'));
    final input = switch (jsonDecode(arguments.isEmpty ? '{}' : arguments)) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    final found = await toolIndex.search(
      ToolSearchRequest(
        '$sessionId',
        switch (input['query']) {
          final String query => query,
          _ => '',
        },
        maxResults: switch (input['maxResults']) {
          final num max => max.toInt(),
          _ => maxResults,
        },
        categoryFilter: switch (input['categoryFilter']) {
          final String category => category,
          _ => null,
        },
      ),
    );
    return jsonEncode([for (final tool in found.toolReferences) tool.toolName]);
  }
}

/// Tools found by the words of the query: each word (stop words and
/// single letters left out) a case-insensitive pattern, a match in the
/// name worth twice one in the description, an earlier match more.
///
/// Spring AI (Java): `RegexToolIndex` (10 results unless asked, patterns
/// of at most 200 characters, its stop words and scores).
final class RegexToolIndex implements ToolIndex {
  /// An empty index.
  RegexToolIndex();

  static const _defaultMaxResults = 10;
  static const _maxPatternLength = 200;

  static const _stopWords = {
    'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being', //
    'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would', 'could', //
    'should', 'may', 'might', 'must', 'shall', 'can', 'need', 'dare', //
    'ought', 'used', 'to', 'of', 'in', 'for', 'on', 'with', 'at', 'by', //
    'from', 'as', 'into', 'through', 'during', 'before', 'after', 'above', //
    'below', 'between', 'and', 'or', 'but', 'if', 'because', 'until', //
    'while', 'although', 'this', 'that', 'these', 'those', 'what', //
    'which', 'who', 'whom', 'whose', 'i', 'me', 'my', 'we', 'our', 'you', //
    'your', 'he', 'him', 'his', 'she', 'her', 'it', 'its', 'they', 'them', //
    'their', 'all', 'any', 'both', 'each', 'every', 'some', 'no', 'not', //
    'only', 'just', 'also', 'very', 'too', 'so',
  };

  final _sessions = <String, List<ToolReference>>{};

  @override
  Future<void> indexTools(String sessionId, List<ToolReference> tools) async =>
      (_sessions[sessionId] ??= []).addAll(tools);

  @override
  Future<void> clearIndex(String sessionId) async =>
      _sessions.remove(sessionId);

  /// How many tools the index of [sessionId] holds.
  int size(String sessionId) => _sessions[sessionId]?.length ?? 0;

  @override
  Future<ToolSearchResponse> search(ToolSearchRequest request) async {
    final tools = _sessions[request.sessionId];
    if (request.sessionId.trim().isEmpty || tools == null) {
      return ToolSearchResponse();
    }
    final watch = Stopwatch()..start();
    final pattern = RegExp(patternOf(request.query), caseSensitive: false);
    final scored = [
      for (final tool in tools)
        if (_score(pattern, tool) case final score when score > 0)
          (tool, score),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final found = [
      for (final (tool, score) in scored.take(
        request.maxResults ?? _defaultMaxResults,
      ))
        ToolReference(
          toolName: tool.toolName,
          summary: tool.summary,
          relevanceScore: score,
        ),
    ];
    return ToolSearchResponse(
      toolReferences: found,
      totalMatches: found.length,
      searchMetadata: SearchMetadata(
        searchType: 'RegexToolIndex',
        query: request.query,
        searchTimeMs: watch.elapsedMilliseconds,
      ),
    );
  }

  /// The pattern of [query]: its words (without stop words and single
  /// letters, unless nothing else is left) as alternatives, at most 200
  /// characters; everything for an empty query.
  static String patternOf(String query) {
    if (query.trim().isEmpty) {
      return '.*';
    }
    final tokens = [
      for (final token in query.toLowerCase().split(
        RegExp(r'''[\s,;:.!?()\[\]{}"']+'''),
      ))
        if (token.trim().isNotEmpty) token.trim(),
    ];
    var words = {
      for (final token in tokens)
        if (token.length >= 2 && !_stopWords.contains(token))
          RegExp.escape(token),
    }.toList();
    if (words.isEmpty) {
      words = {for (final token in tokens) RegExp.escape(token)}.toList();
    }
    if (words.isEmpty) {
      return '.*';
    }
    var pattern = '(${words.join('|')})';
    while (pattern.length + 4 > _maxPatternLength && words.length > 1) {
      words.removeLast();
      pattern = '(${words.join('|')})';
    }
    return pattern;
  }

  static double _score(RegExp pattern, ToolReference tool) {
    var score = 0.0;
    final inName = pattern.allMatches(tool.toolName).toList();
    if (inName.isNotEmpty) {
      score += 2.0 * inName.length + 1.0 / (1.0 + inName.first.start * 0.1);
    }
    final inSummary = pattern.allMatches(tool.summary).toList();
    if (inSummary.isNotEmpty) {
      score +=
          1.0 * inSummary.length + 0.5 / (1.0 + inSummary.first.start * 0.1);
    }
    return score;
  }
}
