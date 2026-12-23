/// Several decorations painted on one box.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Paints [layers] over one another on one box, the first at the bottom.
///
/// A CSS box draws its shadows, its background layers, its border and its
/// outline in one box (css-backgrounds-3 2, CSS 2.1 appendix E), and a
/// [BoxDecoration] holds one background and one uniform or rectangular border,
/// so a box of several was as many `DecoratedBox`es, one inside the other.
/// This is the same picture in one:
///
/// ```dart
/// DecoratedBox(
///   decoration: LayeredDecoration([
///     BoxDecoration(color: Color(0xFFFFFFFF)),
///     BoxDecoration(gradient: sheen),
///     DashedBorder(...),
///   ]),
///   child: child,
/// )
/// ```
///
/// Two of as many layers are interpolated layer by layer, as the nested boxes
/// were each on its own.
class LayeredDecoration extends Decoration {
  /// Paints [layers] bottom to top.
  const LayeredDecoration(this.layers);

  /// The decorations, the bottom one first.
  final List<Decoration> layers;

  /// The room a `Container` keeps clear of its content for the layers' borders:
  /// on each side the widest of them, since all are drawn on the one box. Where
  /// some layers state their sides by the text's direction and others left and
  /// right, which is wider is not known before the direction is, and the two
  /// kinds are added.
  @override
  EdgeInsetsGeometry get padding {
    var sides = EdgeInsets.zero;
    var directional = EdgeInsetsDirectional.zero;
    EdgeInsetsGeometry other = EdgeInsets.zero;
    for (final layer in layers) {
      switch (layer.padding) {
        case final EdgeInsets p:
          sides = EdgeInsets.fromLTRB(
            math.max(sides.left, p.left),
            math.max(sides.top, p.top),
            math.max(sides.right, p.right),
            math.max(sides.bottom, p.bottom),
          );
        case final EdgeInsetsDirectional p:
          directional = EdgeInsetsDirectional.fromSTEB(
            math.max(directional.start, p.start),
            math.max(directional.top, p.top),
            math.max(directional.end, p.end),
            math.max(directional.bottom, p.bottom),
          );
        case final p:
          other = other.add(p);
      }
    }
    if (directional == EdgeInsetsDirectional.zero && other == EdgeInsets.zero) return sides;
    if (sides == EdgeInsets.zero && other == EdgeInsets.zero) return directional;
    return sides.add(directional).add(other);
  }

  @override
  bool get isComplex => layers.any((layer) => layer.isComplex);

  /// The outline of every layer that has one. A layer that is no shape to clip
  /// by (a shadow, a dashed border) adds nothing to it.
  @override
  Path getClipPath(Rect rect, TextDirection textDirection) {
    Path? path;
    for (final layer in layers) {
      final Path own;
      try {
        own = layer.getClipPath(rect, textDirection);
      } on UnsupportedError {
        continue;
      }
      path = path == null ? own : Path.combine(PathOperation.union, path, own);
    }
    return path ?? super.getClipPath(rect, textDirection);
  }

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      layers.any((layer) => layer.hitTest(size, position, textDirection: textDirection));

  @override
  LayeredDecoration? lerpFrom(Decoration? a, double t) => switch (a) {
    null => LayeredDecoration([for (final layer in layers) Decoration.lerp(null, layer, t)!]),
    LayeredDecoration() => _lerp(a, this, t),
    _ => null,
  };

  @override
  LayeredDecoration? lerpTo(Decoration? b, double t) => switch (b) {
    null => LayeredDecoration([for (final layer in layers) Decoration.lerp(layer, null, t)!]),
    LayeredDecoration() => _lerp(this, b, t),
    _ => null,
  };

  static LayeredDecoration? _lerp(LayeredDecoration a, LayeredDecoration b, double t) {
    if (a.layers.length != b.layers.length) return null;
    return LayeredDecoration([for (var i = 0; i < a.layers.length; i++) Decoration.lerp(a.layers[i], b.layers[i], t)!]);
  }

  @override
  bool debugAssertIsValid() => layers.every((layer) => layer.debugAssertIsValid());

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _LayeredPainter([
    for (final layer in layers) onChanged == null ? layer.createBoxPainter() : layer.createBoxPainter(onChanged),
  ], onChanged);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is LayeredDecoration && listEquals(other.layers, layers);

  @override
  int get hashCode => Object.hashAll(layers);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IterableProperty<Decoration>('layers', layers));
  }
}

class _LayeredPainter extends BoxPainter {
  _LayeredPainter(this._painters, super.onChanged);

  final List<BoxPainter> _painters;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    for (final painter in _painters) {
      painter.paint(canvas, offset, configuration);
    }
  }

  @override
  void dispose() {
    for (final painter in _painters) {
      painter.dispose();
    }
    super.dispose();
  }
}
