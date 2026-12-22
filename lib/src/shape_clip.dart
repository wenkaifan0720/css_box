/// `clip-path: polygon(...)`, read off the box it cuts at the size it is
/// laid out at.
library;

import 'package:flutter/widgets.dart';

/// A point of a `clip-path` shape: a length in px plus a share of the
/// box along each axis (css-shapes-1 3.1: a `<length-percentage>` of the
/// reference box's width across and its height down). `100%
/// calc(100% - 24px)` is `ClipPoint(xShare: 1, y: -24, yShare: 1)`.
@immutable
class ClipPoint {
  const ClipPoint({this.x = 0, this.xShare = 0, this.y = 0, this.yShare = 0, this.resolveX, this.resolveY});

  final double x, xShare, y, yShare;

  /// Optional non-linear coordinates such as max(0px, 50% - 4px), resolved
  /// against the reference box's width or height when the shape is painted.
  final double Function(double extent)? resolveX, resolveY;

  Offset at(Size size) => Offset(
    resolveX?.call(size.width) ?? x + xShare * size.width,
    resolveY?.call(size.height) ?? y + yShare * size.height,
  );

  @override
  bool operator ==(Object other) =>
      other is ClipPoint &&
      other.x == x &&
      other.xShare == xShare &&
      other.y == y &&
      other.yShare == yShare &&
      other.resolveX == resolveX &&
      other.resolveY == resolveY;

  @override
  int get hashCode => Object.hash(x, xShare, y, yShare, resolveX, resolveY);
}

/// `clip-path: polygon(...)` (css-shapes-1 3.1.4): what of the box lies
/// inside the polygon through [points], filled by the non-zero rule or,
/// with [evenOdd], the even-odd one. A record catalogue's tabs end in a `::after`
/// cut to the triangle `polygon(0 0, 0 100%, 100% 0)`.
class PolygonClip extends CustomClipper<Path> {
  const PolygonClip(this.points, {this.evenOdd = false});

  final List<ClipPoint> points;

  final bool evenOdd;

  @override
  Path getClip(Size size) => Path()
    ..fillType = evenOdd ? PathFillType.evenOdd : PathFillType.nonZero
    ..addPolygon([for (final p in points) p.at(size)], true);

  @override
  bool shouldReclip(PolygonClip old) {
    if (old.evenOdd != evenOdd || old.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (old.points[i] != points[i]) return true;
    }
    return false;
  }
}
