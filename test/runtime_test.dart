import 'package:css_box/runtime.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Interact tracks hover and pointer press state', (tester) async {
    var lastHover = false;
    var lastPress = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Interact(
            cursor: SystemMouseCursors.click,
            builder: (context, hovered, pressed) {
              lastHover = hovered;
              lastPress = pressed;
              return const SizedBox(width: 80, height: 40);
            },
          ),
        ),
      ),
    );
    expect(lastHover, isFalse);
    expect(lastPress, isFalse);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byType(Interact)));
    await tester.pump();
    expect(lastHover, isTrue);

    await gesture.down(tester.getCenter(find.byType(Interact)));
    await tester.pump();
    expect(lastPress, isTrue);

    await gesture.up();
    await tester.pump();
    expect(lastPress, isFalse);
  });

  testWidgets('RouteScope dispatches routes to onNavigate', (tester) async {
    String? navigated;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RouteScope(
          onNavigate: (route) => navigated = route,
          child: Builder(
            builder: (context) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => RouteScope.go(context, '/detail'),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GestureDetector));
    expect(navigated, '/detail');
  });

  testWidgets('DarkScheme, ResponsiveContext, and ResponsiveWidth work', (tester) async {
    bool? isDark;
    double? w;
    double? h;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(1024, 768), platformBrightness: Brightness.dark),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              isDark = context.isDark;
              w = context.w;
              h = context.h;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(isDark, isTrue);
    expect(w, 1024);
    expect(h, 768);
    expect(390.0.bp('sm', {768: 'md', 1024: 'lg'}), 'sm');
    expect(800.0.bp('sm', {768: 'md', 1024: 'lg'}), 'md');
    expect(1024.0.bp('sm', {768: 'md', 1024: 'lg'}), 'lg');
  });

  testWidgets('FormOverlay, HtmlSelect, HtmlTextInput, HtmlRangeInput, KeyframeDriver mount cleanly', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
          child: FormOverlay(
            child: Column(
              children: [
                const HtmlTextInput(restChild: Text('Email'), placeholder: 'Email'),
                const SizedBox(width: 120, height: 24, child: HtmlRangeInput(initialValue: 40)),
                const HtmlSelect(
                  options: ['One', 'Two'],
                  child: HtmlSelectValue(restChild: Text('One'), showChevron: true),
                ),
                KeyframeDriver(
                  duration: const Duration(milliseconds: 300),
                  restValue: 0.5,
                  builder: (_, anim, _) => Text('v=${anim.value}'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('One'), findsWidgets);
    expect(find.text('v=0.5'), findsOneWidget);
    await tester.tap(find.byType(HtmlSelect));
    await tester.pump();
    expect(find.text('Two'), findsOneWidget);
    await tester.tap(find.text('Two'));
    await tester.pump();
    expect(find.text('Two'), findsOneWidget);
    unfocus();
  });
}
