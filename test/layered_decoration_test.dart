import 'dart:ui' as ui;

import 'package:css_box/css_box.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _red = Color(0xFFFF0000), _blue = Color(0xFF0000FF), _half = Color(0x8000FF00);

const _layers = <Decoration>[
  BoxDecoration(
    color: _red,
    boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(2, 3))],
  ),
  BoxDecoration(gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x80FFFFFF)])),
  BoxDecoration(
    border: Border(
      left: BorderSide(width: 4, color: _blue),
      top: BorderSide(width: 2, color: _half),
    ),
  ),
];

/// Records what it is told, and calls back when told to.
class _Recorder extends Decoration {
  const _Recorder(this.name, this.log);

  final String name;
  final List<String> log;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _RecorderPainter(this, onChanged);
}

class _RecorderPainter extends BoxPainter {
  _RecorderPainter(this.of, super.onChanged);

  final _Recorder of;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) =>
      of.log.add('${of.name} ${configuration.size}');

  @override
  void dispose() {
    of.log.add('${of.name} disposed');
    super.dispose();
  }
}

void main() {
  Future<List<int>> pixels(WidgetTester t, Widget box) async {
    final key = GlobalKey();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Padding(padding: const EdgeInsets.all(12), child: box),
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

  testWidgets('paints what as many nested DecoratedBoxes paint', (t) async {
    const content = SizedBox(width: 40, height: 30);
    Widget nested = content;
    for (final layer in _layers.reversed) {
      nested = DecoratedBox(decoration: layer, child: nested);
    }
    final want = await pixels(t, nested);
    expect(await pixels(t, const DecoratedBox(decoration: LayeredDecoration(_layers), child: content)), want);
    expect(
      await pixels(t, DecoratedBox(decoration: LayeredDecoration(_layers.reversed.toList()), child: content)),
      isNot(want),
    );
  });

  test('paints the layers bottom to top, each once, and disposes of their painters', () {
    final log = <String>[];
    final painter = LayeredDecoration([_Recorder('a', log), _Recorder('b', log)]).createBoxPainter(() {});
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), Offset.zero, const ImageConfiguration(size: Size(4, 5)));
    recorder.endRecording().dispose();
    painter.dispose();
    expect(log, ['a Size(4.0, 5.0)', 'b Size(4.0, 5.0)', 'a disposed', 'b disposed']);
  });

  test('is one value with another of equal layers', () {
    final again = LayeredDecoration([..._layers]);
    expect(again, const LayeredDecoration(_layers));
    expect(again.hashCode, const LayeredDecoration(_layers).hashCode);
    expect(again, isNot(LayeredDecoration(_layers.sublist(1))));
    expect(again, isNot(LayeredDecoration(_layers.reversed.toList())));
  });

  group('lerp', () {
    const a = LayeredDecoration([BoxDecoration(color: _red), BoxDecoration(color: _blue)]);
    const b = LayeredDecoration([BoxDecoration(color: _blue), BoxDecoration(color: _red)]);

    test('runs each layer to the one in its place', () {
      expect(
        Decoration.lerp(a, b, 0.25),
        LayeredDecoration([
          BoxDecoration(color: Color.lerp(_red, _blue, 0.25)),
          BoxDecoration(color: Color.lerp(_blue, _red, 0.25)),
        ]),
      );
      expect(Decoration.lerp(a, b, 0), a);
      expect(Decoration.lerp(a, b, 1), b);
    });

    test('runs from and to nothing', () {
      expect(Decoration.lerp(null, a, 0.5), a.lerpFrom(null, 0.5));
      expect(a.lerpTo(null, 0.5), LayeredDecoration([for (final l in a.layers) Decoration.lerp(l, null, 0.5)!]));
    });

    test('of another count of layers, or another decoration, shows one and then the other', () {
      const one = LayeredDecoration([BoxDecoration(color: _red)]);
      expect(a.lerpTo(one, 0.5), isNull);
      expect(one.lerpFrom(a, 0.5), isNull);
      expect(a.lerpTo(const BoxDecoration(), 0.5), isNull);
      for (final t in [0.2, 0.8]) {
        expect(Decoration.lerp(a, one, t), isA<LayeredDecoration>());
      }
    });
  });

  test('keeps clear the widest border of each side', () {
    expect(const LayeredDecoration(_layers).padding, const EdgeInsets.only(left: 4, top: 2));
    expect(const LayeredDecoration([]).padding, EdgeInsets.zero);
    const start = BoxDecoration(border: BorderDirectional(start: BorderSide(width: 3)));
    expect(
      const LayeredDecoration([start, BoxDecoration(border: BorderDirectional(start: BorderSide(width: 5)))]).padding,
      const EdgeInsetsDirectional.only(start: 5),
    );
    expect(
      const LayeredDecoration([..._layers, start]).padding.resolve(TextDirection.rtl),
      const EdgeInsets.only(left: 4, top: 2, right: 3),
    );
  });

  test('is hit, and clips, where any layer is', () {
    const circle = BoxDecoration(color: _red, shape: BoxShape.circle);
    const bar = BoxDecoration(color: _red, borderRadius: BorderRadius.all(Radius.circular(20)));
    const size = Size(100, 40);
    const both = LayeredDecoration([circle, bar]);
    expect(const LayeredDecoration([circle]).hitTest(size, const Offset(10, 20)), isFalse);
    expect(both.hitTest(size, const Offset(10, 20)), isTrue);
    expect(both.hitTest(size, const Offset(1, 1)), isFalse);
    final clip = both.getClipPath(Offset.zero & size, TextDirection.ltr);
    expect(clip.contains(const Offset(10, 20)), isTrue);
    expect(clip.contains(const Offset(1, 1)), isFalse);
    // A layer that is no shape to clip by has no say.
    final log = <String>[];
    expect(
      LayeredDecoration([_Recorder('a', log), circle]).getClipPath(Offset.zero & size, TextDirection.ltr).getBounds(),
      const Rect.fromLTWH(30, 0, 40, 40),
    );
    expect(
      () => LayeredDecoration([_Recorder('a', log)]).getClipPath(Offset.zero & size, TextDirection.ltr),
      throwsUnsupportedError,
    );
  });

  test('is complex where a layer is', () {
    expect(const LayeredDecoration(_layers).isComplex, isTrue); // the shadow
    expect(const LayeredDecoration([BoxDecoration(color: _red)]).isComplex, isFalse);
  });

  testWidgets('an AnimatedContainer runs its layers', (t) async {
    Widget box(Color color) => Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        decoration: LayeredDecoration([const BoxDecoration(color: _half), BoxDecoration(color: color)]),
      ),
    );
    await t.pumpWidget(box(_red));
    await t.pumpWidget(box(_blue));
    await t.pump(const Duration(milliseconds: 50));
    final now = t.widget<DecoratedBox>(find.byType(DecoratedBox)).decoration as LayeredDecoration;
    expect(now.layers, [const BoxDecoration(color: _half), BoxDecoration(color: Color.lerp(_red, _blue, 0.5))]);
    await t.pumpAndSettle();
  });
}
