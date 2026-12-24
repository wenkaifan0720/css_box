import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:css_box/css_box.dart';
import 'package:css_box/legacy.dart';
import 'package:css_box/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _white = Color(0xFFFFFFFF), _red = Color(0xFFFF0000), _blue = Color(0xFF0000FF);
const _style = TextStyle(
  fontFamily: 'FxAudit015',
  fontSize: 11,
  height: 13.2 / 11,
  leadingDistribution: TextLeadingDistribution.even,
);
const _line = 845 / 64;

Widget _ltr(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(devicePixelRatio: 1),
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

Widget _shot(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(devicePixelRatio: 1),
    child: RepaintBoundary(
      key: const Key('shot'),
      child: ColoredBox(
        color: _white,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  ),
);

Future<List<int>> _px(WidgetTester tester, int x, int y) async {
  final ro = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  final data = await tester.runAsync(() async {
    final img = await ro.toImage();
    try {
      return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    } finally {
      img.dispose();
    }
  });
  final w = ro.size.width.round();
  final i = (y * w + x) * 4;
  return [data!.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2), data.getUint8(i + 3)];
}

void main() {
  setUpAll(() async {
    final bytes = Uint8List.fromList(File('test/fonts/Inter.ttf').readAsBytesSync());
    await (FontLoader('FxAudit015')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  testWidgets('H1 PictureTile: composited child with off-box no-repeat tile does not throw', (tester) async {
    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 50,
          height: 50,
          child: PictureTile(
            width: 10,
            height: 10,
            dx: 100,
            repeatX: false,
            repeatY: false,
            child: RepaintBoundary(child: ColoredBox(color: Color(0xFF00FF00))),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('M1 SnappedPicture(natural): box follows child resize', (tester) async {
    final n = ValueNotifier(const Size(100, 50));
    addTearDown(n.dispose);
    await tester.pumpWidget(
      _ltr(
        SnappedPicture(
          key: const Key('p'),
          natural: const Size(10, 10),
          fit: BoxFit.cover,
          child: ValueListenableBuilder<Size>(
            valueListenable: n,
            builder: (_, s, _) => SizedBox.fromSize(size: s),
          ),
        ),
      ),
    );
    final ro = tester.renderObject<RenderBox>(find.byKey(const Key('p')));
    expect(ro.size, const Size(100, 50));
    n.value = const Size(200, 120);
    await tester.pump();
    expect(ro.size, const Size(200, 120));
  });

  testWidgets('M2 LineBox rebroken: tap hits moved word recognizer', (tester) async {
    final tapped = <String>[];
    final focus = TapGestureRecognizer()..onTap = () => tapped.add('focus');
    final kb = TapGestureRecognizer()..onTap = () => tapped.add('(keyboard');
    addTearDown(() {
      focus.dispose();
      kb.dispose();
    });
    await tester.pumpWidget(
      _ltr(
        SizedBox(
          width: 13.8,
          child: LineBox(
            key: const ValueKey('box'),
            lineHeight: 13.2,
            child: Text.rich(
              TextSpan(
                style: _style,
                children: [
                  const TextSpan(text: 'Selected + '),
                  TextSpan(text: 'focus', recognizer: focus),
                  const TextSpan(text: ' '),
                  TextSpan(text: '(keyboard', recognizer: kb),
                  const TextSpan(text: ' only)'),
                ],
              ),
              textAlign: TextAlign.left,
            ),
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderBox>(find.byKey(const ValueKey('box')));
    expect(box.size.height, closeTo(5 * _line, 0.01));
    await tester.tapAt(box.localToGlobal(const Offset(4, 2.5 * _line)));
    expect(tapped, ['focus']);
  });

  testWidgets('M3 Lifted: stops at ClipRect, Blend, ColorFiltered, and Opacity', (tester) async {
    await tester.pumpWidget(
      _shot(
        const FlexLine(
          liftScope: true,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FlexCell(
              child: ClipRect(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    maxWidth: 60,
                    maxHeight: 60,
                    child: Lifted(
                      child: SizedBox(width: 60, height: 60, child: ColoredBox(color: _red)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    expect(await _px(tester, 40, 10), [255, 255, 255, 255]);

    await tester.pumpWidget(
      _shot(
        const FlexLine(
          liftScope: true,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FlexCell(
              child: Blend(
                mode: BlendMode.srcOver,
                opacity: 0.5,
                child: Lifted(
                  child: SizedBox(width: 20, height: 20, child: ColoredBox(color: _red)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final blendPx = await _px(tester, 10, 10);
    expect(blendPx[1], inInclusiveRange(120, 135));

    await tester.pumpWidget(
      _shot(
        const FlexLine(
          liftScope: true,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FlexCell(
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(_blue, BlendMode.srcIn),
                child: Lifted(
                  child: SizedBox(width: 20, height: 20, child: ColoredBox(color: _red)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    expect(await _px(tester, 10, 10), [0, 0, 255, 255]);
  });

  testWidgets('M4 Lifted paints below positive-z flex items', (tester) async {
    await tester.pumpWidget(
      _ltr(
        const FlexLine(
          key: Key('line'),
          crossAxisAlignment: CrossAxisAlignment.start,
          liftScope: true,
          children: [
            FlexCell(
              child: Lifted(
                child: SizedBox(width: 50, height: 50, child: ColoredBox(color: _red)),
              ),
            ),
            FlexCell(
              z: 1,
              margin: EdgeInsets.only(left: -25),
              child: SizedBox(width: 50, height: 50, child: ColoredBox(color: _blue)),
            ),
          ],
        ),
      ),
    );
    final line = tester.renderObject(find.byKey(const Key('line')));
    expect(
      line,
      paints
        ..rect(color: _red)
        ..rect(color: _blue),
    );
  });

  testWidgets('M5 Tracks: positioned item in containerPadding is hittable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _ltr(
        SizedBox(
          width: 140,
          height: 140,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Tracks(
              containerPadding: const EdgeInsets.all(20),
              columns: const [TrackSize.flex(1)],
              rows: const [TrackSize.flex(1)],
              children: [
                const TrackCell(child: SizedBox.expand()),
                TrackCell(
                  positioned: true,
                  left: 0,
                  top: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: const SizedBox(width: 10, height: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.getTopLeft(find.byType(GestureDetector)), const Offset(0, 0));
    await tester.tapAt(const Offset(5, 5));
    expect(taps, 1);
  });

  testWidgets('M7 Blend(BlendMode.src): leaves pixels outside the box untouched', (tester) async {
    await tester.pumpWidget(
      _shot(
        const Blend(
          mode: BlendMode.src,
          child: SizedBox(width: 10, height: 10, child: ColoredBox(color: _blue)),
        ),
      ),
    );
    expect(await _px(tester, 50, 50), [255, 255, 255, 255]);
    expect(await _px(tester, 5, 5), [0, 0, 255, 255]);
  });

  testWidgets('L3 LineBox: sub-1/64 lineHeight change re-splits face strut', (tester) async {
    const face = FaceMetrics(unitsPerEm: 1000, ascent: 1500, descent: 200);
    Widget box(double lh, Key key) => _shot(
      LineBox(
        key: key,
        lineHeight: lh,
        face: face,
        child: const Text(
          'x',
          style: TextStyle(
            fontFamily: 'FxAudit015',
            fontSize: 10,
            height: 2.3,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
      ),
    );
    await tester.pumpWidget(box(22.995, const Key('a')));
    await tester.pumpWidget(box(23.005, const Key('a')));
    final updated = tester.getTopLeft(find.byType(RichText));
    await tester.pumpWidget(box(23.005, const Key('b')));
    final fresh = tester.getTopLeft(find.byType(RichText));
    expect(updated, fresh);
  });

  testWidgets('L7 ClippedBackdropBlur toggles compositing with sigma 0 <-> >0', (tester) async {
    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 40,
          height: 40,
          // ignore: deprecated_member_use_from_same_package
          child: ClippedBackdropBlur(key: Key('blur'), sigma: 0, child: SizedBox.expand()),
        ),
      ),
    );
    final ro = tester.renderObject<RenderClippedBackdropBlur>(find.byKey(const Key('blur')));
    expect(ro.alwaysNeedsCompositing, isFalse);

    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 40,
          height: 40,
          // ignore: deprecated_member_use_from_same_package
          child: ClippedBackdropBlur(key: Key('blur'), sigma: 6, child: SizedBox.expand()),
        ),
      ),
    );
    expect(ro.alwaysNeedsCompositing, isTrue);

    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 40,
          height: 40,
          // ignore: deprecated_member_use_from_same_package
          child: ClippedBackdropBlur(key: Key('blur'), sigma: 0, child: SizedBox.expand()),
        ),
      ),
    );
    expect(ro.alwaysNeedsCompositing, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('L9 FlexLine column folds negative percentage margin into min height', (tester) async {
    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 100,
          child: FlexLine(
            key: Key('col'),
            direction: Axis.vertical,
            children: [
              FlexCell(min: 30, marginFraction: EdgeInsets.only(top: -0.1), child: SizedBox(width: 100, height: 10)),
            ],
          ),
        ),
      ),
    );
    // 30px min-height + (-10% of 100px = -10px) margin => 20px margin box.
    expect(tester.getSize(find.byKey(const Key('col'))).height, closeTo(20, 0.01));
  });

  testWidgets('L10 NaturalSize dry baseline matches tight fitted child baseline', (tester) async {
    await tester.pumpWidget(
      _ltr(
        const SizedBox(
          width: 80,
          child: NaturalSize(
            key: Key('nat'),
            width: 40,
            height: 20,
            child: Text('Hi', key: Key('txt'), style: _style),
          ),
        ),
      ),
    );
    final ro = tester.renderObject<RenderNaturalSize>(find.byKey(const Key('nat')));
    final txt = tester.renderObject<RenderBox>(find.byKey(const Key('txt')));
    expect(ro.natural, const Size(40, 20));
    final dry = ro.getDryBaseline(const BoxConstraints(maxWidth: 80), TextBaseline.alphabetic);
    final childDry = txt.getDryBaseline(BoxConstraints.tight(const Size(40, 20)), TextBaseline.alphabetic);
    expect(dry, isNotNull);
    expect(dry, childDry);
  });
}
