import 'dart:ui' show CheckedState, Tristate;

import 'package:css_box/rendering.dart';
import 'package:css_box/runtime.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The painter of the first picture under [type].
dynamic _painter(WidgetTester t, Type type) =>
    t.widget<CustomPaint>(find.descendant(of: find.byType(type), matching: find.byType(CustomPaint)).first).painter;

Color _fill(WidgetTester t, Type type) =>
    (t
                .widget<DecoratedBox>(find.descendant(of: find.byType(type), matching: find.byType(DecoratedBox)).first)
                .decoration
            as BoxDecoration)
        .color!;

/// [child] on a page of 800 by 600, on a phone set light or dark.
Widget _host(Widget child, {bool themeDark = false, bool platformDark = false, TextStyle style = const TextStyle()}) =>
    MaterialApp(
      theme: themeDark ? ThemeData.dark() : ThemeData.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(800, 600),
          platformBrightness: platformDark ? Brightness.dark : Brightness.light,
        ),
        child: DefaultTextStyle(style: style, child: child),
      ),
    );

const _darkInk = Color(0xFFF3F6FA);

void main() {
  for (final request in [false, true]) {
    final within = request ? 'in a request scope' : 'in a FormOverlay with no Navigator';

    testWidgets('a select $within lists its options and takes one that is on', (t) async {
      String? changed;
      final page = Align(
        alignment: Alignment.topLeft,
        child: HtmlSelect(
          options: const [
            HtmlSelectOption(label: 'Choose'),
            HtmlSelectOption(label: 'Locked', disabled: true),
            HtmlSelectOption(label: 'Plan', value: 'one'),
            HtmlSelectOption(label: 'Plan', value: 'two'),
          ],
          onChanged: (value) => changed = value,
          child: const SizedBox(width: 140, height: 40, child: HtmlSelectValue(restChild: Text('Choose'))),
        ),
      );
      await t.pumpWidget(
        request
            ? MaterialApp(home: HtmlRequestScope(child: page))
            : Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: const MediaQueryData(size: Size(800, 600)),
                  child: FormOverlay(child: page),
                ),
              ),
      );
      await t.tap(find.byType(HtmlSelect));
      await t.pumpAndSettle();
      expect(find.text('Locked'), findsOneWidget);
      await t.tap(find.text('Locked'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(changed, isNull);
      await t.tap(find.text('Plan').last);
      await t.pumpAndSettle();
      expect(find.text('Locked'), findsNothing);
      expect(find.text('Plan'), findsOneWidget);
      expect(changed, 'two');
    });

    testWidgets('a select $within starts at its first option that is on, and stays open as the page builds', (t) async {
      String? changed;
      Widget build() {
        final page = Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 180,
            height: 40,
            child: HtmlSelect(
              // Not `const`: other objects, and the same options.
              // ignore: prefer_const_literals_to_create_immutables
              options: [
                const HtmlSelectOption(label: 'Locked', disabled: true),
                HtmlSelectOption(label: 'First', value: 'first'.toLowerCase()),
                const HtmlSelectOption(label: 'Last', value: 'end'),
              ],
              onChanged: (v) => changed = v,
              child: const HtmlSelectValue(restChild: Text('Locked')),
            ),
          ),
        );
        return MaterialApp(
          home: Scaffold(
            body: request ? HtmlRequestScope(child: page) : FormOverlay(child: page),
          ),
        );
      }

      await t.pumpWidget(build());
      expect(find.text('First').hitTestable(), findsOneWidget);
      await t.tap(find.byType(HtmlSelect));
      await t.pumpAndSettle();
      await t.pumpWidget(build());
      await t.pumpAndSettle();
      await t.tap(find.text('Last'));
      await t.pumpAndSettle();
      expect(changed, 'end');
      expect(find.text('Last').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('a select given its options as labels, and its index, works as it did in 0.2.2', (t) async {
    const select = HtmlSelect(
      options: ['Old', 'New', 'Newer'],
      initialIndex: 1,
      child: SizedBox(width: 140, height: 40, child: HtmlSelectValue(restChild: Text('New'))),
    );
    expect(select.initialIndex, 1);
    expect(
      [for (final o in select.options) (o.label, o.value, o.disabled)],
      [('Old', 'Old', false), ('New', 'New', false), ('Newer', 'Newer', false)],
    );
    await t.pumpWidget(_host(const Align(alignment: Alignment.topLeft, child: select)));
    await t.tap(find.byType(HtmlSelect));
    await t.pumpAndSettle();
    await t.tap(find.text('Old'));
    await t.pumpAndSettle();
    expect(find.text('Old').hitTestable(), findsOneWidget);
  });

  testWidgets('a select outside any overlay does nothing, and Enter opens one inside', (t) async {
    const select = Align(
      alignment: Alignment.topLeft,
      child: HtmlSelect(
        options: ['One', 'Two'],
        child: SizedBox(width: 140, height: 40, child: HtmlSelectValue(restChild: Text('One'))),
      ),
    );
    await t.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: select));
    await t.tap(find.byType(HtmlSelect));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.text('Two').hitTestable(), findsNothing);
    await t.pumpWidget(_host(select));
    Focus.of(t.element(find.byType(HtmlSelectValue))).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Two').hitTestable(), findsOneWidget);
  });

  group('ink', () {
    for (final (themeDark, platformDark, inherited, stated) in [
      (false, false, Colors.white, null),
      (false, false, Colors.white, Colors.green),
      (false, true, null, null),
      (true, false, null, null),
    ]) {
      testWidgets('theme dark $themeDark, phone dark $platformDark, inherited $inherited, stated $stated', (t) async {
        await t.pumpWidget(
          _host(
            Column(
              children: [
                HtmlDateField(color: stated, icon: const HtmlDatePickerIcon(), child: const Text('Today')),
                SizedBox(
                  width: 180,
                  height: 40,
                  child: HtmlSelect(
                    options: const ['Choice', 'Another'],
                    child: HtmlSelectValue(
                      style: TextStyle(color: stated),
                      showChevron: true,
                      restChild: const Text('Choice'),
                    ),
                  ),
                ),
              ],
            ),
            themeDark: themeDark,
            platformDark: platformDark,
            style: TextStyle(color: inherited),
          ),
        );
        final want = stated ?? inherited ?? _darkInk;
        for (final label in ['Today', 'Choice']) {
          expect(DefaultTextStyle.of(t.element(find.text(label).first)).style.color, want);
        }
        expect(_painter(t, HtmlDatePickerIcon).color, want);
        expect(_painter(t, HtmlSelectValue).color, want);
      });
    }

    for (final themeDark in [false, true]) {
      testWidgets('a page with no dark styles stays light on a dark phone, theme dark $themeDark', (t) async {
        const controls = Align(
          alignment: Alignment.topLeft,
          child: Column(
            children: [
              SizedBox.square(dimension: 20, child: HtmlCheckbox(checked: false)),
              SizedBox.square(dimension: 20, child: HtmlRadio(selected: false)),
              SizedBox(width: 180, height: 20, child: HtmlRangeInput(initialValue: 20, paintTrackAtRest: true)),
              SizedBox(
                width: 180,
                height: 40,
                child: HtmlSelect(
                  options: ['First', 'Next'],
                  child: HtmlSelectValue(restChild: Text('First')),
                ),
              ),
            ],
          ),
        );
        for (final page in const [
          HtmlRequestScope(hasDarkStyles: false, child: controls),
          FormOverlay(hasDarkStyles: false, child: controls),
          // One inside that does not say is as the one outside.
          HtmlRequestScope(hasDarkStyles: false, child: FormOverlay(child: controls)),
        ]) {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(_host(page, themeDark: themeDark, platformDark: true));
          final surface = themeDark ? const Color(0xFF242831) : Colors.white;
          expect(_fill(t, HtmlCheckbox), surface);
          expect(_fill(t, HtmlRadio), surface);
          expect(_painter(t, HtmlRangeInput).trackColor, themeDark ? const Color(0xFF4A5361) : const Color(0xFFEFEFEF));
          await t.tap(find.byType(HtmlSelect));
          await t.pumpAndSettle();
          final list = t.widget<DecoratedBox>(
            find.ancestor(of: find.text('Next'), matching: find.byType(DecoratedBox)).first,
          );
          expect((list.decoration as BoxDecoration).color, themeDark ? const Color(0xFF1F242D) : Colors.white);
        }
      });
    }

    testWidgets('NEGATIVE: on a page that does not say, a dark phone draws them dark', (t) async {
      await t.pumpWidget(
        _host(
          const Center(child: SizedBox.square(dimension: 20, child: HtmlCheckbox(checked: false))),
          platformDark: true,
        ),
      );
      expect(_fill(t, HtmlCheckbox), const Color(0xFF242831));
    });
  });

  group('HtmlTextInput', () {
    testWidgets('edits in the text around it, over which its own style wins', (t) async {
      for (final color in [null, Colors.blue]) {
        await t.pumpWidget(
          _host(
            Center(
              child: SizedBox(
                key: ValueKey(color),
                width: 180,
                height: 40,
                child: HtmlTextInput(
                  restChild: const Text('Edit'),
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            style: const TextStyle(color: Colors.black, fontSize: 17),
          ),
        );
        await t.tap(find.text('Edit'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(EditableText), 'Visible');
        await t.pump();
        final edit = t.widget<EditableText>(find.byType(EditableText));
        expect(edit.controller.text, 'Visible');
        expect(edit.style.color, color ?? Colors.black);
        expect(edit.cursorColor, edit.style.color);
        expect((edit.style.fontSize, edit.style.fontWeight), (17, FontWeight.bold));
      }
    });

    testWidgets('tells what is typed, submitted, focused and emptied', (t) async {
      final log = <String>[];
      final controller = TextEditingController(text: 'a');
      addTearDown(controller.dispose);
      await t.pumpWidget(
        _host(
          Center(
            child: SizedBox(
              width: 180,
              height: 40,
              child: HtmlTextInput(
                controller: controller,
                initialValue: 'a',
                placeholder: 'Name',
                keyboardType: TextInputType.name,
                onChanged: (v) => log.add('changed $v'),
                onSubmitted: (v) => log.add('submitted $v'),
                onFocusChanged: (v) => log.add('focus $v'),
                onEmptyChanged: (v) => log.add('empty $v'),
                restChild: const Text('a'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('a'));
      await t.pumpAndSettle();
      expect(t.widget<EditableText>(find.byType(EditableText)).keyboardType, TextInputType.name);
      await t.enterText(find.byType(EditableText), '');
      await t.pump();
      expect(find.text('Name'), findsOneWidget);
      await t.enterText(find.byType(EditableText), 'bo');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(log, ['focus true', 'empty true', 'changed ', 'empty false', 'changed bo', 'submitted bo', 'focus false']);
      expect(controller.text, 'bo');
    });

    testWidgets('a password is not read out at rest', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(
        _host(
          const Center(
            child: HtmlTextInput(
              label: 'Password',
              obscureText: true,
              initialValue: 'hunter2',
              restChild: SizedBox(width: 100, height: 20),
            ),
          ),
        ),
      );
      final data = t.getSemantics(find.byType(HtmlTextInput)).getSemanticsData();
      expect(data.label, 'Password');
      expect(data.value, '\u{2022}' * 7);
      expect(data.flagsCollection.isObscured, isTrue);
      handle.dispose();
    });
  });

  testWidgets('a select clips a long chosen label and keeps tight clearance before the chevron', (t) async {
    const long = 'A very long option label that exceeds the box width';
    await t.pumpWidget(
      _host(
        const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 120,
            height: 36,
            child: HtmlSelect(
              options: ['Short', long],
              child: HtmlSelectValue(showChevron: true, restChild: Text('Short')),
            ),
          ),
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
    expect(selected.softWrap, isFalse);
    expect(selected.overflow, TextOverflow.clip);

    final labelBox = t.getRect(
      find.descendant(of: find.byType(HtmlSelectValue), matching: find.byType(ClipRect)).first,
    );
    final chevronBox = t.getRect(
      find.descendant(of: find.byType(HtmlSelectValue), matching: find.byType(CustomPaint)).first,
    );
    expect(chevronBox.width, 10);
    expect(chevronBox.left - labelBox.right, 8);
  });

  testWidgets('HtmlRangeInput tells each value it comes to, in steps', (t) async {
    final log = <double>[];
    await t.pumpWidget(
      _host(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 218, height: 20, child: HtmlRangeInput(initialValue: 0, step: 25, onChanged: log.add)),
        ),
      ),
    );
    await t.tapAt(const Offset(109, 10));
    await t.pump();
    await t.tapAt(const Offset(112, 10));
    await t.pump();
    await t.tapAt(const Offset(217, 10));
    await t.pump();
    expect(log, [50, 100]);
  });

  testWidgets('HtmlRangeInput native rail paints 8px track with 1px crisp border stroke', (t) async {
    await t.pumpWidget(
      _host(
        const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 160, height: 20, child: HtmlRangeInput(initialValue: 50, paintTrackAtRest: true)),
        ),
      ),
    );
    final track = find.descendant(of: find.byType(HtmlRangeInput), matching: find.byType(CustomPaint)).first;
    expect(
      track,
      paints
        ..rrect(
          rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 6, 160, 8), const Radius.circular(4)),
          style: PaintingStyle.fill,
          color: const Color(0xFFEFEFEF),
        )
        ..rrect(
          rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0.5, 6.5, 159, 7), const Radius.circular(3.5)),
          style: PaintingStyle.stroke,
          strokeWidth: 1.0,
        )
        ..rrect(
          rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 6, 80, 8), const Radius.circular(4)),
          style: PaintingStyle.fill,
          color: const Color(0xFF0075FF),
        ),
    );

    // Explicit trackHeight omits the native border and honors the given height.
    await t.pumpWidget(
      _host(
        const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 160,
            height: 20,
            child: HtmlRangeInput(initialValue: 50, trackHeight: 4, paintTrackAtRest: true),
          ),
        ),
      ),
    );
    expect(
      track,
      paints
        ..rrect(
          rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 8, 160, 4), const Radius.circular(2)),
          style: PaintingStyle.fill,
        )
        ..rrect(
          rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 8, 80, 4), const Radius.circular(2)),
          style: PaintingStyle.fill,
        ),
    );
    expect(track, paintsExactlyCountTimes(#drawRRect, 2));

    // Compact height <= 8px omits the native border.
    await t.pumpWidget(
      _host(
        const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 160, height: 6, child: HtmlRangeInput(initialValue: 50, paintTrackAtRest: true)),
        ),
      ),
    );
    expect(track, paintsExactlyCountTimes(#drawRRect, 2));
  });

  testWidgets('HtmlCheckbox and HtmlRadio show their state, in the accent stated', (t) async {
    final handle = t.ensureSemantics();
    const accent = Color(0xFF7A3E00);
    await t.pumpWidget(
      _host(
        const Column(
          children: [
            SizedBox.square(
              dimension: 20,
              child: HtmlCheckbox(checked: true, accentColor: accent, label: 'Agree'),
            ),
            SizedBox.square(dimension: 20, child: HtmlRadio(selected: true, label: 'Monthly', enabled: false)),
          ],
        ),
      ),
    );
    expect(_fill(t, HtmlCheckbox), accent);
    final box = t.getSemantics(find.byType(HtmlCheckbox)).getSemanticsData();
    expect((box.label, box.flagsCollection.isChecked), ('Agree', CheckedState.isTrue));
    final radio = t.getSemantics(find.byType(HtmlRadio)).getSemanticsData();
    expect((radio.label, radio.flagsCollection.isEnabled), ('Monthly', Tristate.isFalse));
    handle.dispose();
  });

  group('HtmlDateField', () {
    const text = TextStyle(fontSize: 10, height: 1);
    Widget field({double? width, bool expand = false}) => _host(
      Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width ?? double.infinity),
          child: HtmlDateField(
            expand: expand,
            icon: const HtmlDatePickerIcon(),
            child: const Text('2026', style: text),
          ),
        ),
      ),
    );
    RenderBox box(WidgetTester t) =>
        t.renderObject<RenderBox>(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_HtmlDateLayout'));

    testWidgets('its icon follows the text, or ends the room it fills, and goes where neither fits', (t) async {
      // The text is 40 wide and the icon 17 (14 and 3 after it).
      await t.pumpWidget(field());
      expect(box(t).size, const Size(40 + 8 + 17, 14));
      await t.pumpWidget(field(width: 200, expand: true));
      expect(box(t).size, const Size(200, 14));
      expect(t.getTopLeft(find.byType(HtmlDatePickerIcon)).dx, 183);
      await t.pumpWidget(field(width: 50));
      expect(box(t).size.width, 50);
      expect(t.getSize(find.text('2026')).width, 50 - 17 - 8);
      await t.pumpWidget(field(width: 15));
      expect(box(t).size.width, 15);
      expect(box(t), isNot(paints..rrect()));
      expect(t.takeException(), isNull);
    });

    testWidgets('it answers dry the size and baseline it is laid out at', (t) async {
      for (final width in [null, 200.0, 50.0, 15.0]) {
        for (final expand in [false, true]) {
          await t.pumpWidget(field(width: width, expand: expand));
          final b = box(t);
          expect(b.getDryLayout(b.constraints), b.size, reason: '$width');
          final dry = b.getDryBaseline(b.constraints, TextBaseline.alphabetic);
          final text = t.renderObject<RenderBox>(find.byType(RichText));
          expect(
            dry,
            dryBaselineOf(text, text.constraints, TextBaseline.alphabetic)! +
                text.localToGlobal(Offset.zero, ancestor: b).dy,
            reason: '$width',
          );
        }
      }
    });
  });
}
