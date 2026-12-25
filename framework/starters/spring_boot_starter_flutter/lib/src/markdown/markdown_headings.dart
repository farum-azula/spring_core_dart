import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter/src/markdown/markdown_outline.dart';

/// Shows the headings of a [MarkdownView]: a bean of the application.
/// Without one a heading is its text in the theme's style of its level.
///
/// ```dart
/// @Component()
/// class BarHeadings() implements MarkdownHeadingBuilder {
///   @override
///   Widget build(BuildContext context, MarkdownHeadingContent content) =>
///       switch (content.heading.level) {
///         2 => DecoratedBox(
///           decoration: const BoxDecoration(
///             border: Border(left: BorderSide(width: 4)),
///           ),
///           child: Padding(
///             padding: const EdgeInsets.only(left: 12),
///             child: content.text(upperCase: true),
///           ),
///         ),
///         _ => content.text(),
///       };
/// }
/// ```
abstract interface class MarkdownHeadingBuilder {
  /// The widget of one heading. The address's `#anchor` scrolls to it.
  Widget build(BuildContext context, MarkdownHeadingContent content);
}

/// What a [MarkdownHeadingBuilder] shows: the [heading], the ones [before]
/// it on the page, and its [text] with the links and the code in it.
final class MarkdownHeadingContent {
  /// The content of [heading]; [_text] builds its text.
  const MarkdownHeadingContent(
    this._text, {
    required this.heading,
    required this.before,
    required this.style,
  });

  final Widget Function(
    TextStyle style, {
    required TextStyle? codeStyle,
    required bool upperCase,
  })
  _text;

  /// The heading: its level, its plain text and its anchor.
  final MarkdownHeading heading;

  /// The headings above it, from the top of the page.
  final List<MarkdownHeading> before;

  /// The theme's style of its level (`typography` and `styles.heading`).
  final TextStyle style;

  /// The text, in [style] or the heading's own. The code in it
  /// (`` `@Bean` ``) is in the theme's style of inline code, sized to the
  /// heading, with [codeStyle] over it; [upperCase] leaves it as it is.
  Widget text({
    TextStyle? style,
    TextStyle? codeStyle,
    bool upperCase = false,
  }) => _text(
    style ?? this.style,
    codeStyle: codeStyle,
    upperCase: upperCase,
  );
}
