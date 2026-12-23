import 'dart:math' as math;

import 'package:css_box/runtime.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

void main() {
  const box = SizedBox(width: 50, height: 50);

  group('HoverRegion', () {
    testWidgets('tells of the first pointer over it and the last to leave', (t) async {
      final log = <bool>[];
      await t.pumpWidget(_page(HoverRegion(onChanged: log.add, child: box)));
      final one = await t.createGesture(kind: PointerDeviceKind.mouse, pointer: 1);
      final two = await t.createGesture(kind: PointerDeviceKind.stylus, pointer: 2);
      addTearDown(one.removePointer);
      addTearDown(two.removePointer);
      await one.addPointer(location: const Offset(200, 200));
      await one.moveTo(const Offset(10, 10));
      await t.pump();
      expect(log, [true]);
      await one.moveTo(const Offset(20, 20));
      await t.pump();
      expect(log, [true]);
      await one.moveTo(const Offset(200, 200));
      await t.pump();
      expect(log, [true, false]);
    });

    testWidgets('takes no hover from what is under it, and shows its cursor', (t) async {
      final log = <String>[];
      await t.pumpWidget(
        _page(
          Stack(
            children: [
              HoverRegion(onChanged: (on) => log.add('under $on'), child: box),
              HoverRegion(cursor: SystemMouseCursors.help, onChanged: (on) => log.add('over $on'), child: box),
            ],
          ),
        ),
      );
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(200, 200));
      await mouse.moveTo(const Offset(10, 10));
      await t.pump();
      expect(log, unorderedEquals(['under true', 'over true']));
      expect(RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.help);
    });

    testWidgets('taken out from under the pointer it tells nothing', (t) async {
      final log = <bool>[];
      await t.pumpWidget(_page(HoverRegion(onChanged: log.add, child: box)));
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(10, 10));
      await t.pump();
      await t.pumpWidget(_page(box));
      await t.pump();
      expect(log, [true]);
      expect(t.takeException(), isNull);
    });
  });

  group('TapAction', () {
    testWidgets('a tap, Enter, Space and both activating intents each call once', (t) async {
      var taps = 0;
      final node = FocusNode();
      addTearDown(node.dispose);
      await t.pumpWidget(_page(TapAction(onTap: () => taps++, focusNode: node, child: box)));
      await t.tap(find.byType(TapAction));
      expect(taps, 1);
      node.requestFocus();
      await t.pump();
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter, LogicalKeyboardKey.space]) {
        taps = 0;
        await t.sendKeyEvent(key);
        expect(taps, 1, reason: key.keyLabel);
      }
      taps = 0;
      Actions.invoke(node.context!, const ActivateIntent());
      expect(taps, 1);
      Actions.invoke(node.context!, const ButtonActivateIntent());
      expect(taps, 2);
    });

    testWidgets('NEGATIVE: with no focus, keys do nothing', (t) async {
      var taps = 0;
      await t.pumpWidget(_page(TapAction(onTap: () => taps++, child: box)));
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(taps, 0);
    });

    testWidgets('all of its box takes the tap, and shows a hand', (t) async {
      var taps = 0;
      await t.pumpWidget(_page(TapAction(onTap: () => taps++, child: box)));
      await t.tapAt(const Offset(3, 47));
      expect(taps, 1);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(10, 10));
      await t.pump();
      expect(RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    });

    testWidgets('autofocus takes focus; canRequestFocus false does not, and still takes a tap', (t) async {
      final node = FocusNode(), kept = FocusNode();
      addTearDown(node.dispose);
      addTearDown(kept.dispose);
      var taps = 0;
      await t.pumpWidget(
        _page(
          Column(
            children: [
              TapAction(onTap: () {}, focusNode: node, autofocus: true, child: box),
              TapAction(
                key: const ValueKey('kept'),
                onTap: () => taps++,
                focusNode: kept,
                canRequestFocus: false,
                child: box,
              ),
            ],
          ),
        ),
      );
      await t.pump();
      expect(node.hasPrimaryFocus, isTrue);
      kept.requestFocus();
      await t.pump();
      expect(kept.hasFocus, isFalse);
      await t.tap(find.byKey(const ValueKey('kept')));
      expect(taps, 1);
    });

    testWidgets('a screen reader taps it', (t) async {
      final handle = t.ensureSemantics();
      var taps = 0;
      await t.pumpWidget(_page(TapAction(onTap: () => taps++, child: const Text('Go'))));
      final node = t.getSemantics(find.text('Go'));
      expect(node, matchesSemantics(label: 'Go', hasTapAction: true, isFocusable: true, hasFocusAction: true));
      t.binding.renderViews.single.owner!.semanticsOwner!.performAction(node.id, SemanticsAction.tap);
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('implicit animations', () {
    const ms100 = Duration(milliseconds: 100), half = Duration(milliseconds: 50);

    testWidgets('AnimatedDecoratedBox runs to a new decoration, and takes no room for its border', (t) async {
      var ended = 0;
      Widget at(Color color, {DecorationPosition position = DecorationPosition.background}) => _page(
        AnimatedDecoratedBox(
          decoration: BoxDecoration(color: color, border: Border.all(width: 5)),
          position: position,
          duration: ms100,
          onEnd: () => ended++,
          child: box,
        ),
      );
      const a = Color(0xFFFF0000), b = Color(0xFF0000FF);
      Color? shown() => (t.widget<DecoratedBox>(find.byType(DecoratedBox)).decoration as BoxDecoration).color;
      await t.pumpWidget(at(a));
      expect(shown(), a);
      expect(t.hasRunningAnimations, isFalse);
      await t.pumpWidget(at(b, position: DecorationPosition.foreground));
      await t.pump(half);
      expect(shown(), Color.lerp(a, b, 0.5));
      expect(t.widget<DecoratedBox>(find.byType(DecoratedBox)).position, DecorationPosition.foreground);
      await t.pump(half);
      expect(shown(), b);
      await t.pumpAndSettle();
      expect(ended, 1);
      expect(t.getSize(find.byType(AnimatedDecoratedBox)), const Size(50, 50));
    });

    testWidgets('AnimatedTranslate runs to a new offset along its curve', (t) async {
      var ended = 0;
      Widget at(Offset offset) => _page(
        AnimatedTranslate(
          offset: offset,
          duration: ms100,
          curve: Curves.easeIn,
          onEnd: () => ended++,
          child: const SizedBox(key: ValueKey('moved'), width: 50, height: 50),
        ),
      );
      Offset shown() => t.getTopLeft(find.byKey(const ValueKey('moved')));
      await t.pumpWidget(at(const Offset(10, 0)));
      expect(shown(), const Offset(10, 0));
      await t.pumpWidget(at(const Offset(110, 20)));
      await t.pump(half);
      final at50 = Curves.easeIn.transform(0.5);
      expect(shown().dx, moreOrLessEquals(10 + 100 * at50));
      expect(shown().dy, moreOrLessEquals(20 * at50));
      await t.pump(half);
      expect(shown(), const Offset(110, 20));
      await t.pumpAndSettle();
      expect(ended, 1);
    });

    testWidgets('AnimatedRotate runs to a new angle, in radians, about its alignment', (t) async {
      Widget at(double angle, {AlignmentGeometry alignment = Alignment.center}) =>
          _page(AnimatedRotate(angle: angle, alignment: alignment, duration: ms100, child: box));
      double shown() {
        final m = t.widget<Transform>(find.byType(Transform)).transform.storage;
        return math.atan2(m[1], m[0]);
      }

      await t.pumpWidget(at(0));
      expect(shown(), 0);
      await t.pumpWidget(at(math.pi / 2, alignment: Alignment.topLeft));
      await t.pump(half);
      expect(shown(), moreOrLessEquals(math.pi / 4));
      await t.pump(half);
      expect(shown(), moreOrLessEquals(math.pi / 2));
      expect(t.widget<Transform>(find.byType(Transform)).alignment, Alignment.topLeft);
    });

    testWidgets('the child is not built again as they run', (t) async {
      var builds = 0;
      final child = Builder(
        builder: (_) {
          builds++;
          return box;
        },
      );
      Widget at(double v) => _page(
        AnimatedTranslate(
          offset: Offset(v, 0),
          duration: ms100,
          child: AnimatedRotate(
            angle: v,
            duration: ms100,
            child: AnimatedDecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(v)),
              duration: ms100,
              child: child,
            ),
          ),
        ),
      );
      await t.pumpWidget(at(0));
      await t.pumpWidget(at(1));
      await t.pumpAndSettle();
      expect(builds, 1);
    });
  });
}
