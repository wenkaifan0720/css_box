// The six layout fixes of 0.2.3, each with what it left alone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:css_box/css_box.dart';
import 'package:css_box/legacy.dart';
import 'package:css_box/rendering.dart';
import 'package:css_box/runtime.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(Widget child, {TextScaler scaler = TextScaler.noScaling}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(textScaler: scaler),
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

/// The pixels of the [RepaintBoundary] at [key], as raw RGBA.
Future<List<int>> _pixels(WidgetTester t, GlobalKey key) async => (await t.runAsync(() async {
  final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List().toList();
  } finally {
    image.dispose();
  }
}))!;

/// The baseline [box] was laid out at, which Flutter tells its parent alone.
double? _laidBaseline(RenderBox box) {
  RenderObject.debugCheckingIntrinsics = true;
  try {
    return box.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true);
  } finally {
    RenderObject.debugCheckingIntrinsics = false;
  }
}

/// Counts its layouts and paints.
class _Counted extends SingleChildRenderObjectWidget {
  const _Counted(this.log, {super.child});

  final List<String> log;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted(log);

  @override
  void updateRenderObject(BuildContext context, _RenderCounted renderObject) => renderObject.log = log;
}

class _RenderCounted extends RenderProxyBox {
  _RenderCounted(this.log);

  List<String> log;

  @override
  void performLayout() {
    log.add('layout');
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    log.add('paint');
    super.paint(context, offset);
  }
}

void main() {
  setUpAll(() async {
    final bytes = File('test/fonts/Inter.ttf').readAsBytesSync();
    await (FontLoader('Fx')..addFont(Future.value(bytes.buffer.asByteData()))).load();
  });

  group('LineBox under a text scale', () {
    const style = TextStyle(fontFamily: 'Fx', fontSize: 14, height: 20 / 14, color: Color(0xFF000000));
    const strut = StrutStyle(fontFamily: 'Fx', fontSize: 14, height: 20 / 14, forceStrutHeight: true);
    final key = GlobalKey();

    Widget paragraph(int lines) =>
        Text([for (var i = 0; i < lines; i++) 'gjpqy ÅÉ line $i'].join('\n'), style: style, strutStyle: strut);

    Widget framed(Widget child) => RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SizedBox(
          width: 200,
          height: 260,
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    );

    for (final scale in [1.3, 1.5, 2.0]) {
      for (final lines in [1, 2, 3, 4, 6]) {
        testWidgets('$lines lines at ${scale}x are drawn whole, as the paragraph alone draws them', (t) async {
          final scaler = TextScaler.linear(scale);
          await t.pumpWidget(_page(framed(paragraph(lines)), scaler: scaler));
          final plain = await _pixels(t, key);
          final height = t.getSize(find.byType(RichText)).height;
          await t.pumpWidget(
            _page(framed(LineBox(lineHeight: 20.5, ascent: 15.2, child: paragraph(lines))), scaler: scaler),
          );
          expect(await _pixels(t, key), plain);
          expect(t.getSize(find.byType(LineBox)).height, height);
        });
      }
    }

    testWidgets('its dry size, baseline and intrinsic heights are those it is laid out at', (t) async {
      await t.pumpWidget(
        _page(LineBox(lineHeight: 20.5, ascent: 15.2, child: paragraph(2)), scaler: const TextScaler.linear(1.5)),
      );
      final box = t.renderObject<RenderBox>(find.byType(LineBox));
      final room = box.constraints;
      expect(box.getDryLayout(room), box.size);
      expect(box.getMaxIntrinsicHeight(box.size.width), box.size.height);
      expect(box.getDryBaseline(room, TextBaseline.alphabetic), _laidBaseline(box));
    });

    testWidgets('NEGATIVE: unscaled lines keep the height and the pitch told', (t) async {
      for (final scaler in [
        TextScaler.noScaling,
        const TextScaler.linear(1),
        // No `noScaling`, and scales nothing.
        const TextScaler.linear(3).clamp(maxScaleFactor: 1),
      ]) {
        await t.pumpWidget(_page(LineBox(lineHeight: 20.5, ascent: 15.2, child: paragraph(4)), scaler: scaler));
        expect(t.getSize(find.byType(LineBox)).height, moreOrLessEquals(4 * 20.5, epsilon: 1e-6), reason: '$scaler');
        // Each line is moved to where its fraction puts it.
        expect(t.renderObject(find.byType(LineBox)), paintsExactlyCountTimes(#clipRect, 4), reason: '$scaler');
      }
    });

    testWidgets('scaled lines are not cut into bands', (t) async {
      await t.pumpWidget(
        _page(LineBox(lineHeight: 20.5, ascent: 15.2, child: paragraph(2)), scaler: const TextScaler.linear(1.5)),
      );
      expect(t.renderObject(find.byType(LineBox)), paintsExactlyCountTimes(#clipRect, 0));
      expect(t.getSize(find.byType(LineBox)).height, 60);
    });

    testWidgets('lines stacked in reverse stay so, at the scaled height', (t) async {
      await t.pumpWidget(
        _page(
          LineBox(lineHeight: 20, ascent: 15, reverseLines: true, child: paragraph(2)),
          scaler: const TextScaler.linear(1.5),
        ),
      );
      expect(t.renderObject(find.byType(LineBox)), paintsExactlyCountTimes(#clipRect, 2));
      expect(t.renderObject<RenderLineBox>(find.byType(LineBox)).line, 30);
      expect(t.getSize(find.byType(LineBox)).height, 60);
    });
  });

  group('InlineFlow soft hyphens', () {
    List<String> lines(WidgetTester t) {
      final out = <double, StringBuffer>{};
      for (final p in t.renderObject<RenderInlineFlow>(find.byType(InlineFlow)).pieces) {
        (out[p.baseline] ??= StringBuffer()).write(p.text);
      }
      return [for (final l in out.values) '$l'.replaceAll('\u{AD}', '').trim()];
    }

    Widget flow(String text, double size, double width, TextWrapStyle wrap) => _page(
      SizedBox(
        width: width,
        child: InlineFlow(
          font: InlineFont(size: size, ascent: size * 0.95, descent: size * 0.25, lineHeight: size * 1.2),
          style: TextStyle(fontFamily: 'Fx', fontSize: size),
          textWrap: wrap,
          children: [InlineText(text)],
        ),
      ),
    );

    // Oracle: Chrome 152, Inter, `text-wrap: balance`, each line's text read
    // off the glyphs' rects.
    for (final (text, size, width, want) in const <(String, double, double, List<String>)>[
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        28,
        350,
        ['Daily Readiness,', 'Cardiorespiratory Rings', '& Family Care Lens'],
      ),
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        28,
        370,
        ['Daily Readiness,', 'Cardiorespiratory Rings', '& Family Care Lens'],
      ),
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        28,
        390,
        ['Daily Readiness,', 'Cardiorespiratory Rings', '& Family Care Lens'],
      ),
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        30,
        390,
        ['Daily Readiness,', 'Cardiorespiratory Rings', '& Family Care Lens'],
      ),
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        32,
        350,
        ['Daily Readiness,', 'Cardiorespiratory', 'Rings & Family', 'Care Lens'],
      ),
      (
        'Daily Readiness, Cardio\u{AD}respiratory Rings & Family Care Lens',
        32,
        370,
        ['Daily Readiness,', 'Cardiorespiratory Rings', '& Family Care Lens'],
      ),
      ('Alpha Beta Cross\u{AD}border Gamma Delta', 34, 310, ['Alpha Beta', 'Crossborder', 'Gamma Delta']),
      ('Alpha Beta Cross\u{AD}border Gamma Delta', 36, 340, ['Alpha Beta', 'Crossborder', 'Gamma Delta']),
      (
        'Inter\u{AD}national Trans\u{AD}port Infra\u{AD}structure for Every Neigh\u{AD}bour\u{AD}hood',
        24,
        390,
        ['International Transport', 'Infrastructure for', 'Every Neighbourhood'],
      ),
      (
        'A Quiet Archi\u{AD}tec\u{AD}ture of Light, Material & Respon\u{AD}si\u{AD}bility',
        36,
        340,
        ['A Quiet', 'Architecture of', 'Light, Material', '& Responsibility'],
      ),
      (
        'Plain words with no hyphen in any of them at all here',
        30,
        350,
        ['Plain words with', 'no hyphen in any', 'of them at all here'],
      ),
    ]) {
      testWidgets('balanced at ${size}px in $width breaks as Chrome does: ${want.join(' / ')}', (t) async {
        await t.pumpWidget(flow(text, size, width, TextWrapStyle.balance));
        expect(lines(t), want);
      });
    }

    testWidgets('a greedy break at a soft hyphen shows its hyphen, or is not taken', (t) async {
      // `Daily Readiness, Cardio` fits 370px at 32px and its hyphen does not.
      const text = 'Daily Readiness, Cardio\u{AD}respiratory Rings';
      await t.pumpWidget(flow(text, 32, 370, TextWrapStyle.auto));
      expect(lines(t), ['Daily Readiness,', 'Cardiorespiratory Rings']);
      await t.pumpWidget(flow(text, 32, 380, TextWrapStyle.auto));
      expect(lines(t), ['Daily Readiness, Cardio-', 'respiratory Rings']);
    });
  });

  group('TableBand', () {
    Future<Rect> band(WidgetTester t, TableBand band) async {
      await t.pumpWidget(
        _page(
          SizedBox(
            width: 300,
            child: TableBox(
              children: [
                band,
                for (var r = 0; r < 3; r++)
                  for (var c = 0; c < 3; c++)
                    TableSlot(
                      row: r,
                      column: c,
                      child: SizedBox(width: 40.0 + c * 10, height: 20.0 + r * 10),
                    ),
              ],
            ),
          ),
        ),
      );
      final box = t.renderObject<RenderBox>(find.byType(TableBand));
      final table = t.renderObject<RenderBox>(find.byType(TableBox));
      return box.localToGlobal(Offset.zero, ancestor: table) & box.size;
    }

    const paint = ColoredBox(color: Color(0xFF00FF00));
    const cases = <(String, TableBand)>[
      ('row', TableBand(row: 1, rows: 1, child: paint)),
      ('rows', TableBand(rows: 2, child: paint)),
      ('column', TableBand(rows: 1, column: 1, columns: 1, child: paint)),
      ('columns', TableBand(rows: 1, columns: 2, child: paint)),
      ('width', TableBand(rows: 1, columns: 1, width: 95, child: paint)),
      ('widthFactor', TableBand(rows: 1, columns: 1, widthFactor: 0.8, child: paint)),
      ('height', TableBand(rows: 1, height: 70, child: paint)),
    ];
    for (final (name, to) in cases) {
      testWidgets('laid out where a new $name puts it', (t) async {
        final fresh = await band(t, to);
        await t.pumpWidget(const SizedBox());
        final before = await band(
          t,
          TableBand(rows: 1, columns: name.startsWith('width') || name == 'column' ? 1 : null, child: paint),
        );
        final after = await band(t, to);
        expect(after, fresh);
        expect(t.takeException(), isNull);
        expect(after, isNot(before));
      });
    }
  });

  group('MinContentWidth', () {
    const words = Text('aaaa bb cccc', style: TextStyle(fontSize: 10, height: 1));

    testWidgets('its intrinsic heights are its height, however wide the room', (t) async {
      await t.pumpWidget(
        _page(
          const SizedBox(
            width: 300,
            child: Align(child: MinContentWidth(child: words)),
          ),
        ),
      );
      final box = t.renderObject<RenderBox>(find.byType(MinContentWidth));
      expect(box.size, const Size(40, 30));
      for (final width in [40.0, 90.0, 300.0, double.infinity]) {
        expect(box.getMinIntrinsicHeight(width), 30, reason: '$width');
        expect(box.getMaxIntrinsicHeight(width), 30, reason: '$width');
      }
    });

    testWidgets('an inline-block round it stands on its last line, asked dry as laid out', (t) async {
      const lines = Text(
        'aaaa bb cccc',
        style: TextStyle(fontSize: 10, height: 2),
        strutStyle: StrutStyle(fontSize: 10, height: 2, forceStrutHeight: true),
      );
      await t.pumpWidget(_page(const LastBaseline(child: MinContentWidth(child: lines))));
      final box = t.renderObject<RenderBox>(find.byType(LastBaseline));
      final column = t.renderObject<RenderMinContentWidth>(find.byType(MinContentWidth));
      final first = column.getDryBaseline(column.constraints, TextBaseline.alphabetic)!;
      expect(box.size.height, 60);
      expect(dryLastBaselineOf(column, column.constraints, TextBaseline.alphabetic), first + 40);
      expect(box.getDryBaseline(box.constraints, TextBaseline.alphabetic), first + 40);
      expect(_laidBaseline(box), first + 40);
    });
  });

  group('baselines asked dry', () {
    const text = Text('ab', style: TextStyle(fontSize: 10));
    // From Flutter 3.41 to 3.47 a proxy over a box with no baseline answers a
    // dry one by asserting (flutter#189711).
    const none = IgnoreBaseline(child: SizedBox(width: 10, height: 10));

    for (final (name, type, wrap) in <(String, Type, Widget Function(Widget))>[
      ('NaturalSize', NaturalSize, (c) => NaturalSize(width: 80, height: 40, child: c)),
      ('Lifted', Lifted, (c) => Lifted(child: c)),
      ('SnappedClipRRect', SnappedClipRRect, (c) => SnappedClipRRect(borderRadius: BorderRadius.zero, child: c)),
    ]) {
      testWidgets('$name answers the baseline it is laid out at, and none round a box with none', (t) async {
        await t.pumpWidget(_page(wrap(text)));
        final box = t.renderObject<RenderBox>(find.byType(type));
        final dry = box.getDryBaseline(box.constraints, TextBaseline.alphabetic);
        expect(dry, isNotNull);
        expect(dry, _laidBaseline(box));
        await t.pumpWidget(_page(wrap(none)));
        final empty = t.renderObject<RenderBox>(find.byType(type));
        expect(empty.getDryBaseline(empty.constraints, TextBaseline.alphabetic), isNull);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('NaturalSize round an Align, which answers a dry baseline by asserting, does not throw', (t) async {
      const picture = NaturalSize(
        width: 80,
        height: 40,
        child: Align(alignment: Alignment.topLeft, child: text),
      );
      await t.pumpWidget(_page(picture));
      final box = t.renderObject<RenderBox>(find.byType(NaturalSize));
      box.getDryBaseline(const BoxConstraints(maxWidth: 60, maxHeight: 60), TextBaseline.alphabetic);
      expect(t.takeException(), isNull);
    });

    testWidgets('a ScrollBox that starts to scroll the other way too asks its new content', (t) async {
      double? asked() {
        final box = t.renderObject<RenderBox>(find.byType(ScrollBox));
        return box.getDryBaseline(box.constraints, TextBaseline.alphabetic);
      }

      Widget box({required bool both}) => _page(
        SizedBox(
          width: 60,
          height: 60,
          child: ScrollBox(vertical: true, horizontal: both, child: text),
        ),
      );
      await t.pumpWidget(box(both: false));
      final one = asked();
      await t.pumpWidget(box(both: true));
      expect(asked(), one);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('Lifted: a new z repaints the scope that orders it', (t) async {
    final key = GlobalKey();
    Widget page(int z) => _page(
      RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 60,
          height: 20,
          child: FlexLine(
            liftScope: true,
            children: [
              FlexCell(
                shrink: 0,
                mainSize: 40,
                crossSize: 20,
                child: Lifted(
                  z: z,
                  child: const ColoredBox(color: Color(0xFFFF0000), child: SizedBox.expand()),
                ),
              ),
              const FlexCell(
                shrink: 0,
                mainSize: 40,
                crossSize: 20,
                margin: EdgeInsets.only(left: -20),
                child: Lifted(
                  z: 1,
                  child: ColoredBox(color: Color(0xFF0000FF), child: SizedBox.expand()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    Future<List<int>> overlap() async => (await _pixels(t, key)).sublist((10 * 60 + 30) * 4, (10 * 60 + 30) * 4 + 3);
    await t.pumpWidget(page(0));
    expect(await overlap(), [0, 0, 255]);
    await t.pumpWidget(page(2));
    expect(await overlap(), [255, 0, 0]);
    await t.pumpWidget(page(0));
    expect(await overlap(), [0, 0, 255]);
  });

  group('InlineFlow given the same content again', () {
    const font = InlineFont(size: 10, ascent: 8, descent: 2, lineHeight: 12);
    late List<String> log;
    late InlineBox latest;

    // Built anew each time, as a page that is not `const` builds it.
    List<InlineNode> content({
      String text = 'bold',
      Color color = const Color(0xFFFF0000),
      double opacity = 1,
      double atom = 10,
      bool placed = false,
    }) => [
      const InlineText('plain '),
      latest = InlineBox(
        key: const ValueKey('b'),
        style: TextStyle(fontWeight: FontWeight.values[8]),
        padding: EdgeInsets.symmetric(horizontal: text.isEmpty ? 0 : 2),
        decoration: BoxDecoration(color: color),
        opacity: opacity,
        placed: placed ? const SizedBox(width: 3, height: 3) : null,
        children: [InlineText(text), const InlineBreak()],
      ),
      InlineAtom(child: SizedBox(width: atom, height: 10)),
    ];

    Future<RenderInlineFlow> pump(WidgetTester t, List<InlineNode> nodes) async {
      log.clear();
      await t.pumpWidget(
        _page(
          _Counted(
            log,
            child: InlineFlow(font: font, style: const TextStyle(fontSize: 10), children: nodes),
          ),
        ),
      );
      return t.renderObject(find.byType(InlineFlow));
    }

    setUp(() => log = []);

    testWidgets('neither lays out nor paints', (t) async {
      final flow = await pump(t, content());
      final first = latest, rect = flow.fragmentsOf(first);
      expect(log, ['layout', 'paint']);
      expect(rect, isNotEmpty);
      await pump(t, content());
      expect(log, isEmpty);
      // The flow answers for the nodes it was last given.
      expect(latest, isNot(same(first)));
      expect(flow.fragmentsOf(latest), rect);
      expect(flow.boxRects.keys, [const ValueKey('b')]);
    });

    testWidgets('NEGATIVE: does where anything in it differs', (t) async {
      final flow = await pump(t, content());
      final width = flow.boxRects.values.single.width;
      await pump(t, content(text: 'bolder'));
      expect(log, ['layout', 'paint']);
      expect(flow.boxRects.values.single.width, greaterThan(width));
      await pump(t, content(color: const Color(0xFF0000FF)));
      expect(log, contains('paint'));
      await pump(t, content(opacity: 0.5));
      expect(log, contains('paint'));
      await pump(t, content(placed: true));
      expect(log, contains('layout'));
      await pump(t, content(placed: true)..removeLast());
      expect(log, contains('layout'));
    });

    testWidgets('an atom of another size, in nodes otherwise the same, lays it out', (t) async {
      final flow = await pump(t, content());
      final width = flow.getMaxIntrinsicWidth(double.infinity);
      await pump(t, content(atom: 190));
      expect(log, contains('layout'));
      expect(flow.getMaxIntrinsicWidth(double.infinity), greaterThan(width));
      expect(t.getSize(find.byWidgetPredicate((w) => w is SizedBox && w.width == 190)), const Size(190, 10));
    });
  });

  group('HtmlSelectValue keeps its label clear of the chevron', () {
    const long = '35mm Natural Film (Balanced)';
    const width = 150.0, height = 40.0;

    Widget select(GlobalKey key, String shown, {TextDirection direction = TextDirection.ltr, bool chevron = true}) {
      const style = TextStyle(fontFamily: 'Fx', fontSize: 14, height: 20 / 14, color: Color(0xFF000000));
      return Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: SizedBox(
                width: width,
                height: height,
                child: HtmlSelect(
                  options: const [long, 'Kodak'],
                  child: HtmlSelectValue(
                    showChevron: chevron,
                    style: style,
                    restChild: LineBox(
                      lineHeight: 20,
                      ascent: 15,
                      child: Text(shown, softWrap: false, overflow: TextOverflow.visible, style: style),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    /// The columns of the picture that hold ink.
    Future<Set<int>> inked(WidgetTester t, GlobalKey key) async {
      final data = await _pixels(t, key);
      return {
        for (var y = 0; y < height; y++)
          for (var x = 0; x < width; x++)
            if (data[(y * width.toInt() + x) * 4] < 200) x,
      };
    }

    for (final direction in TextDirection.values) {
      testWidgets('a label longer than the box, ${direction.name}', (t) async {
        final key = GlobalKey();
        await t.pumpWidget(select(key, long, direction: direction));
        final ink = await inked(t, key);
        // The 10px chevron at the end, and before it no ink for most of the 8px
        // that part them: a last glyph may lean 2px into it.
        final ltr = direction == TextDirection.ltr;
        final gap = ltr ? [for (var x = 134; x < 140; x++) x] : [for (var x = 10; x < 16; x++) x];
        expect(ink.intersection(gap.toSet()), isEmpty);
        expect(ink.any((x) => ltr ? x > 140 : x < 10), isTrue, reason: 'the chevron');
        expect(ink.any((x) => ltr ? x > 110 && x < 134 : x > 16 && x < 40), isTrue, reason: 'the label');
      });
    }

    testWidgets('one chosen since clips short of it', (t) async {
      final key = GlobalKey();
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: FormOverlay(child: select(key, 'Kodak')),
          ),
        ),
      );
      await t.tap(find.byType(HtmlSelect));
      await t.pumpAndSettle();
      await t.tap(find.text(long).last);
      await t.pumpAndSettle();
      final selected = t.widget<Text>(
        find.descendant(of: find.byType(HtmlSelectValue), matching: find.text(long).hitTestable()).first,
      );
      expect(selected.overflow, TextOverflow.clip);
      final gap = {for (var x = 134; x < 140; x++) x};
      expect((await inked(t, key)).intersection(gap), isEmpty);
    });

    testWidgets('NEGATIVE: a label that fits is drawn whole', (t) async {
      final with_ = GlobalKey(), without = GlobalKey();
      await t.pumpWidget(select(with_, 'Kodak gjpq'));
      final a = await inked(t, with_);
      await t.pumpWidget(select(without, 'Kodak gjpq', chevron: false));
      final b = await inked(t, without);
      expect(a.where((x) => x < 134), b);
    });
  });
}
