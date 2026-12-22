/// An inline box's background and border on every line it is on.
library;

import 'package:flutter/rendering.dart';

/// The text of an INLINE box that paints a frame -- a background, a border
/// -- round what it holds, where a line may break inside it: a `<code>`
/// chip of two words, a padded link, a ruled label in CJK.
///
/// CSS lays such a box out as text on the paragraph's lines (CSS 2.1 8.1,
/// 10.3.1, 10.6.1, 10.8.1): across, its margin, border and padding are room
/// before its first letter and after its last, which the span's own text
/// holds -- css_box's `edgeSpan`, at either end of [children]; down they
/// take no room, and the border and padding stand out over and under the
/// CONTENT AREA, the font's ascent above each line's baseline and its
/// descent below it ([ascent], [descent]).
///
/// BROKEN OVER LINES, the box is one fragment on each line (css-break-3
/// 5.4, `box-decoration-break: slice`): the first has the box's start
/// side, the last its end side, and the frame is painted as if the
/// fragments were set end to end and then cut apart -- a border is only on
/// the sides a fragment has, and a corner rounded only where the whole box
/// has it. A `FloatText` paints them, each line's under its text.
///
/// The span lays out and paints its text as the [TextSpan] it is.
class InlineFrameSpan extends TextSpan {
  const InlineFrameSpan({
    required this.decoration,
    this.insets = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    required this.ascent,
    required this.descent,
    super.text,
    super.children,
    super.style,
    super.locale,
  });

  /// The background and the border, painted over each fragment's border
  /// box.
  final Decoration decoration;

  /// The border and the padding: how far the border box stands out from
  /// the content area over it and under it. The room they take across is
  /// the span's own text; only [EdgeInsets.top] and [EdgeInsets.bottom]
  /// are read.
  final EdgeInsets insets;

  /// The margin across, which the room at the span's ends holds too and
  /// which paints nothing: the first fragment's border box starts
  /// [EdgeInsets.left] after the span's first letter, and the last one's
  /// ends [EdgeInsets.right] before its last.
  final EdgeInsets margin;

  /// The content area: how far it reaches above a line's baseline and
  /// below it.
  final double ascent, descent;

  // Only the frame differs: the paragraph is painted again, not laid out
  // again.
  @override
  RenderComparison compareTo(InlineSpan other) {
    final result = super.compareTo(other);
    if (result == RenderComparison.paint || result == RenderComparison.layout) return result;
    final o = other as InlineFrameSpan;
    return o.decoration == decoration &&
            o.insets == insets &&
            o.margin == margin &&
            o.ascent == ascent &&
            o.descent == descent
        ? result
        : RenderComparison.paint;
  }

  @override
  bool operator ==(Object other) =>
      other is InlineFrameSpan &&
      super == other &&
      other.decoration == decoration &&
      other.insets == insets &&
      other.margin == margin &&
      other.ascent == ascent &&
      other.descent == descent;

  @override
  int get hashCode => Object.hash(super.hashCode, decoration, insets, margin, ascent, descent);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Decoration>('decoration', decoration))
      ..add(DiagnosticsProperty<EdgeInsets>('insets', insets))
      ..add(DiagnosticsProperty<EdgeInsets>('margin', margin))
      ..add(DoubleProperty('ascent', ascent))
      ..add(DoubleProperty('descent', descent));
  }
}
