// A FLEX LINE INSIDE A ROOM MEASURED BEFORE LAYOUT (CSS Sizing 3 §5.2.1;
// CSS Flexbox 1 §9.2): an outer flex line asks a nested `Inset(room: true)`
// round a `FlexLine` for its intrinsic width (while the room has no width yet,
// caching each item's Flutter proxy intrinsics with zero share), then for its
// dry layout at a definite width, and then lays it out. Because Flutter proxies
// (`DecoratedBox`, `Padding`) keep cached intrinsic widths across the dry pass,
// `freshMinIntrinsicWidth` / `freshMaxIntrinsicWidth` bypass stale proxy caches
// while a room is dry-offering a new width, preserving definite shares for
// `ShrinkWidth` / `MinContentWidth` / `IntrinsicWidth`, exact `least`/`most`
// clamping, pre-resolved children, and `AspectRatio` height deflation.
// `RenderInset`'s dry layout and dry baseline paths restore `_offered` on exit
// so `performLayout` still invalidates fixed-constraint dependants on resize.
import 'package:css_box/css_box.dart';
import 'package:css_box/src/dry.dart' show dryLastBaselineOf;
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

Widget _fixedConstraintHeader(double blockWidth) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: SizedBox(
      width: blockWidth,
      height: 40,
      child: Inset(
        key: const ValueKey('room'),
        insets: EdgeInsets.zero,
        room: true,
        child: Inset(
          insets: const EdgeInsets.symmetric(horizontal: -195),
          shares: const EdgeInsets.symmetric(horizontal: 0.5),
          child: ColoredBox(
            key: const ValueKey('border'),
            color: const Color(0xFF000000),
            child: Inset(
              insets: const EdgeInsets.symmetric(horizontal: 195),
              shares: const EdgeInsets.symmetric(horizontal: -0.5),
              least: EdgeInsets.zero,
              ofRoom: true,
              child: const SizedBox.expand(key: ValueKey('content')),
            ),
          ),
        ),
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

  testWidgets('definite room shares stay included for ShrinkWidth, MinContentWidth, and IntrinsicWidth', (
    tester,
  ) async {
    for (final (name, wrap) in <(String, Widget Function(Widget))>[
      ('ShrinkWidth', (c) => ShrinkWidth(key: const ValueKey('outer'), child: c)),
      ('MinContentWidth', (c) => MinContentWidth(key: const ValueKey('outer'), child: c)),
      ('IntrinsicWidth', (c) => IntrinsicWidth(key: const ValueKey('outer'), child: c)),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: Inset(
                insets: EdgeInsets.zero,
                room: true,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: wrap(
                    Inset(
                      insets: EdgeInsets.zero,
                      shares: const EdgeInsets.only(right: 0.1),
                      ofRoom: true,
                      child: const SizedBox(key: ValueKey('inner'), width: 60, height: 10),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(const ValueKey('outer'))).width, closeTo(90.0, 1e-6), reason: name);
      expect(tester.getSize(find.byKey(const ValueKey('inner'))).width, closeTo(60.0, 1e-6), reason: name);
    }
  });

  testWidgets('FlexLine respects clamped frames, pre-resolved children, and vertical share height deflation', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: Inset(
              insets: EdgeInsets.zero,
              room: true,
              child: FlexLine(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // max(0, 10px - 10% of 300) == 0 -> total 60px, not 40px.
                  FlexCell(
                    shrink: 0,
                    frame: const EdgeInsets.only(right: 10),
                    frameFraction: const EdgeInsets.only(right: -0.1),
                    child: const Inset(
                      key: ValueKey('floored'),
                      insets: EdgeInsets.only(right: 10),
                      shares: EdgeInsets.only(right: -0.1),
                      least: EdgeInsets.zero,
                      ofRoom: true,
                      child: SizedBox(width: 60, height: 10),
                    ),
                  ),
                  // min(10px, 10% of 300) == 10 -> total 70px, not 90px.
                  FlexCell(
                    shrink: 0,
                    frameFraction: const EdgeInsets.only(right: 0.1),
                    child: const Inset(
                      key: ValueKey('capped'),
                      insets: EdgeInsets.zero,
                      shares: EdgeInsets.only(right: 0.1),
                      most: EdgeInsets.only(right: 10),
                      ofRoom: true,
                      child: SizedBox(width: 60, height: 10),
                    ),
                  ),
                  // Pre-resolved Padding without Inset(ofRoom: true) is not double-counted.
                  const FlexCell(
                    shrink: 0,
                    frameFraction: EdgeInsets.only(left: 0.5),
                    child: Padding(
                      key: ValueKey('preresolved'),
                      padding: EdgeInsets.only(left: 150),
                      child: SizedBox(width: 40, height: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const ValueKey('floored'))).width, closeTo(60.0, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('capped'))).width, closeTo(70.0, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('preresolved'))).width, closeTo(190.0, 1e-6));

    // Vertical percentage share deflates finite height for AspectRatio inside a room.
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            height: 100,
            child: Inset(
              insets: EdgeInsets.zero,
              room: true,
              child: const FlexLine(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlexCell(
                    shrink: 0,
                    frameFraction: EdgeInsets.only(top: 0.1),
                    child: Inset(
                      key: ValueKey('aspect'),
                      insets: EdgeInsets.zero,
                      shares: EdgeInsets.only(top: 0.1),
                      ofRoom: true,
                      child: AspectRatio(aspectRatio: 2, child: SizedBox.shrink()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // 10% of 300px room = 30px top inset -> 70px remaining height * ratio 2 = 140px width.
    expect(tester.getSize(find.byKey(const ValueKey('aspect'))).width, closeTo(140.0, 1e-6));
  });

  testWidgets('dry baselines on Inset(room: true) use the dry width rather than the previous live width', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Inset(
              key: const ValueKey('room'),
              insets: EdgeInsets.zero,
              room: true,
              child: const Inset(
                insets: EdgeInsets.zero,
                shares: EdgeInsets.only(top: 0.1),
                ofRoom: true,
                child: LineBox(child: Text('A', style: _style)),
              ),
            ),
          ),
        ),
      ),
    );
    final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
    final at200 = room.getDryBaseline(const BoxConstraints.tightFor(width: 200), TextBaseline.alphabetic)!;
    final at300 = room.getDryBaseline(const BoxConstraints.tightFor(width: 300), TextBaseline.alphabetic)!;
    final lastAt200 = dryLastBaselineOf(room, const BoxConstraints.tightFor(width: 200), TextBaseline.alphabetic)!;
    final lastAt300 = dryLastBaselineOf(room, const BoxConstraints.tightFor(width: 300), TextBaseline.alphabetic)!;

    // 10% of 300 (30) vs 10% of 200 (20): baseline shifts down by exactly +10px.
    expect(at300 - at200, closeTo(10.0, 1e-6));
    expect(lastAt300 - lastAt200, closeTo(10.0, 1e-6));
  });

  testWidgets('computeDryLayout restores offered width so fixed-constraint dependants still update on resize', (
    tester,
  ) async {
    await tester.pumpWidget(_fixedConstraintHeader(300));
    expect(tester.getSize(find.byKey(const ValueKey('border'))).width, 390);
    expect(tester.getSize(find.byKey(const ValueKey('content'))).width, 300);

    // Dry query at 500 must not leave `_offered = 500` behind before real layout runs at 500.
    final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
    room.getDryLayout(const BoxConstraints.tightFor(width: 500, height: 40));

    // Resize room to 500: the inner border box stays 390px wide (unchanged constraints),
    // yet the dependant Inset(ofRoom: true) MUST still relayout so content grows 300 -> 390.
    await tester.pumpWidget(_fixedConstraintHeader(500));
    expect(tester.getSize(find.byKey(const ValueKey('border'))).width, 390);
    expect(tester.getSize(find.byKey(const ValueKey('content'))).width, 390);
  });

  testWidgets('fixed-width LastBaseline wrapper inside Inset(room: true) updates dry size outside the hatch', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Inset(
              key: const ValueKey('room'),
              insets: EdgeInsets.zero,
              room: true,
              child: const SizedBox(
                width: 50,
                child: LastBaseline(
                  child: Inset(insets: EdgeInsets.zero, shares: EdgeInsets.only(bottom: 0.1), ofRoom: true),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
    // Outside debugCheckingIntrinsics, LastBaseline receives tight width 50 at
    // both 200 and 300 yet must bypass its cached dry layout when the room offers 300.
    expect(room.getDryLayout(const BoxConstraints(maxWidth: 200)).height, closeTo(20.0, 1e-6));
    expect(room.getDryLayout(const BoxConstraints(maxWidth: 300)).height, closeTo(30.0, 1e-6));
    expect(room.getDryLayout(const BoxConstraints(maxWidth: 200)).height, closeTo(20.0, 1e-6));
  });

  testWidgets('mutating Inset(ofRoom: true) share at fixed room 300 invalidates FlexLine and IntrinsicWidth parents', (
    tester,
  ) async {
    Widget tree(double rightShare) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          child: Inset(
            insets: EdgeInsets.zero,
            room: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FlexLine(
                  children: [
                    FlexCell(
                      child: Inset(
                        key: const ValueKey('flex_item'),
                        insets: EdgeInsets.zero,
                        shares: EdgeInsets.only(right: rightShare),
                        ofRoom: true,
                        child: const SizedBox(width: 60, height: 10),
                      ),
                    ),
                  ],
                ),
                IntrinsicWidth(
                  key: const ValueKey('iw'),
                  child: Inset(
                    insets: EdgeInsets.zero,
                    shares: EdgeInsets.only(right: rightShare),
                    ofRoom: true,
                    child: const SizedBox(width: 60, height: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(0.1));
    expect(tester.getSize(find.byKey(const ValueKey('flex_item'))).width, closeTo(90.0, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('iw'))).width, closeTo(90.0, 1e-6));

    // Changing right share from 10% -> 20% at unchanged room width 300 must cross
    // tight relayout boundaries and grow both FlexLine cell and IntrinsicWidth 90 -> 120.
    await tester.pumpWidget(tree(0.2));
    expect(tester.getSize(find.byKey(const ValueKey('flex_item'))).width, closeTo(120.0, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('iw'))).width, closeTo(120.0, 1e-6));
  });

  testWidgets(
    'FlexLine dry layout bypasses cached Padding under LastBaseline and IntrinsicWidth after intrinsic query',
    (tester) async {
      for (final wrapWithIntrinsic in [false, true]) {
        final child = Padding(
          padding: EdgeInsets.zero,
          child: const Inset(
            insets: EdgeInsets.zero,
            shares: EdgeInsets.only(right: 0.1),
            ofRoom: true,
            child: SizedBox(width: 60, height: 10),
          ),
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: Inset(
                key: const ValueKey('room'),
                insets: EdgeInsets.zero,
                room: true,
                child: FlexLine(
                  children: [
                    FlexCell(
                      child: wrapWithIntrinsic ? IntrinsicWidth(child: child) : LastBaseline(child: child),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
        // Live layout ran at 800px wide: 60 + 10% * 800 = 140px is cached on Padding.
        expect(room.getMaxIntrinsicWidth(double.infinity), closeTo(140.0, 1e-6));
        // Dry layout at 300px must bypass cached Padding (140) and compute 60 + 10% * 300 = 90px.
        final dry = room.getDryLayout(const BoxConstraints(maxWidth: 300));
        expect(dry.width, closeTo(90.0, 1e-6));

        // Also test after an unbounded (roomless) max-intrinsic query caches 60px on Padding.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: UnconstrainedBox(
                child: Inset(
                  key: const ValueKey('unbounded_room'),
                  insets: EdgeInsets.zero,
                  room: true,
                  child: FlexLine(
                    children: [
                      FlexCell(
                        child: wrapWithIntrinsic ? IntrinsicWidth(child: child) : LastBaseline(child: child),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final uRoom = tester.renderObject<RenderBox>(find.byKey(const ValueKey('unbounded_room')));
        expect(uRoom.getMaxIntrinsicWidth(double.infinity), closeTo(60.0, 1e-6));
        expect(uRoom.getDryLayout(const BoxConstraints(maxWidth: 300)).width, closeTo(90.0, 1e-6));
      }
    },
  );

  testWidgets('Padding wrapper under fixed SizedBox updates dry layout, dry baseline, and fits: true accurately', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Inset(
              key: const ValueKey('room'),
              insets: EdgeInsets.zero,
              room: true,
              child: const SizedBox(
                width: 50,
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Inset(
                    insets: EdgeInsets.zero,
                    shares: EdgeInsets.only(top: 0.1),
                    ofRoom: true,
                    child: LineBox(child: Text('A', style: _style)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
    final h200 = room.getDryLayout(const BoxConstraints(maxWidth: 200)).height;
    final h300 = room.getDryLayout(const BoxConstraints(maxWidth: 300)).height;
    expect(h300 - h200, closeTo(10.0, 1e-6));

    // Must not trigger Flutter's box.dart:2127 cached dry baseline assert and must shift +10px.
    final b200 = room.getDryBaseline(const BoxConstraints(maxWidth: 200), TextBaseline.alphabetic)!;
    final b300 = room.getDryBaseline(const BoxConstraints(maxWidth: 300), TextBaseline.alphabetic)!;
    expect(b300 - b200, closeTo(10.0, 1e-6));

    // With fits: true, dry layout must match live layout (5px = 10% of fitted 50px width, not 0px).
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Inset(
            key: const ValueKey('fits_room'),
            insets: EdgeInsets.zero,
            room: true,
            fits: true,
            child: const SizedBox(
              width: 50,
              child: Padding(
                padding: EdgeInsets.zero,
                child: Inset(insets: EdgeInsets.zero, shares: EdgeInsets.only(top: 0.1), ofRoom: true),
              ),
            ),
          ),
        ),
      ),
    );
    final fitsRoom = tester.renderObject<RenderBox>(find.byKey(const ValueKey('fits_room')));
    expect(fitsRoom.getDryLayout(const BoxConstraints(maxWidth: 300)).height, closeTo(5.0, 1e-6));
    expect(tester.getSize(find.byKey(const ValueKey('fits_room'))).height, closeTo(5.0, 1e-6));
  });

  testWidgets('Tracks dry layout updates fixed-width Padding cell across room widths', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Tracks(
              key: const ValueKey('tracks'),
              columns: const [TrackSize.flex(1)],
              children: const [
                TrackCell(
                  room: true,
                  width: 50,
                  child: Padding(
                    padding: EdgeInsets.zero,
                    child: Inset(insets: EdgeInsets.zero, shares: EdgeInsets.only(bottom: 0.1), ofRoom: true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final tracks = tester.renderObject<RenderBox>(find.byKey(const ValueKey('tracks')));
    expect(tracks.getDryLayout(const BoxConstraints.tightFor(width: 200)).height, closeTo(20.0, 1e-6));
    expect(tracks.getDryLayout(const BoxConstraints.tightFor(width: 300)).height, closeTo(30.0, 1e-6));
  });

  testWidgets('Tracks live resize then mutating tight Padding room cell share invalidates auto-row height', (
    tester,
  ) async {
    Widget tree(double width, double bottomShare) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: Tracks(
            key: const ValueKey('tracks_live'),
            columns: const [TrackSize.flex(1)],
            children: [
              TrackCell(
                room: true,
                width: 50,
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Inset(
                    insets: EdgeInsets.zero,
                    shares: EdgeInsets.only(bottom: bottomShare),
                    ofRoom: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(200, 0.1));
    expect(tester.getSize(find.byKey(const ValueKey('tracks_live'))).height, closeTo(20.0, 1e-6));

    // Live resize 200 -> 300: auto-row becomes 30px and preserves dependency through Padding.
    await tester.pumpWidget(tree(300, 0.1));
    expect(tester.getSize(find.byKey(const ValueKey('tracks_live'))).height, closeTo(30.0, 1e-6));

    // Mutate only the cell's bottom share 10% -> 20% at fixed room 300: auto-row must grow 30 -> 60.
    await tester.pumpWidget(tree(300, 0.2));
    expect(tester.getSize(find.byKey(const ValueKey('tracks_live'))).height, closeTo(60.0, 1e-6));
  });

  testWidgets('KeptUnderHatch.markNeedsLayout clears actual baseline cache after intrinsic query and share mutation', (
    tester,
  ) async {
    Widget tree(double topShare) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: Inset(
            insets: EdgeInsets.zero,
            room: true,
            child: Row(
              key: const ValueKey('row'),
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Inset(
                  key: const ValueKey('bl_item'),
                  insets: EdgeInsets.zero,
                  shares: EdgeInsets.only(top: topShare),
                  ofRoom: true,
                  child: const LineBox(child: Text('A', style: _style)),
                ),
                const LineBox(
                  key: ValueKey('peer'),
                  child: Text('B', style: _style),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(0.1));
    final item = tester.renderObject<RenderBox>(find.byKey(const ValueKey('bl_item')));
    // Trigger _uncachedQueried via an intrinsic width query before mutating topShare.
    item.getMaxIntrinsicWidth(double.infinity);
    final peerTopBefore = tester.getTopLeft(find.byKey(const ValueKey('peer'))).dy;

    // Mutate top share 10% (20px) -> 20% (40px): actual baseline cache MUST clear so peer shifts down +20px.
    await tester.pumpWidget(tree(0.2));
    final peerTopAfter = tester.getTopLeft(find.byKey(const ValueKey('peer'))).dy;
    expect(peerTopAfter - peerTopBefore, closeTo(20.0, 1e-6));
  });

  testWidgets('FlexLine with start alignment inside Inset(room: true) updates dry height and baseline across widths', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: Inset(
              key: const ValueKey('room'),
              insets: EdgeInsets.zero,
              room: true,
              child: const FlexLine(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FlexCell(
                    child: SizedBox(
                      width: 50,
                      child: Padding(
                        padding: EdgeInsets.zero,
                        child: Inset(
                          insets: EdgeInsets.zero,
                          shares: EdgeInsets.only(top: 0.1),
                          ofRoom: true,
                          child: LineBox(child: Text('A', style: _style)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final room = tester.renderObject<RenderBox>(find.byKey(const ValueKey('room')));
    final h200 = room.getDryLayout(const BoxConstraints(maxWidth: 200)).height;
    final h300 = room.getDryLayout(const BoxConstraints(maxWidth: 300)).height;
    expect(h300 - h200, closeTo(10.0, 1e-6));

    final b200 = room.getDryBaseline(const BoxConstraints(maxWidth: 200), TextBaseline.alphabetic)!;
    final b300 = room.getDryBaseline(const BoxConstraints(maxWidth: 300), TextBaseline.alphabetic)!;
    expect(b300 - b200, closeTo(10.0, 1e-6));
  });

  testWidgets('Tracks intrinsic query preserves live room width for subsequent tight Inset-only relayout', (
    tester,
  ) async {
    Widget tree(double topShare) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          height: 100,
          child: Tracks(
            key: const ValueKey('fixed_grid'),
            columns: const [TrackSize.fixed(300)],
            rows: const [TrackSize.fixed(100)],
            children: [
              TrackCell(
                room: true,
                width: 50,
                height: 100,
                child: Inset(
                  insets: EdgeInsets.zero,
                  shares: EdgeInsets.only(top: topShare),
                  ofRoom: true,
                  child: const AspectRatio(key: ValueKey('cell_aspect'), aspectRatio: 0.5, child: SizedBox.shrink()),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(0.1));
    // 10% of 300px column = 30px top inset -> child starts at dy = 30, height = 70.
    expect(tester.getTopLeft(find.byKey(const ValueKey('cell_aspect'))).dy, closeTo(30.0, 1e-6));

    // Intrinsic query must restore live _rooms[cell] = 300 instead of leaving infinity behind.
    final grid = tester.renderObject<RenderBox>(find.byKey(const ValueKey('fixed_grid')));
    grid.getMaxIntrinsicWidth(double.infinity);

    // Mutate only the tight Inset's top share 10% -> 20%: must resolve 20% * 300 = 60px, not 0px.
    await tester.pumpWidget(tree(0.2));
    expect(tester.getTopLeft(find.byKey(const ValueKey('cell_aspect'))).dy, closeTo(60.0, 1e-6));
  });

  testWidgets('outer Tracks intrinsic query preserves live room width inside a column subgrid', (tester) async {
    Widget tree(double topShare) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          child: Tracks(
            key: const ValueKey('outer_grid'),
            columns: const [TrackSize.fixed(300)],
            rows: const [TrackSize.maxContent],
            children: [
              TrackCell(
                subgrid: true,
                child: Tracks(
                  subgridColumns: true,
                  rows: const [TrackSize.fixed(100)],
                  children: [
                    TrackCell(
                      room: true,
                      width: 50,
                      height: 100,
                      child: Inset(
                        insets: EdgeInsets.zero,
                        shares: EdgeInsets.only(top: topShare),
                        ofRoom: true,
                        child: const AspectRatio(
                          key: ValueKey('subgrid_aspect'),
                          aspectRatio: 0.5,
                          child: SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(0.1));
    expect(tester.getTopLeft(find.byKey(const ValueKey('subgrid_aspect'))).dy, closeTo(30.0, 1e-6));

    // Outer host intrinsic query invokes _subgridHeight; must restore sub._rooms[cell] = 300.
    final outer = tester.renderObject<RenderBox>(find.byKey(const ValueKey('outer_grid')));
    outer.getMaxIntrinsicWidth(double.infinity);

    // Mutate only the tight Inset's top share 10% -> 20%: must resolve 20% * 300 = 60px, not 0px.
    await tester.pumpWidget(tree(0.2));
    expect(tester.getTopLeft(find.byKey(const ValueKey('subgrid_aspect'))).dy, closeTo(60.0, 1e-6));
  });
}
