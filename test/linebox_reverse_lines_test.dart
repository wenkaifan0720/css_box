import 'dart:ui' as ui;

import 'package:css_box/css_box.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Not `Ahem`: FreeType, on Linux, cuts an em of 1000 units to 9.99998 at
// 10px, and three of them are 29.99995 across. This one's is exact.
const _style = TextStyle(fontFamily: 'FlutterTest', fontSize: 10, height: 1);

void main() {
  testWidgets('vertical-lr paints the first sideways line in the leftmost column', (tester) async {
    const key = ValueKey('paragraph');
    Widget paragraph(bool reverse) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: RotatedBox(
            quarterTurns: 1,
            child: LineBox(
              lineHeight: 10,
              reverseLines: reverse,
              child: const Text('AAA\nA', style: _style),
            ),
          ),
        ),
      ),
    );

    Future<(bool, bool)> tails() async {
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      return (await tester.runAsync(() async {
        final image = await box.toImage();
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        bool ink(int x) => pixels.getUint8(4 * (20 * image.width + x) + 3) != 0;
        final result = (ink(5), ink(15));
        image.dispose();
        return result;
      }))!;
    }

    await tester.pumpWidget(paragraph(false));
    expect(tester.getSize(find.byKey(key)), const Size(20, 30));
    expect(await tails(), (false, true));
    await tester.pumpWidget(paragraph(true));
    expect(tester.getSize(find.byKey(key)), const Size(20, 30));
    expect(await tails(), (true, false));
  });

  testWidgets('a press lands on the line drawn under it', (tester) async {
    final taps = <String>[];
    final first = TapGestureRecognizer()..onTap = () => taps.add('first');
    final second = TapGestureRecognizer()..onTap = () => taps.add('second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    Widget lines(bool reverse) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: LineBox(
          lineHeight: 10,
          reverseLines: reverse,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'AAA\n', recognizer: first),
                TextSpan(text: 'AAA', recognizer: second),
              ],
            ),
            style: _style,
          ),
        ),
      ),
    );

    await tester.pumpWidget(lines(false));
    await tester.tapAt(const Offset(5, 5));
    await tester.tapAt(const Offset(5, 15));
    expect(taps, ['first', 'second']);
    taps.clear();
    await tester.pumpWidget(lines(true));
    await tester.tapAt(const Offset(5, 5));
    await tester.tapAt(const Offset(5, 15));
    expect(taps, ['second', 'first']);
  });
}
