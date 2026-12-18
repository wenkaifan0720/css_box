// A FLEX LINE INSIDE A ROOM MEASURED BEFORE LAYOUT (CSS Sizing 3 §5.2.1;
// CSS Flexbox 1 §9.2): an outer flex line asks a nested `Inset(room: true)`
// round a `FlexLine` for its intrinsic width (while the room has no width yet,
// caching each item's Flutter proxy intrinsics with zero share), then for its
// dry layout at a definite width, and then lays it out. Because the item's
// Flutter proxies (`DecoratedBox`, `Padding`) keep their cached intrinsic
// widths across the dry pass, `RenderInset`'s intrinsic widths exclude room
// shares and `FlexLine` adds `frameFraction * frameRoom` itself; and
// `RenderInset.computeDryLayout` restores `_offered` on exit so `performLayout`
// still invalidates dependants when the room width changes.
import 'package:css_box/css_box.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The test font draws every glyph 14px wide; one line is 18px tall.
const _style = TextStyle(fontSize: 14, height: 18 / 14);

Widget _item(String key, String text, {double share = 0.05}) => FlexCell(
  frame: const EdgeInsets.only(right: 1),
  frameFraction: EdgeInsets.only(right: share),
  child: DecoratedBox(
    key: ValueKey('$key.box'),
    decoration: const BoxDecoration(border: Border(right: BorderSide())),
    child: Padding(
      padding: const EdgeInsets.only(right: 1),
      child: Inset(
        insets: EdgeInsets.zero,
        shares: EdgeInsets.only(right: share),
        least: EdgeInsets.zero,
        ofRoom: true,
        child: LineBox(
          key: ValueKey(key),
          child: Text(text, style: _style),
        ),
      ),
    ),
  ),
);

Widget _nestedBar({double minOledWidth = 360}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 600,
      child: FlexLine(
        key: const ValueKey('outer'),
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const FlexCell(child: SizedBox(width: 80, height: 24)),
          FlexCell(
            min: minOledWidth,
            frame: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
            child: Padding(
              key: const ValueKey('oled'),
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
              child: Inset(
                insets: EdgeInsets.zero,
                room: true,
                child: FlexLine(
                  key: const ValueKey('inner'),
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [_item('a', '124 BPM'), _item('b', 'D MIN'), _item('c', '4/4')],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('nested FlexLine items with percentage padding stay single-line after intrinsic + dry measurement', (
    tester,
  ) async {
    await tester.pumpWidget(_nestedBar());
    expect(tester.takeException(), isNull);

    // Room width is 360 - 34 = 326; 5% right padding is 16.3px.
    // "D MIN" is 5 * 14 = 70px wide on one line (18px tall).
    final bText = tester.getSize(find.byKey(const ValueKey('b')));
    final bBox = tester.getSize(find.byKey(const ValueKey('b.box')));
    final inner = tester.getSize(find.byKey(const ValueKey('inner')));
    final oled = tester.getSize(find.byKey(const ValueKey('oled')));

    expect(bText.height, 18.0);
    expect(bText.width, closeTo(70.0, 1e-6));
    expect(bBox.width, closeTo(70.0 + 1.0 + 326.0 * 0.05, 1e-6));
    expect(inner.height, 18.0);
    expect(oled.height, 34.0);
  });

  testWidgets('computeDryLayout on Inset(room: true) restores offered width before performLayout', (tester) async {
    await tester.pumpWidget(_nestedBar(minOledWidth: 360));
    final oledBox = tester.renderObject<RenderBox>(find.byKey(const ValueKey('oled')));
    // Dry query at a wider width must not clobber the room's offered width for the laid-out tree.
    final dryWide = oledBox.getDryLayout(const BoxConstraints.tightFor(width: 500));
    expect(dryWide.height, 34.0);
    expect(tester.getSize(find.byKey(const ValueKey('b.box'))).width, closeTo(70.0 + 1.0 + 326.0 * 0.05, 1e-6));

    // Resizing to that same width still updates dependants cleanly.
    await tester.pumpWidget(_nestedBar(minOledWidth: 500));
    expect(tester.getSize(find.byKey(const ValueKey('b.box'))).width, closeTo(70.0 + 1.0 + 466.0 * 0.05, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('b'))).height, 18.0);
  });
}
