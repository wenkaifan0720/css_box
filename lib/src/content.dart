/// A box as wide as the narrowest its content can be drawn.
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'dry.dart';
import 'inset.dart' show freshMinIntrinsicWidth;

/// `width: min-content`: as narrow as the box can be without its content
/// overflowing (css-sizing-3 5.1) -- the width of the longest thing in it
/// that cannot be broken.
///
/// The other two ends of the same range already have widgets: `max-content`
/// is what Flutter's own [IntrinsicWidth] asks for, and `fit-content` is
/// `ShrinkWidth`. This is the third.
class MinContentWidth extends SingleChildRenderObjectWidget {
  const MinContentWidth({super.key, super.child});

  @override
  RenderMinContentWidth createRenderObject(BuildContext context) => RenderMinContentWidth();
}

/// The render object behind [MinContentWidth].
class RenderMinContentWidth extends RenderProxyBox with DryLastBaseline, AsksGuarded, PassesBaseline, KeptUnderHatch {
  RenderMinContentWidth([super.child]);

  /// The width the box settles on in [constraints]'s room. A min-content
  /// width is the box's own answer whatever the room is, so a room too
  /// narrow for it is a room the content overflows.
  double _fit(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.minWidth;
    final least = guardedSize(child, () => freshMinIntrinsicWidth(child, double.infinity));
    return constraints.constrainWidth(least.isFinite ? least : 0.0);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      child == null ? 0.0 : guardedSize(child, () => freshMinIntrinsicWidth(child!, height));

  @override
  double computeMaxIntrinsicWidth(double height) => computeMinIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  /// As tall as the child is at the width [performLayout] gives it, however
  /// much wider the room is: asked at the room's width instead, a column of
  /// one word a line answered the height of the one line they would fit on.
  @override
  double computeMaxIntrinsicHeight(double width) =>
      guardedSize(child, () => child?.getMaxIntrinsicHeight(_fit(BoxConstraints(maxWidth: width))) ?? 0.0);

  BoxConstraints _childConstraints(BoxConstraints constraints) => constraints.tighten(width: _fit(constraints));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(guardedSize(child, () => child.getDryLayout(_childConstraints(constraints))));
  }

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) =>
      child == null ? null : dryBaselineOf(child!, _childConstraints(constraints), baseline);

  @override
  double? dryLastBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      child == null ? null : dryLastBaselineOf(child!, _childConstraints(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
  }
}
