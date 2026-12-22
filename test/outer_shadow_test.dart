import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:css_box/css_box.dart';

/// [d] painted round a 200x100 box at (20, 20) of a 240x140 canvas, as RGBA.
Future<Uint8List> _paint(WidgetTester tester, Decoration d) async {
  final bytes = await tester.runAsync(() async {
    final rec = ui.PictureRecorder();
    d.createBoxPainter().paint(
      Canvas(rec),
      const Offset(20, 20),
      const ImageConfiguration(size: Size(200, 100), textDirection: TextDirection.ltr),
    );
    final image = await rec.endRecording().toImage(240, 140);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

int _alpha(Uint8List rgba, int x, int y) => rgba[(y * 240 + x) * 4 + 3];

void main() {
  mainSeam();
  const shadows = [BoxShadow(color: Color(0x40000000), offset: Offset(0, 5), blurRadius: 10)];

  testWidgets('the shadow is cut out of the outline, and shows in the corner the outline leaves', (tester) async {
    final rgba = await _paint(
      tester,
      const OuterShadow(shadows: shadows, borderRadius: BorderRadius.all(Radius.elliptical(40, 20))),
    );
    // Inside the box: nothing.
    expect(_alpha(rgba, 120, 70), 0);
    // Below it, the shadow; and in the bottom-left corner the rounding
    // leaves outside the outline (40 by 20 of it), the shadow too: (10, 97)
    // of the box is outside the corner's ellipse and inside the one the
    // offset moves 5 down, blurred or not.
    expect(_alpha(rgba, 120, 124), greaterThan(0));
    expect(_alpha(rgba, 30, 117), greaterThan(0));
  });

  testWidgets('an inset shadow is cut to the padding edge', (tester) async {
    const inset = [BoxShadow(color: Color(0x80000000), blurRadius: 6, spreadRadius: 2)];
    final rgba = await _paint(
      tester,
      const InnerShadow(
        shadows: inset,
        inset: EdgeInsets.all(3),
        borderRadius: BorderRadius.all(Radius.elliptical(17, 7)),
      ),
    );
    // Nothing lands on the border.
    expect(_alpha(rgba, 120, 21), 0);
    expect(_alpha(rgba, 120, 24), greaterThan(0));
  });
}

/// [d] painted round a 200x30.6 box at (20, 20.5) of a 240x80 canvas, as RGBA.
Future<Uint8List> _paintAtHalf(WidgetTester tester, Decoration d) async {
  final bytes = await tester.runAsync(() async {
    final rec = ui.PictureRecorder();
    d.createBoxPainter().paint(
      Canvas(rec),
      const Offset(20, 20.5),
      const ImageConfiguration(size: Size(200, 30.6), textDirection: TextDirection.ltr),
    );
    final image = await rec.endRecording().toImage(240, 80);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

// fixtures/shadow-hard-edge-seam: a docs site's contents links are a `-2px 0 0`
// rule at their left on no background, at a fraction of a pixel down.
void mainSeam() {
  int alpha(Uint8List rgba, int x, int y) => rgba[(y * 240 + x) * 4 + 3];

  testWidgets('a shadow with no blur shows only outside the box, with no seam along an edge it shares', (tester) async {
    final rgba = await _paintAtHalf(
      tester,
      const OuterShadow(
        shadows: [BoxShadow(color: Color(0xFFC3C7CB), offset: Offset(-2, 0))],
      ),
    );
    // The rule: the 2px left of the box, down its height.
    expect(alpha(rgba, 18, 35), 255);
    expect(alpha(rgba, 19, 35), 255);
    // Inside the box, on the rows its top and bottom edges cut through
    // (20.5 and 51.1): nothing, as anywhere inside it.
    for (final y in [20, 35, 51]) {
      expect(alpha(rgba, 120, y), 0, reason: 'row $y');
    }
    // Above and below it: nothing either.
    expect(alpha(rgba, 120, 19), 0);
    expect(alpha(rgba, 120, 52), 0);
  });

  testWidgets('NEGATIVE: a blurred shadow is still cut out by the clip, and reaches past the edge', (tester) async {
    debugDisableShadows = false;
    try {
      final rgba = await _paintAtHalf(
        tester,
        const OuterShadow(
          shadows: [BoxShadow(color: Color(0xFF000000), offset: Offset(-2, 0), blurRadius: 4)],
        ),
      );
      expect(alpha(rgba, 120, 35), 0);
      expect(alpha(rgba, 120, 19), greaterThan(0));
    } finally {
      debugDisableShadows = true;
    }
  });

  test('OuterShadow and InnerShadow interpolate smoothly via Decoration.lerp', () {
    const a = OuterShadow(
      shadows: [BoxShadow(color: Color(0x00000000), offset: Offset(0, 2), blurRadius: 4)],
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );
    const b = OuterShadow(
      shadows: [BoxShadow(color: Color(0x80000000), offset: Offset(0, 10), blurRadius: 20)],
      borderRadius: BorderRadius.all(Radius.circular(16)),
    );
    final mid = Decoration.lerp(a, b, 0.5) as OuterShadow;
    expect(mid.shadows.single.offset, const Offset(0, 6));
    expect(mid.shadows.single.blurRadius, 12);
    expect(mid.borderRadius, const BorderRadius.all(Radius.circular(12)));

    final fromEmpty = Decoration.lerp(const BoxDecoration(), b, 0.5) as OuterShadow;
    expect(fromEmpty.shadows.single.offset, const Offset(0, 5));
    expect(fromEmpty.shadows.single.blurRadius, 10);

    const ia = InnerShadow(
      shadows: [BoxShadow(color: Color(0x00000000), blurRadius: 2)],
      inset: EdgeInsets.all(2),
      borderRadius: BorderRadius.all(Radius.circular(4)),
    );
    const ib = InnerShadow(
      shadows: [BoxShadow(color: Color(0x80000000), blurRadius: 10)],
      inset: EdgeInsets.all(6),
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    final imid = Decoration.lerp(ia, ib, 0.5) as InnerShadow;
    expect(imid.shadows.single.blurRadius, 6);
    expect(imid.inset, const EdgeInsets.all(4));
    expect(imid.borderRadius, const BorderRadius.all(Radius.circular(8)));
  });
}
