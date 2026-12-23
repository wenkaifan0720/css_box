import 'package:css_box/css_box.dart';
import 'package:css_box/rendering.dart';
import 'package:css_box/runtime.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('css_box 0.2.2 fixes', () {
    testWidgets('LineBox unitless height scales with textScaler (Dynamic Type 1.3x / 1.5x)', (t) async {
      const key = ValueKey('lb');
      for (final scale in const [1.0, 1.3, 1.5]) {
        await t.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 400,
                  child: LineBox(
                    key: key,
                    height: 1.5,
                    child: Text('Dynamic Type', style: TextStyle(fontSize: 16, height: 1.5)),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(t.takeException(), isNull);
        final box = t.renderObject<RenderLineBox>(find.byKey(key));
        final expectedLine = 16.0 * scale * 1.5;
        expect(box.line, moreOrLessEquals(expectedLine, epsilon: 0.05));
        expect(box.size.height, moreOrLessEquals(expectedLine, epsilon: 0.5));
        expect(box.getMaxIntrinsicHeight(400), moreOrLessEquals(box.size.height, epsilon: 0.05));
        expect(
          box.getDryLayout(const BoxConstraints(maxWidth: 400)).height,
          moreOrLessEquals(box.size.height, epsilon: 0.05),
        );
      }
    });

    testWidgets('LineBox guards against IEEE-754 -1 ULP tight-width spurious wrap inside FlexLine chip', (t) async {
      const chipKey = ValueKey('chip');
      const lbKey = ValueKey('lb');
      const style = TextStyle(fontSize: 13.5, height: 1.25);

      // Measure natural single-line height first.
      await t.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: LineBox(
              key: lbKey,
              height: 1.25,
              child: Text('Acoustic insulation', style: style),
            ),
          ),
        ),
      );
      final singleLine = t.renderObject<RenderBox>(find.byKey(lbKey));
      final singleH = singleLine.size.height;
      final exactW = singleLine.getMaxIntrinsicWidth(double.infinity);

      // Handing exactW - 1e-12 (simulating non-dyadic Padding + Row subtraction)
      // must stay on a single line, both laid out and dry.
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: exactW - 1e-12,
              child: const LineBox(
                key: lbKey,
                height: 1.25,
                child: Text('Acoustic insulation', style: style),
              ),
            ),
          ),
        ),
      );
      final tightBox = t.renderObject<RenderBox>(find.byKey(lbKey));
      expect(tightBox.size.height, moreOrLessEquals(singleH, epsilon: 0.05));
      expect(
        tightBox.getDryLayout(BoxConstraints.tightFor(width: exactW - 1e-12)).height,
        moreOrLessEquals(singleH, epsilon: 0.05),
      );

      // Real FlexLine(wrap: true) chip with non-dyadic padding (14.12) + spacing (6.4).
      await t.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 600,
              child: FlexLine(
                wrap: true,
                spacing: 8,
                runSpacing: 8,
                children: [
                  FlexCell(
                    frame: EdgeInsets.symmetric(horizontal: 14.12),
                    child: Padding(
                      key: chipKey,
                      padding: EdgeInsets.symmetric(horizontal: 14.12, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6.4,
                        children: [
                          SizedBox(width: 14, height: 14),
                          Flexible(
                            child: LineBox(
                              key: lbKey,
                              height: 1.25,
                              child: Text('Acoustic insulation', style: style),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byKey(lbKey)).height, moreOrLessEquals(singleH, epsilon: 0.05));

      // Negative control: genuinely narrower box (-20px) STILL wraps onto 2 lines.
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: exactW - 20,
              child: const LineBox(
                key: lbKey,
                height: 1.25,
                child: Text('Acoustic insulation', style: style),
              ),
            ),
          ),
        ),
      );
      expect(t.getSize(find.byKey(lbKey)).height, greaterThan(singleH * 1.5));
    });

    testWidgets('InlineFlow supports soft hyphen U+00AD (unbroken zero-width, broken hyphen, balance & min-content)', (
      t,
    ) async {
      const flowKey = ValueKey('flow');
      const refKey = ValueKey('ref');
      const style = TextStyle(fontSize: 16, height: 1.25);
      const font = InlineFont(size: 16, ascent: 12, descent: 4, lineHeight: 20);

      Widget wrap(double width, Widget child) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      );

      // 1) Unbroken: U+00AD takes zero width (identical to 'Crossborder').
      await t.pumpWidget(
        wrap(
          400,
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InlineFlow(key: flowKey, font: font, style: style, children: [InlineText('Cross\u00ADborder')]),
              InlineFlow(key: refKey, font: font, style: style, children: [InlineText('Crossborder')]),
            ],
          ),
        ),
      );
      final shyBox = t.renderObject<RenderBox>(find.byKey(flowKey));
      final refBox = t.renderObject<RenderBox>(find.byKey(refKey));
      expect(
        shyBox.getMaxIntrinsicWidth(double.infinity),
        moreOrLessEquals(refBox.getMaxIntrinsicWidth(double.infinity), epsilon: 0.01),
      );
      expect(shyBox.size.height, moreOrLessEquals(20, epsilon: 0.1));

      // 2) Min-content width breaks at U+00AD (strictly smaller than unbroken 'Crossborder').
      final minWShy = shyBox.getMinIntrinsicWidth(double.infinity);
      final minWRef = refBox.getMinIntrinsicWidth(double.infinity);
      expect(minWShy, lessThan(minWRef - 10));

      // 3) Greedy break at narrow width: breaks 'Cross\u00ADborder' into 2 lines where 'Crossborder' overflows 1 line.
      // At Ahem 16px, 'Cross-' is 96px and 'border' is 96px, 'Crossborder' is 176px.
      await t.pumpWidget(
        wrap(
          112,
          const InlineFlow(key: flowKey, font: font, style: style, children: [InlineText('Cross\u00ADborder')]),
        ),
      );
      expect(t.getSize(find.byKey(flowKey)).height, moreOrLessEquals(40, epsilon: 0.1));

      // 4) Balanced heading: 'Alpha Beta Cross\u00ADborder Gamma Delta' fits 2 balanced lines with U+00AD
      // where unbroken 'Crossborder' needs 3 lines.
      // Measure at 256px (16 chars @ 16px Ahem):
      // 'Alpha Beta Cross-' = 17 chars (too wide), let's pick exact 288px (18 chars):
      // 'Alpha Beta Cross-' = 17 chars (272px <= 288px), 'border Gamma Delta' = 18 chars (288px <= 288px) -> 2 lines!
      // Without &shy;: 'Alpha Beta' (10), 'Crossborder Gamma' (17), 'Delta' (5) -> 3 lines!
      await t.pumpWidget(
        wrap(
          288,
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InlineFlow(
                key: flowKey,
                font: font,
                style: style,
                textWrap: TextWrapStyle.balance,
                children: [InlineText('Alpha Beta Cross\u00ADborder Gamma Delta')],
              ),
              InlineFlow(
                key: refKey,
                font: font,
                style: style,
                textWrap: TextWrapStyle.balance,
                children: [InlineText('Alpha Beta Crossborder Gamma Delta')],
              ),
            ],
          ),
        ),
      );
      expect(t.getSize(find.byKey(flowKey)).height, moreOrLessEquals(40, epsilon: 0.1));
      expect(t.getSize(find.byKey(refKey)).height, moreOrLessEquals(60, epsilon: 0.1));

      // 5) WhiteSpace.nowrap keeps U+00AD invisible and unbroken.
      await t.pumpWidget(
        wrap(
          112,
          const InlineFlow(
            key: flowKey,
            font: font,
            style: style,
            whiteSpace: WhiteSpace.nowrap,
            children: [InlineText('Cross\u00ADborder')],
          ),
        ),
      );
      expect(t.getSize(find.byKey(flowKey)).height, moreOrLessEquals(20, epsilon: 0.1));
    });

    testWidgets('HtmlSelect draws selected option checkmark with CustomPaint instead of Unicode glyph', (t) async {
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => const Align(
                  alignment: Alignment.topLeft,
                  child: HtmlSelect(
                    options: ['Alpha', 'Beta'],
                    initialIndex: 0,
                    child: SizedBox(width: 120, height: 36, child: Text('Alpha')),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await t.tap(find.text('Alpha'));
      await t.pumpAndSettle();
      expect(find.text('✓'), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}
