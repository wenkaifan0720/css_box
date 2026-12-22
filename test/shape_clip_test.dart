import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:css_box/css_box.dart';

void main() {
  test('a polygon through points of lengths and shares', () {
    const tri = PolygonClip([ClipPoint(), ClipPoint(yShare: 1), ClipPoint(xShare: 1)]);
    final path = tri.getClip(const Size(20, 40));
    expect(path.contains(const Offset(2, 2)), isTrue);
    expect(path.contains(const Offset(18, 38)), isFalse);
    const cut = PolygonClip([
      ClipPoint(),
      ClipPoint(xShare: 1),
      ClipPoint(xShare: 1, y: -24, yShare: 1),
      ClipPoint(y: -24, yShare: 1),
    ]);
    expect(cut.getClip(const Size(100, 100)).getBounds(), const Rect.fromLTWH(0, 0, 100, 76));
  });

  test('polygon length comparisons use the current width or height for each axis', () {
    double cut(double extent) => (extent * 0.5 - 4).clamp(0, 1000);
    final point = ClipPoint(resolveX: cut, resolveY: cut);
    expect(point.at(const Size(6, 20)), const Offset(0, 6));
    expect(point.at(const Size(30, 8)), const Offset(11, 0));
    expect(PolygonClip([point]).shouldReclip(const PolygonClip([ClipPoint()])), isTrue);
  });

  test('a rounded inset of shares: the rectangle the box leaves, its own corners, scaled back to fit', () {
    // inset(10% round 8px) on 300x100: 30 in across, 10 down.
    const clip = RoundInsetClip(share: EdgeInsets.all(0.1), borderRadius: BorderRadius.all(Radius.circular(8)));
    final r = clip.getClip(const Size(300, 100));
    expect(r.outerRect, const Rect.fromLTRB(30, 10, 270, 90));
    expect(r.tlRadius, const Radius.circular(8));
    // Corners that pass the side they share are scaled back together:
    // 60px corners on an 80px tall rectangle meet at 40.
    const big = RoundInsetClip(share: EdgeInsets.all(0.1), borderRadius: BorderRadius.all(Radius.circular(60)));
    final b = big.getClip(const Size(300, 100));
    expect(b.tlRadius.x, closeTo(40, 1e-9));
    expect(b.blRadius.y, closeTo(40, 1e-9));
    // Insets that pass each other leave nothing, never less.
    const gone = RoundInsetClip(share: EdgeInsets.all(0.6), px: EdgeInsets.only(left: 2));
    expect(gone.getClip(const Size(100, 100)).outerRect.width, 0);
    expect(clip.shouldReclip(big), isTrue);
  });

  // Share corners of the reference box, as Blink sizes them
  // (`BasicShapeInset::GetPath`).
  test('an inset\'s share corners are of the box, not of the rectangle the insets leave', () {
    // `inset(10% round 10%)` on 300x100: the 240x80 rectangle 30 in and
    // 10 down, corners 30 across and 10 down.
    final r = const RoundInsetClip(
      share: EdgeInsets.all(0.1),
      borderRadiusShare: BorderRadius.all(Radius.circular(0.1)),
    ).getClip(const Size(300, 100));
    expect(r.outerRect, const Rect.fromLTRB(30, 10, 270, 90));
    expect(r.tlRadius, const Radius.elliptical(30, 10));
    expect(r.brRadius, const Radius.elliptical(30, 10));
    // A length and a share on one corner add; corners that together pass
    // their side are scaled back against the rectangle.
    final big = const RoundInsetClip(
      px: EdgeInsets.all(10),
      borderRadius: BorderRadius.only(topLeft: Radius.circular(20)),
      borderRadiusShare: BorderRadius.only(topLeft: Radius.circular(0.5), topRight: Radius.circular(0.5)),
    ).getClip(const Size(100, 60));
    // The top: 20 + 50 and 50 over a side of 80 -- scaled by 80 / 120.
    expect(big.tlRadius.x, closeTo(70 * 80 / 120, 1e-9));
    expect(big.trRadius.x, closeTo(50 * 80 / 120, 1e-9));
  });
}
