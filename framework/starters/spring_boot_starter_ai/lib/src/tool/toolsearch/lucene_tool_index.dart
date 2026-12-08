import 'dart:math' as math;

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/tool/toolsearch/tool_index.dart';

/// Tools found by the words of the query, scored as Lucene scores them: a
/// full-text index of each session's tools, their names and descriptions
/// cut into lowercase words, searched with BM25 (`k1` 1.2, `b` 0.75).
///
/// A search scores the query's words and its phrase in the description,
/// and in the name boosted 2 and 4 times, so that a tool named as the
/// query asks comes first; hits below [minScoreThreshold] are dropped
/// (10 results unless the search asks for another number).
///
/// ```dart
/// ChatClient searchingClient(ChatClientBuilder builder) => builder
///     .toolCallingAdvisor(
///       ToolSearchToolCallingAdvisor(toolIndex: LuceneToolIndex()),
///     )
///     .build();
/// ```
///
/// Spring AI (Java): `LuceneToolIndex` (2.0; its `StandardAnalyzer`,
/// `BM25Similarity`, its query, a `minScoreThreshold` of 0.25, `add`,
/// `delete`, `size`, `totalSize`, `close`). Here the index is written in
/// Dart, in memory, without Lucene: the words are cut by Unicode's word
/// rules as `StandardAnalyzer` cuts them (letters and digits joined by
/// `_`, by `.`, `'` or `:` between letters and by `.`, `,` or `;`
/// between digits; each Han ideograph and Hiragana letter a word of its
/// own), and the lengths are exact where Lucene rounds them, so the
/// scores of long descriptions differ from Lucene's a little. What is added is
/// searchable at once (no `commit`).
final class LuceneToolIndex implements ToolIndex {
  /// An empty index keeping the hits that score [minScoreThreshold] or
  /// more.
  LuceneToolIndex({this.minScoreThreshold = defaultMinScoreThreshold});

  /// The lowest score kept unless another is given.
  static const defaultMinScoreThreshold = 0.25;

  static const _defaultMaxResults = 10;
  static const _k1 = 1.2;
  static const _b = 0.75;
  static const _namePhraseBoost = 4.0;
  static const _nameTermsBoost = 2.0;
  static const _log = SpringLog('spring.ai.tool.search');

  /// The lowest score of a hit kept.
  final double minScoreThreshold;

  final _sessions = <String, List<_IndexedTool>>{};
  var _counter = 0;

  @override
  Future<void> indexTools(String sessionId, List<ToolReference> tools) async {
    for (final tool in tools) {
      add(sessionId, '${_counter++}', tool.toolName, tool.summary);
    }
  }

  /// Adds the tool [toolName] doing [toolDescription] to the index of
  /// [sessionId], under [id].
  void add(
    String sessionId,
    String id,
    String toolName,
    String toolDescription,
  ) => (_sessions[sessionId] ??= []).add(
    _IndexedTool(
      id,
      toolName,
      toolDescription,
      _Field(analyze(toolName)),
      _Field(analyze(toolDescription)),
    ),
  );

  /// Removes the tool of [id] from the index of [sessionId].
  void delete(String sessionId, String id) =>
      _sessions[sessionId]?.removeWhere((tool) => tool.id == id);

  @override
  Future<void> clearIndex(String sessionId) async =>
      _sessions.remove(sessionId);

  /// How many tools the index of [sessionId] holds.
  int size(String sessionId) => _sessions[sessionId]?.length ?? 0;

  /// How many tools every session's index holds.
  int get totalSize =>
      _sessions.values.fold(0, (total, tools) => total + tools.length);

  /// Removes every session's index.
  void close() => _sessions.clear();

  @override
  Future<ToolSearchResponse> search(ToolSearchRequest request) async {
    if (request.sessionId.trim().isEmpty) {
      _log.warning(
        'No sessionId provided in ToolSearchRequest, returning empty results',
      );
      return ToolSearchResponse();
    }
    final tools = _sessions[request.sessionId];
    if (tools == null) {
      _log.debug('No index found for session: ${request.sessionId}');
      return ToolSearchResponse();
    }
    final terms = analyze(request.query);
    final found = <ToolReference>[];
    if (terms.isNotEmpty) {
      final names = _Statistics([for (final tool in tools) tool.name]);
      final descriptions = _Statistics([
        for (final tool in tools) tool.description,
      ]);
      final scored = <(int, double)>[];
      for (final (index, tool) in tools.indexed) {
        final score =
            descriptions.phraseScore(tool.description, terms) +
            descriptions.termsScore(tool.description, terms) +
            _namePhraseBoost * names.phraseScore(tool.name, terms) +
            _nameTermsBoost * names.termsScore(tool.name, terms);
        if (score > 0) {
          scored.add((index, score));
        }
      }
      scored.sort(
        (a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1),
      );
      final maxResults = switch (request.maxResults) {
        final max? when max > 0 => max,
        _ => _defaultMaxResults,
      };
      for (final (index, score) in scored.take(maxResults)) {
        if (score >= minScoreThreshold) {
          found.add(
            ToolReference(
              toolName: tools[index].toolName,
              summary: tools[index].toolDescription,
              relevanceScore: score,
            ),
          );
        }
      }
    }
    return ToolSearchResponse(
      toolReferences: found,
      totalMatches: found.length,
      searchMetadata: SearchMetadata(
        searchType: 'LuceneToolIndex',
        query: request.query,
      ),
    );
  }

  /// The words of [text], lowercase, as `StandardAnalyzer` cuts them.
  static List<String> analyze(String text) {
    final words = <String>[];
    final runes = text.runes.toList();
    var i = 0;
    while (i < runes.length) {
      final rune = runes[i];
      if (_isIdeographic(rune)) {
        words.add(String.fromCharCode(rune));
        i++;
        continue;
      }
      if (!_isWordRune(rune)) {
        i++;
        continue;
      }
      final start = i;
      i++;
      while (i < runes.length) {
        final current = runes[i];
        if (_isIdeographic(current)) {
          break;
        }
        if (_isWordRune(current)) {
          i++;
          continue;
        }
        if (i + 1 < runes.length &&
            _joins(runes[i - 1], current, runes[i + 1])) {
          i += 2;
          continue;
        }
        break;
      }
      words.add(String.fromCharCodes(runes.sublist(start, i)).toLowerCase());
    }
    return words;
  }

  static final _letter = RegExp(r'[\p{L}\p{M}]', unicode: true);
  static final _digit = RegExp(r'\p{N}', unicode: true);
  static final _connector = RegExp(r'\p{Pc}', unicode: true);
  static final _ideograph = RegExp(
    r'[\p{Script=Han}\p{Script=Hiragana}]',
    unicode: true,
  );

  static bool _isLetter(int rune) => rune < 0x80
      ? (rune >= 0x61 && rune <= 0x7A) || (rune >= 0x41 && rune <= 0x5A)
      : _letter.hasMatch(String.fromCharCode(rune));

  static bool _isDigit(int rune) => rune < 0x80
      ? rune >= 0x30 && rune <= 0x39
      : _digit.hasMatch(String.fromCharCode(rune));

  static bool _isWordRune(int rune) =>
      _isLetter(rune) ||
      _isDigit(rune) ||
      (rune < 0x80
          ? rune == 0x5F
          : _connector.hasMatch(String.fromCharCode(rune)));

  static bool _isIdeographic(int rune) =>
      rune > 0x2E7F && _ideograph.hasMatch(String.fromCharCode(rune));

  // Whether [middle] between [before] and [after] keeps one word: `.`,
  // `'` and `:` between letters (`can't`, `e.g`), `.`, `,`, `;` and `'`
  // between digits (`3.14`, `1,000`).
  static bool _joins(int before, int middle, int after) {
    final mark = String.fromCharCode(middle);
    if (_isLetter(before) && _isLetter(after)) {
      return const {"'", '.', ':', '·', '’', '‘'}.contains(mark);
    }
    if (_isDigit(before) && _isDigit(after)) {
      return const {"'", '.', ',', ';', '’'}.contains(mark);
    }
    return false;
  }
}

/// A tool as the index holds it.
final class _IndexedTool {
  _IndexedTool(
    this.id,
    this.toolName,
    this.toolDescription,
    this.name,
    this.description,
  );

  final String id;
  final String toolName;
  final String toolDescription;
  final _Field name;
  final _Field description;
}

/// A field's words: how many times each is there and where.
final class _Field {
  _Field(List<String> words) : length = words.length {
    for (final (position, word) in words.indexed) {
      (positions[word] ??= []).add(position);
    }
  }

  final int length;
  final positions = <String, List<int>>{};

  int frequency(String term) => positions[term]?.length ?? 0;

  // How many times [terms] are there one after another.
  int phraseFrequency(List<String> terms) {
    final first = positions[terms.first];
    if (first == null) {
      return 0;
    }
    var count = 0;
    for (final start in first) {
      var matches = true;
      for (var k = 1; k < terms.length && matches; k++) {
        matches = positions[terms[k]]?.contains(start + k) ?? false;
      }
      if (matches) {
        count++;
      }
    }
    return count;
  }
}

/// The BM25 statistics of one field over a session's tools.
final class _Statistics {
  _Statistics(this.fields)
    : averageLength = fields.isEmpty
          ? 1
          : fields.fold(0, (total, field) => total + field.length) /
                fields.length;

  final List<_Field> fields;
  final double averageLength;
  final _idfs = <String, double>{};

  double _idf(String term) => _idfs[term] ??= () {
    final count = fields.where((field) => field.frequency(term) > 0).length;
    return math.log(1 + (fields.length - count + 0.5) / (count + 0.5));
  }();

  double _score(_Field field, double idf, int frequency) {
    if (frequency == 0) {
      return 0;
    }
    final norm =
        LuceneToolIndex._k1 *
        (1 -
            LuceneToolIndex._b +
            LuceneToolIndex._b * field.length / averageLength);
    return idf * frequency / (frequency + norm);
  }

  // A term query of each term, their scores added: Lucene's boolean
  // query of SHOULD clauses (one term is one term query).
  double termsScore(_Field field, List<String> terms) {
    var score = 0.0;
    for (final term in terms) {
      score += _score(field, _idf(term), field.frequency(term));
    }
    return score;
  }

  // The phrase of [terms] (one term is a term query): its idf the sum of
  // the terms'.
  double phraseScore(_Field field, List<String> terms) {
    if (terms.length == 1) {
      return _score(field, _idf(terms.single), field.frequency(terms.single));
    }
    var idf = 0.0;
    for (final term in terms) {
      idf += _idf(term);
    }
    return _score(field, idf, field.phraseFrequency(terms));
  }
}
