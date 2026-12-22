import 'package:css_box/src/paint_order.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The order a press is asked in is the paint order, back to front: a view
// paints its slivers last to first, so that a pinned header, the first, is
// over what the slivers after it hang under it.
void main() {
  Widget sliver(String key) => SliverToBoxAdapter(key: ValueKey(key), child: const SizedBox(height: 40));

  Future<void> pump(WidgetTester tester, {Key? center}) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: CustomScrollView(center: center, slivers: [sliver('a'), sliver('b'), sliver('c')]),
    ),
  );

  List<RenderObject> painted(WidgetTester tester) =>
      childrenInPaintOrder(tester.renderObject<RenderViewport>(find.byType(Viewport)));

  List<RenderObject> slivers(WidgetTester tester, List<String> keys) => [
    for (final k in keys) tester.renderObject(find.byKey(ValueKey(k), skipOffstage: false)),
  ];

  testWidgets('a view paints its slivers last to first', (tester) async {
    await pump(tester);
    expect(painted(tester), slivers(tester, ['c', 'b', 'a']));
  });

  testWidgets('those before its centre are painted first, in the order held', (tester) async {
    await pump(tester, center: const ValueKey('b'));
    expect(painted(tester), slivers(tester, ['a', 'c', 'b']));
  });

  testWidgets('NEGATIVE: a stack paints its children in the order held', (tester) async {
    await tester.pumpWidget(
      const Stack(
        textDirection: TextDirection.ltr,
        children: [
          SizedBox(key: ValueKey('a')),
          SizedBox(key: ValueKey('b')),
        ],
      ),
    );
    expect(childrenInPaintOrder(tester.renderObject(find.byType(Stack))), slivers(tester, ['a', 'b']));
  });
}
