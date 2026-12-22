import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:css_box/css_box.dart';

// The test view is 800x600, and this page scrolls in it: 300 above the
// table, a head row 50 tall and twenty rows of 100 under it (the table 2050
// tall, from 300 to 2350 down the page), 1000 after it.
Widget _page(ScrollController c, {required Widget Function(Widget) head, required Key headKey}) => Directionality(
  textDirection: TextDirection.ltr,
  child: SingleChildScrollView(
    controller: c,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 300),
        TableBox(
          width: 800,
          children: [
            TableSlot(
              row: 0,
              column: 0,
              child: head(
                SizedBox(
                  key: headKey,
                  height: 50,
                  child: const ColoredBox(color: Color(0xFF0000FF)),
                ),
              ),
            ),
            for (var i = 1; i <= 20; i++)
              TableSlot(
                row: i,
                column: 0,
                child: const SizedBox(height: 100, child: ColoredBox(color: Color(0xFFFF0000))),
              ),
          ],
        ),
        const SizedBox(height: 1000),
      ],
    ),
  ),
);

void main() {
  testWidgets('a sticky box in a table cell goes no further than the table, its block', (tester) async {
    final c = ScrollController(), head = GlobalKey();
    await tester.pumpWidget(
      _page(
        c,
        head: (w) => Sticky(top: 0, child: w),
        headKey: head,
      ),
    );
    c.jumpTo(1000);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(head)).dy, 0);
    c.jumpTo(2302);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(head)).dy, -2);
  });
}
