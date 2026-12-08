/// Cleans a model's answer before a converter reads it: removes what a
/// model writes around the value asked for (its reasoning in tags, a
/// markdown code fence, spaces).
///
/// ```dart
/// @Introspected()
/// class Book {
///   Book(this.title, this.author);
///   final String title;
///   final String author;
/// }
///
/// Future<Book> suggestBook(ChatClient chat, ObjectMapper mapper) => chat
///     .prompt('Suggest a book about the sea')
///     .call()
///     .entityWith(
///       BeanOutputConverter<Book>(
///         mapper,
///         textCleaner: const CompositeResponseTextCleaner([
///           WhitespaceCleaner(),
///           MarkdownCodeBlockCleaner(),
///         ]),
///       ),
///     );
/// ```
///
/// Spring AI (Java): `ResponseTextCleaner` (`clean(String)`, which takes
/// and returns `null` too; here a text is never `null`).
abstract interface class ResponseTextCleaner {
  /// [text] without what this cleaner removes.
  String clean(String text);
}

/// Cleaners applied one after another, in order.
///
/// Spring AI (Java): `CompositeResponseTextCleaner` (its builder's
/// `addCleaner` is the list here).
final class CompositeResponseTextCleaner implements ResponseTextCleaner {
  /// The cleaner running [cleaners] in order; none leaves the text as it
  /// is.
  const CompositeResponseTextCleaner([this.cleaners = const []]);

  /// The cleaners, in the order they run.
  final List<ResponseTextCleaner> cleaners;

  @override
  String clean(String text) {
    var result = text;
    for (final cleaner in cleaners) {
      result = cleaner.clean(result);
    }
    return result;
  }
}

/// Removes the spaces and line breaks around the text.
///
/// Spring AI (Java): `WhitespaceCleaner`.
final class WhitespaceCleaner implements ResponseTextCleaner {
  /// The cleaner.
  const WhitespaceCleaner();

  @override
  String clean(String text) => text.trim();
}

/// Removes a markdown code fence around the whole text: a fence with a
/// language on its first line (` ```json `) and the value on the next
/// ones, or a fence on one line (` ```{"a": 1}``` `).
///
/// Spring AI (Java): `MarkdownCodeBlockCleaner`.
final class MarkdownCodeBlockCleaner implements ResponseTextCleaner {
  /// The cleaner.
  const MarkdownCodeBlockCleaner();

  static const _fence = '```';

  @override
  String clean(String text) {
    if (text.isEmpty) {
      return text;
    }
    var result = text.trim();
    if (result.startsWith(_fence) &&
        result.endsWith(_fence) &&
        result.length > 2 * _fence.length) {
      final lineBreak = result.indexOf('\n');
      result = lineBreak >= 0
          ? result.substring(lineBreak + 1)
          : result.substring(_fence.length);
      result = result.substring(0, result.length - _fence.length).trim();
    }
    return result;
  }
}

/// Removes the reasoning a model writes before its answer, in tags:
/// `<thinking>` (Amazon Nova), `<think>` (Qwen, DeepSeek), `<reasoning>`,
/// a ` ```thinking ` block and a `<!-- thinking: -->` comment, with the
/// spaces after them. A text with no `<` and no backtick is returned at
/// once, so it costs nothing as a default for models that write no tags.
///
/// ```dart
/// final RegExp plan = ThinkingTagCleaner.pattern(r'(?s)<plan>.*?</plan>\s*');
///
/// // The defaults and a tag of the application's model.
/// final withPlans = ThinkingTagCleaner(patterns: [plan]);
///
/// // Only the application's tag.
/// final onlyPlans = ThinkingTagCleaner(
///   patterns: [plan],
///   useDefaultPatterns: false,
/// );
/// ```
///
/// Spring AI (Java): `ThinkingTagCleaner` (its default patterns, all case
/// insensitive; the builder's `addPattern` and `withoutDefaultPatterns`
/// are the arguments `patterns` and `useDefaultPatterns` here).
final class ThinkingTagCleaner implements ResponseTextCleaner {
  /// The cleaner of the default patterns, followed by [patterns]; only
  /// [patterns] when [useDefaultPatterns] is `false`. No pattern at all
  /// is an [ArgumentError].
  ThinkingTagCleaner({
    List<RegExp> patterns = const [],
    bool useDefaultPatterns = true,
  }) : _patterns = List.unmodifiable([
         if (useDefaultPatterns) ...defaultPatterns,
         ...patterns,
       ]) {
    if (_patterns!.isEmpty) {
      throw ArgumentError('patterns cannot be empty');
    }
  }

  /// The cleaner of the default patterns, as a constant.
  const ThinkingTagCleaner.defaults() : _patterns = null;

  /// The patterns of the models' tags, every one case insensitive and
  /// matching across lines.
  static final List<RegExp> defaultPatterns = List.unmodifiable([
    pattern(r'<thinking>.*?</thinking>\s*', dotAll: true),
    pattern(r'<think>.*?</think>\s*', dotAll: true),
    pattern(r'<reasoning>.*?</reasoning>\s*', dotAll: true),
    pattern(r'```thinking.*?```\s*', dotAll: true),
    pattern(r'<!--\s*thinking:.*?-->\s*', dotAll: true),
  ]);

  /// The case insensitive pattern of [source], as Spring AI compiles a
  /// pattern given as text; [dotAll] makes `.` match a line break. A
  /// Java flag group at its start (`(?s)`, `(?i)`, `(?m)`) is read as
  /// the flags, Dart's patterns having no inline flags.
  static RegExp pattern(String source, {bool dotAll = false}) {
    var body = source;
    var multiLine = false;
    var allLines = dotAll;
    final flags = RegExp(r'^\(\?([ims]+)\)').firstMatch(source);
    if (flags != null) {
      body = source.substring(flags.end);
      final letters = flags.group(1)!;
      multiLine = letters.contains('m');
      allLines = allLines || letters.contains('s');
    }
    return RegExp(
      body,
      caseSensitive: false,
      multiLine: multiLine,
      dotAll: allLines,
    );
  }

  final List<RegExp>? _patterns;

  /// The patterns removed, in order.
  List<RegExp> get patterns => _patterns ?? defaultPatterns;

  @override
  String clean(String text) {
    if (text.isEmpty || (!text.contains('<') && !text.contains('`'))) {
      return text;
    }
    var result = text;
    for (final pattern in patterns) {
      result = result.replaceAll(pattern, '');
    }
    return result;
  }
}
