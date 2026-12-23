import 'dart:io';

import 'package:css_box/states.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(Widget child, {double width = 800, Brightness brightness = Brightness.light}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(size: Size(width, 600), platformBrightness: brightness),
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

const _off = Color(0xFF000000), _on = Color(0xFFFF0000);

/// A box whose colour its owner's states choose.
class _Box extends StatelessWidget {
  const _Box(this.states);

  final Map<WidgetStatesConstraint, Color> states;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 50, height: 50, child: ColoredBox(color: context.state(states)));
}

Color _color(WidgetTester t, [Finder? of]) =>
    t.widget<ColoredBox>(find.descendant(of: of ?? find.byType(_Box), matching: find.byType(ColoredBox))).color;

Future<TestGesture> _mouse(WidgetTester t) async {
  final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: const Offset(400, 400));
  return mouse;
}

void main() {
  tearDown(() => CssStates.forced.value = const {});

  test('cssKey writes a state as a selector does', () {
    expect(cssKey(WidgetState.hovered), ':hover');
    expect(cssKey(WidgetState.pressed), ':active');
    expect(cssKey(~WidgetState.selected), ':not(:checked)');
    expect(cssKey(WidgetState.hovered & ~WidgetState.disabled), ':hover:not(:disabled)');
    expect(cssKey(const CssState('card:hover')), 'card:hover');
    expect(cssKey(focusVisible), ':focus-visible');
    expect(cssKey(focusWithin), ':focus-within');
    expect(() => cssKey(WidgetState.hovered | WidgetState.pressed), throwsArgumentError);
  });

  test('a CssState joins with others as a WidgetState does', () {
    const focused = {WidgetState.focused}, both = {WidgetState.focused, WidgetState.hovered};
    final and = focusWithin & WidgetState.hovered, or = focusWithin | WidgetState.hovered, not = ~focusWithin;
    expect(
      [
        for (final c in [and, or, not]) c.isSatisfiedBy(focused),
      ],
      [false, true, false],
    );
    expect(
      [
        for (final c in [and, or, not]) c.isSatisfiedBy(both),
      ],
      [true, true, false],
    );
    expect(
      [
        for (final c in [and, or, not]) c.isSatisfiedBy(const {}),
      ],
      [false, false, true],
    );
    expect((and & not).isSatisfiedBy(both), isFalse);
    expect(and, focusWithin & WidgetState.hovered);
    expect(and.hashCode, (focusWithin & WidgetState.hovered).hashCode);
    expect(and, isNot(or));
    expect(not, ~focusWithin);
    expect((WidgetState.hovered & focusWithin).isSatisfiedBy(both), isTrue);
  });

  test('Steps jumps at the end of each step, or at its start', () {
    expect(
      [
        for (final x in [0.1, 0.3, 0.6, 0.9]) const Steps(4).transform(x),
      ],
      [0, 0.25, 0.5, 0.75],
    );
    expect(
      [
        for (final x in [0.1, 0.3, 0.6, 0.9]) const Steps(4, start: true).transform(x),
      ],
      [0.25, 0.5, 0.75, 1],
    );
  });

  test('Timing.widths is the last whose range the viewport is in', () {
    const a = Timing(100, Curves.linear), b = Timing(200, Curves.ease);
    const timing = Timing.widths({480: a, 768: b});
    expect(timing.at(320), Timing.none);
    expect(timing.at(480), a);
    expect(timing.at(1024), b);
    expect(a.at(1024), a);
  });

  group('StateOwner', () {
    testWidgets('hover and press choose what is under it, the first key that is on', (t) async {
      const pressed = Color(0xFF0000FF);
      await t.pumpWidget(
        _page(
          const CssStates(
            child: StateOwner(
              hover: true,
              press: true,
              child: _Box({WidgetState.pressed: pressed, WidgetState.hovered: _on, WidgetState.any: _off}),
            ),
          ),
        ),
      );
      expect(_color(t), _off);
      final mouse = await _mouse(t);
      await mouse.moveTo(const Offset(10, 10));
      await t.pump();
      expect(_color(t), _on);
      await mouse.down(const Offset(10, 10));
      await t.pump();
      expect(_color(t), pressed);
      await mouse.up();
      await t.pump();
      expect(_color(t), _on);
      await mouse.moveTo(const Offset(400, 400));
      await t.pump();
      expect(_color(t), _off);
    });

    testWidgets('a transition runs to the state and back, each at its timing', (t) async {
      await t.pumpWidget(
        _page(
          const CssStates(
            child: StateOwner(
              hover: true,
              motion: {':hover': Timing(100, Curves.linear, back: Timing(200, Curves.linear))},
              child: _Box({WidgetState.hovered: _on, WidgetState.any: _off}),
            ),
          ),
        ),
      );
      final mouse = await _mouse(t);
      await mouse.moveTo(const Offset(10, 10));
      await t.pump();
      expect(_color(t), _off);
      await t.pump(const Duration(milliseconds: 50));
      expect(_color(t), Color.lerp(_off, _on, 0.5));
      await t.pump(const Duration(milliseconds: 60));
      expect(_color(t), _on);
      await mouse.moveTo(const Offset(400, 400));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(_color(t), Color.lerp(_on, _off, 0.5));
      await t.pumpAndSettle();
      expect(_color(t), _off);
    });

    testWidgets('another element reads it by its id', (t) async {
      await t.pumpWidget(
        _page(
          CssStates(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StateOwner(id: 'card', hover: true, child: SizedBox(width: 50, height: 50)),
                Builder(
                  builder: (context) => Text(
                    '${context.stateOf('title', {const CssState('card:hover'): 'over', WidgetState.any: 'out'})}'
                    ' ${context.isOn(WidgetState.hovered, 'card')}',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('out false'), findsOneWidget);
      final mouse = await _mouse(t);
      await mouse.moveTo(const Offset(10, 10));
      await t.pump();
      expect(find.text('over true'), findsOneWidget);
    });

    testWidgets('focus shows as :focus-visible where the keyboard moves it, and always as :focus', (t) async {
      addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
      for (final (strategy, visible) in [
        (FocusHighlightStrategy.alwaysTraditional, _on),
        (FocusHighlightStrategy.alwaysTouch, _off),
      ]) {
        FocusManager.instance.highlightStrategy = strategy;
        await t.pumpWidget(
          _page(
            CssStates(
              key: ValueKey(strategy),
              child: const StateOwner(
                focus: true,
                child: Column(
                  children: [
                    _Box({focusVisible: _on, WidgetState.any: _off}),
                    _Box({WidgetState.focused: _on, WidgetState.any: _off}),
                    _Box({focusWithin: _on, WidgetState.any: _off}),
                  ],
                ),
              ),
            ),
          ),
        );
        List<Color> shown() => [for (var i = 0; i < 3; i++) _color(t, find.byType(_Box).at(i))];
        expect(shown(), [_off, _off, _off]);
        Focus.of(t.element(find.byType(_Box).first)).requestFocus();
        await t.pump();
        await t.pump();
        expect(shown(), [visible, _on, _on]);
      }
    });

    testWidgets('keeps the app\'s own controller in step, both ways', (t) async {
      final controller = WidgetStatesController();
      addTearDown(controller.dispose);
      await t.pumpWidget(
        _page(
          CssStates(
            child: StateOwner(
              hover: true,
              controller: controller,
              child: const _Box({WidgetState.hovered: _on, WidgetState.any: _off}),
            ),
          ),
        ),
      );
      controller.update(WidgetState.hovered, true);
      await t.pump();
      expect(_color(t), _on);
      controller.update(WidgetState.hovered, false);
      await t.pump();
      expect(_color(t), _off);
      final mouse = await _mouse(t);
      await mouse.moveTo(const Offset(10, 10));
      await t.pump();
      expect(controller.value, contains(WidgetState.hovered));
    });
  });

  group('StateToggle', () {
    Widget tab(String name, List<String> log) => StateToggle(
      toggle: '$name:checked',
      group: 'tabs',
      onChanged: (on) => log.add('$name $on'),
      child: Builder(builder: (context) => Text('$name ${context.isOn(WidgetState.selected, name)}')),
    );

    testWidgets('one of a group turns the others off', (t) async {
      final log = <String>[];
      await t.pumpWidget(
        _page(
          CssStates(
            groups: const {
              'tabs': ['a:checked', 'b:checked'],
            },
            child: Column(children: [tab('a', log), tab('b', log)]),
          ),
        ),
      );
      await t.tap(find.text('a false'));
      await t.pump();
      expect((find.text('a true').evaluate().length, find.text('b false').evaluate().length), (1, 1));
      await t.tap(find.text('b false'));
      await t.pump();
      expect((find.text('a false').evaluate().length, find.text('b true').evaluate().length), (1, 1));
      expect(log, ['a true', 'b true']);
    });

    testWidgets('toggles, opens and closes its owner\'s own state', (t) async {
      Widget button(String action) => StateToggle(toggle: ':checked', action: action, child: Text(action));
      await t.pumpWidget(
        _page(
          CssStates(
            child: StateOwner(
              child: Column(
                children: [
                  button('toggle'),
                  button('open'),
                  button('close'),
                  const _Box({WidgetState.selected: _on, WidgetState.any: _off}),
                ],
              ),
            ),
          ),
        ),
      );
      for (final (action, want) in [
        ('toggle', _on),
        ('toggle', _off),
        ('open', _on),
        ('open', _on),
        ('close', _off),
        ('close', _off),
      ]) {
        await t.tap(find.text(action));
        await t.pump();
        expect(_color(t), want, reason: action);
      }
    });
  });

  testWidgets('a state forced from outside is on, and the dark scheme is one', (t) async {
    const page = CssStates(
      child: StateOwner(
        id: 'a',
        child: _Box({WidgetState.hovered: _on, CssState('scheme:dark'): Color(0xFFFFFFFF), WidgetState.any: _off}),
      ),
    );
    await t.pumpWidget(_page(page));
    CssStates.forced.value = const {'a:hover'};
    await t.pump();
    expect(_color(t), _on);
    CssStates.forced.value = const {};
    await t.pumpWidget(_page(page, brightness: Brightness.dark));
    expect(_color(t), const Color(0xFFFFFFFF));
  });

  testWidgets('keyframes run their iterations, and stay where they fill', (t) async {
    double at() => double.parse(t.widget<Text>(find.byType(Text)).data!);
    Widget page(CssAnimation animation) => _page(
      CssStates(
        key: UniqueKey(),
        animations: {'anim:x': animation},
        child: Builder(
          builder: (context) => Text('${context.keyframes('anim:x', -1.0, const [0, 0.5, 1], const [0.0, 10.0, 0.0])}'),
        ),
      ),
    );
    const linear = Curves.linear;
    await t.pumpWidget(page(const CssAnimation(ms: 100, delay: 50, iterations: 2, curve: linear)));
    await t.pump();
    expect(at(), -1, reason: 'its delay');
    await t.pump(const Duration(milliseconds: 75));
    expect(at(), moreOrLessEquals(5));
    await t.pump(const Duration(milliseconds: 100));
    expect(at(), moreOrLessEquals(5), reason: 'the second');
    await t.pump(const Duration(milliseconds: 200));
    expect(at(), -1, reason: 'over, and fills nothing');
    await t.pumpWidget(page(const CssAnimation(ms: 100, iterations: 0.5, fill: 'both', curve: linear)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(at(), 10);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a screen that ran no transition is taken out with no error', (t) async {
    await t.pumpWidget(_page(const CssStates(child: SizedBox())));
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
  });

  test('runtime.dart adds none of this to a BuildContext', () {
    expect(File('lib/runtime.dart').readAsStringSync(), isNot(contains('css_states')));
    expect(File('lib/states.dart').readAsStringSync(), contains('CssStateReads'));
  });
}
