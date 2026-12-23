import 'package:css_box/css_box.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _ToggleCell extends StatefulWidget {
  const _ToggleCell();

  @override
  State<_ToggleCell> createState() => _ToggleCellState();
}

class _ToggleCellState extends State<_ToggleCell> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: () => setState(() => _open = !_open),
          child: const SizedBox(height: 16, child: Text('Read')),
        ),
        if (_open) const SizedBox(height: 24, child: Text('Answer')),
      ],
    );
  }
}

void main() {
  testWidgets('TableBox re-measures row height when cell content expands inside TableShift + Padding', (t) async {
    const row1Key = ValueKey('row1');
    await t.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: TableBox(
              fixed: true,
              children: [
                TableSlot(
                  row: 0,
                  column: 0,
                  align: TableAlign.middle,
                  child: Padding(
                    padding: EdgeInsets.all(2),
                    child: TableShift(child: _ToggleCell()),
                  ),
                ),
                TableSlot(
                  row: 0,
                  column: 1,
                  align: TableAlign.middle,
                  child: TableShift(child: SizedBox(height: 22, child: Text('Keep'))),
                ),
                TableSlot(
                  key: row1Key,
                  row: 1,
                  column: 0,
                  align: TableAlign.middle,
                  child: TableShift(child: SizedBox(height: 20, child: Text('Below'))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    final beforeY = t.getTopLeft(find.byKey(row1Key)).dy;
    expect(beforeY, moreOrLessEquals(22, epsilon: 0.1));

    await t.tap(find.text('Read'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Answer'), findsOneWidget);

    final afterY = t.getTopLeft(find.byKey(row1Key)).dy;
    // Row 0 grew from 22 to 16 + 24 + 4 (padding) = 44.
    expect(afterY, moreOrLessEquals(44, epsilon: 0.1));

    // Collapse back to 22 cleanly.
    await t.tap(find.text('Read'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(t.getTopLeft(find.byKey(row1Key)).dy, moreOrLessEquals(22, epsilon: 0.1));
  });
}
