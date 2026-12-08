/// Tidies the text a reader extracted from a page (of a PDF, of a
/// document a parser read): blank lines collapsed, the top and bottom
/// lines (a running header, a page number) deleted after the first pages,
/// the text aligned to the left.
///
/// ```dart
/// // The running header and the page number of every page but the cover
/// // (page 0) deleted.
/// const pageFormatter = ExtractedTextFormatter(
///   numberOfTopTextLinesToDelete: 1,
///   numberOfBottomTextLinesToDelete: 1,
///   numberOfTopPagesToSkipBeforeDelete: 1,
/// );
///
/// List<String> tidyPages(List<String> pages) => [
///   for (final (number, page) in pages.indexed)
///     pageFormatter.format(page, number),
/// ];
/// ```
///
/// Spring AI (Java): `ExtractedTextFormatter` (its builder's settings
/// are the named arguments here; the line separator is `\n` unless given,
/// where Java's is the system's).
final class ExtractedTextFormatter {
  /// The formatter of these settings; each is off (0, `false`) unless
  /// given.
  const ExtractedTextFormatter({
    this.leftAlignment = false,
    this.numberOfTopPagesToSkipBeforeDelete = 0,
    this.numberOfTopTextLinesToDelete = 0,
    this.numberOfBottomTextLinesToDelete = 0,
    this.lineSeparator = '\n',
  });

  /// The formatter that only collapses blank lines.
  ///
  /// Spring AI (Java): `ExtractedTextFormatter.defaults()`.
  static const defaults = ExtractedTextFormatter();

  /// Whether every line is aligned to the left (its leading spaces and
  /// repeated spaces removed).
  final bool leftAlignment;

  /// The first pages whose top and bottom lines are kept.
  final int numberOfTopPagesToSkipBeforeDelete;

  /// The lines deleted from the top of a page.
  final int numberOfTopTextLinesToDelete;

  /// The lines deleted from the bottom of a page.
  final int numberOfBottomTextLinesToDelete;

  /// What separates the lines that are deleted.
  final String lineSeparator;

  /// [pageText], the page [pageNumber] (from 0; the first unless given),
  /// formatted: blank lines collapsed, its top and bottom lines deleted
  /// from the page [numberOfTopPagesToSkipBeforeDelete] on, aligned to the
  /// left with [leftAlignment].
  ///
  /// Spring AI (Java): `format(String)`, `format(String, int)`.
  String format(String pageText, [int pageNumber = 0]) {
    var text = trimAdjacentBlankLines(pageText);
    if (pageNumber >= numberOfTopPagesToSkipBeforeDelete) {
      text = deleteTopTextLines(
        text,
        numberOfTopTextLinesToDelete,
        lineSeparator,
      );
      text = deleteBottomTextLines(
        text,
        numberOfBottomTextLinesToDelete,
        lineSeparator,
      );
    }
    if (leftAlignment) {
      text = alignToLeft(text);
    }
    return text;
  }

  /// [pageText] with each run of blank lines (lines of spaces too) made
  /// one blank line.
  static String trimAdjacentBlankLines(String pageText) => _collapseBlankLines(
    pageText.replaceAll(_spacesLine, '\n'),
    keepFirstOfRun: true,
  );

  /// [pageText] aligned to the left: each line's leading spaces, its
  /// trailing spaces and its repeated spaces removed, and its blank lines.
  static String alignToLeft(String pageText) => _collapseBlankLines(
    pageText.replaceAll(_leftAligned, ''),
    keepFirstOfRun: false,
  );

  /// [pageText] without its last [numberOfLines] lines, the lines cut at
  /// [lineSeparator]; a blank text as it is.
  static String deleteBottomTextLines(
    String pageText,
    int numberOfLines,
    String lineSeparator,
  ) {
    if (pageText.trim().isEmpty) {
      return pageText;
    }
    var lineCount = 0;
    var truncateIndex = pageText.length;
    var nextTruncateIndex = truncateIndex;
    while (lineCount < numberOfLines && nextTruncateIndex >= 0) {
      nextTruncateIndex = truncateIndex - 1 < 0
          ? -1
          : pageText.lastIndexOf(lineSeparator, truncateIndex - 1);
      truncateIndex = nextTruncateIndex < 0 ? truncateIndex : nextTruncateIndex;
      lineCount++;
    }
    return pageText.substring(0, truncateIndex);
  }

  /// [pageText] without its first [numberOfLines] lines, the lines cut at
  /// [lineSeparator] (the text then starts with the separator); a blank
  /// text as it is.
  static String deleteTopTextLines(
    String pageText,
    int numberOfLines,
    String lineSeparator,
  ) {
    if (pageText.trim().isEmpty) {
      return pageText;
    }
    var lineCount = 0;
    var truncateIndex = 0;
    var nextTruncateIndex = truncateIndex;
    while (lineCount < numberOfLines && nextTruncateIndex >= 0) {
      nextTruncateIndex = truncateIndex + 1 > pageText.length
          ? -1
          : pageText.indexOf(lineSeparator, truncateIndex + 1);
      truncateIndex = nextTruncateIndex < 0 ? truncateIndex : nextTruncateIndex;
      lineCount++;
    }
    return pageText.substring(truncateIndex);
  }

  static final _spacesLine = RegExp(r'^ *\n', multiLine: true);
  static final _leftAligned = RegExp(r'^ *| +(?= |$)', multiLine: true);

  // [text] with each run of blank lines (no character before the line
  // break) cut to its first line ([keepFirstOfRun]) or removed; a blank
  // line that ends the text is kept. One scan, as Spring AI's (a pattern
  // of repeated groups would recurse once per line).
  static String _collapseBlankLines(
    String text, {
    required bool keepFirstOfRun,
  }) {
    final result = StringBuffer();
    var previousBlank = false;
    var lineStart = 0;
    while (lineStart < text.length) {
      var terminator = lineStart;
      while (terminator < text.length &&
          text[terminator] != '\n' &&
          text[terminator] != '\r') {
        terminator++;
      }
      var lineEnd = terminator;
      if (terminator < text.length) {
        lineEnd =
            text[terminator] == '\r' &&
                terminator + 1 < text.length &&
                text[terminator + 1] == '\n'
            ? terminator + 2
            : terminator + 1;
      }
      final blank = terminator == lineStart;
      final kept =
          !blank ||
          lineEnd == text.length ||
          (keepFirstOfRun && !previousBlank);
      if (kept) {
        result.write(text.substring(lineStart, lineEnd));
      }
      previousBlank = blank;
      lineStart = lineEnd;
    }
    return '$result';
  }
}
