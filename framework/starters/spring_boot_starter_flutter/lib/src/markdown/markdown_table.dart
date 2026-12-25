import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter/src/theme/theme_styles.dart';

/// The shape of the header of a [MarkdownView]'s tables: a bean of the
/// application. Without one it is a rectangle.
///
/// The theme says the rest (`styles.table`): the shape is filled with
/// `header`, and is wider than the table by `header-overhang` on both sides.
///
/// ```dart
/// @Component()
/// class RoundHeader() implements MarkdownTableHeaderShape {
///   @override
///   ShapeBorder shapeOf(BuildContext context) => const StadiumBorder();
/// }
/// ```
abstract interface class MarkdownTableHeaderShape {
  /// The shape around the whole header row.
  ShapeBorder shapeOf(BuildContext context);
}

/// How a table of Markdown looks: the theme's `styles.table`.
final class const MarkdownTableStyle._({
  /// The color of the lines (`rule`).
  required final Color rule,

  /// The color of the frame (`border`); the lines' without one.
  final Color? border,

  /// The width of the frame (`border-width`).
  final double borderWidth = 1,

  /// The widest a column grows before its text wraps (`cell-width`).
  final double cellWidth = 280,

  /// Whether a narrower table widens to the view's width (`fill`).
  final bool fill = true,

  /// The room around the text of a cell (`padding`).
  final EdgeInsets padding = const EdgeInsets.all(6),

  /// What the header is filled with (`header`).
  final Color? header,

  /// The color of the header's text (`header-text`).
  final Color? headerText,

  /// How much wider than the table the header is on each side
  /// (`header-overhang`).
  final double headerOverhang = 0,
}) {
  /// Tables of plain lines in the color [rule].
  const new plain(Color rule) : this._(rule: rule);

  /// Reads [values], the theme's `styles.table`; [rule] is the color of the
  /// lines when it has none.
  factory of(StyleValues? values, {required Color rule}) {
    T? read<T>(T Function(StyleValues values) get) {
      if (values == null) {
        return null;
      }
      try {
        return get(values);
      } on StateError {
        return null; // not set, or not of its kind
      }
    }

    return MarkdownTableStyle._(
      rule: read((values) => values.color('rule')) ?? rule,
      border: read((values) => values.color('border')),
      borderWidth: read((values) => values.number('border-width')) ?? 1,
      cellWidth: read((values) => values.number('cell-width')) ?? 280,
      fill: read((values) => values.flag('fill')) ?? true,
      padding:
          read((values) => values.insets('padding')) ?? const EdgeInsets.all(6),
      header: read((values) => values.color('header')),
      headerText: read((values) => values.color('header-text')),
      headerOverhang: read((values) => values.number('header-overhang')) ?? 0,
    );
  }

  /// The room kept around the table for what is painted beyond its cells.
  EdgeInsets get margin {
    final edge = border == null ? 0.0 : borderWidth / 2;
    final side = headerOverhang > edge ? headerOverhang : edge;
    return EdgeInsets.fromLTRB(side, edge, side, edge);
  }

  /// What a scrollbar leaves free around the table's scroll view, so that
  /// it stays inside the frame.
  EdgeInsets get scrollbarInsets =>
      margin + EdgeInsets.all(border == null ? 0 : borderWidth / 2);

  /// The text of a header cell.
  TextStyle get headerStyle =>
      TextStyle(fontWeight: FontWeight.w600, color: headerText);

  /// The lines of a table; [header] when its first row is the header, [last]
  /// when nothing of the table follows it.
  TableBorder lines({
    bool header = true,
    bool last = true,
    required bool shaped,
  }) => border == null && !shaped
      ? TableBorder(
          top: header ? BorderSide(color: rule) : BorderSide.none,
          bottom: BorderSide(color: rule),
          left: BorderSide(color: rule),
          right: BorderSide(color: rule),
          horizontalInside: BorderSide(color: rule),
          verticalInside: BorderSide(color: rule),
        )
      : _FramedTableBorder(
          frame: BorderSide(color: border ?? rule, width: borderWidth),
          rule: BorderSide(color: rule),
          openHeader: header && shaped,
          header: header,
          last: last,
        );

  /// What is behind the header, or `null`.
  Decoration? headerDecoration(ShapeBorder? shape) =>
      shape == null && header == null
      ? null
      : _Overhanging(
          ShapeDecoration(
            color: header,
            shape: shape ?? const RoundedRectangleBorder(),
          ),
          headerOverhang,
        );
}

// The frame of a table and the lines inside it; the header is left out of the
// frame when it has a shape of its own.
final class const _FramedTableBorder({
  required final BorderSide frame,
  required final BorderSide rule,
  required final bool openHeader,
  required final bool header,
  required final bool last,
}) extends TableBorder {
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    required Iterable<double> rows,
    required Iterable<double> columns,
  }) {
    if (openHeader && rows.isEmpty) {
      return;
    }
    final top = openHeader ? rect.top + rows.first : rect.top;
    final body = Rect.fromLTRB(rect.left, top, rect.right, rect.bottom);
    final inside = rule.toPaint();
    for (final row in openHeader ? rows.skip(1) : rows) {
      final y = rect.top + row;
      canvas.drawLine(Offset(body.left, y), Offset(body.right, y), inside);
    }
    for (final column in columns) {
      final x = rect.left + column;
      canvas.drawLine(Offset(x, body.top), Offset(x, body.bottom), inside);
    }
    if (!last) {
      canvas.drawLine(body.bottomLeft, body.bottomRight, inside);
    }
    final outline = Path()
      ..moveTo(body.left, body.bottom)
      ..lineTo(body.left, body.top);
    if (header) {
      outline.lineTo(body.right, body.top);
    } else {
      outline.moveTo(body.right, body.top);
    }
    outline.lineTo(body.right, body.bottom);
    if (header && last) {
      outline.close();
    } else if (last) {
      outline.lineTo(body.left, body.bottom);
    }
    canvas.drawPath(outline, frame.toPaint());
  }

  @override
  bool operator ==(Object other) =>
      other is _FramedTableBorder &&
      other.frame == frame &&
      other.rule == rule &&
      other.openHeader == openHeader &&
      other.header == header &&
      other.last == last;

  @override
  int get hashCode => Object.hash(frame, rule, openHeader, header, last);
}

// A decoration wider than its box by [overhang] on both sides.
final class const _Overhanging(
  final Decoration _decoration,
  final double _overhang,
) extends Decoration {
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _OverhangingPainter(
    _decoration.createBoxPainter(onChanged ?? () {}),
    _overhang,
  );

  @override
  bool operator ==(Object other) =>
      other is _Overhanging &&
      other._decoration == _decoration &&
      other._overhang == _overhang;

  @override
  int get hashCode => Object.hash(_decoration, _overhang);
}

final class _OverhangingPainter(
  final BoxPainter _painter,
  final double _overhang,
) extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size!;
    _painter.paint(
      canvas,
      offset.translate(-_overhang, 0),
      configuration.copyWith(
        size: Size(size.width + _overhang * 2, size.height),
      ),
    );
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }
}
