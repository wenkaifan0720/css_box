import 'dart:ui' as ui;

import 'package:css_box/css_box.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _identity = ColorFilter.matrix(<double>[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0]);
const _invert = <double>[-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0];

void main() {
  const label = SizedBox.expand(key: ValueKey('label'));

  /// The shell a converted page wrote out for each element with a
  /// `backdrop-filter` before there was a widget for it.
  Widget written({double sigma = 0, List<double>? matrix}) {
    Widget body = label;
    if (matrix != null) {
      body = sigma > 0
          ? BackdropFilter(filter: ColorFilter.matrix(matrix), blendMode: BlendMode.src, child: body)
          : BackdropFilter(filter: ColorFilter.matrix(matrix), child: body);
    }
    if (sigma <= 0) return body;
    return BackdropFilter(
      filter: _identity,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.mirror),
        blendMode: BlendMode.src,
        child: body,
      ),
    );
  }

  Future<List<int>> pixels(WidgetTester t, Widget over) async {
    final key = GlobalKey();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 100,
              height: 40,
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Color(0xFFFFFFFF))),
                  const Positioned(left: 0, top: 0, width: 40, height: 40, child: ColoredBox(color: Color(0xFF103050))),
                  Positioned(left: 20, top: 5, width: 60, height: 30, child: ClipRect(child: over)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return (await t.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      try {
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List().toList();
      } finally {
        image.dispose();
      }
    }))!;
  }

  for (final (name, sigma, matrix) in [
    ('a blur', 6.0, null),
    ('a colour filter', 0.0, _invert),
    ('both', 6.0, _invert),
  ]) {
    testWidgets('$name is the shell written out, to the pixel', (t) async {
      final bare = await pixels(t, label);
      final want = await pixels(t, written(sigma: sigma, matrix: matrix));
      expect(await pixels(t, CssBackdropFilter(sigma: sigma, matrix: matrix, child: label)), want);
      expect(want, isNot(bare));
    });

    testWidgets('$name builds the filters of the shell, in its order', (t) async {
      List<(ui.ImageFilter?, BlendMode)> filters() => [
        for (final f in t.widgetList<BackdropFilter>(find.byType(BackdropFilter))) (f.filter, f.blendMode),
      ];
      await t.pumpWidget(written(sigma: sigma, matrix: matrix));
      final want = filters();
      await t.pumpWidget(CssBackdropFilter(sigma: sigma, matrix: matrix, child: label));
      expect(filters(), want);
      expect(find.byKey(const ValueKey('label')), findsOneWidget);
    });
  }

  testWidgets('no blur and no colours filter nothing', (t) async {
    await t.pumpWidget(const CssBackdropFilter(child: label));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byKey(const ValueKey('label')), findsOneWidget);
  });

  testWidgets('with no child it fills no room of its own', (t) async {
    await t.pumpWidget(const Center(child: CssBackdropFilter(sigma: 4)));
    expect(t.getSize(find.byType(CssBackdropFilter)), Size.zero);
  });

  testWidgets('clipped: true supports blur and colour matrix together', (t) async {
    final bare = await pixels(t, label);
    final blurred = await pixels(t, const CssBackdropFilter(sigma: 6, clipped: true, child: label));
    final both = await pixels(t, const CssBackdropFilter(sigma: 6, matrix: _invert, clipped: true, child: label));
    expect(blurred, isNot(bare));
    expect(both, isNot(blurred));
    expect(both, isNot(bare));
  });

  test('a blur is never negative', () {
    expect(() => CssBackdropFilter(sigma: -1), throwsAssertionError);
  });
}
