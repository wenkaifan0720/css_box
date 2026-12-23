import 'package:css_box/runtime.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

List<(String, String)> _pairs(HtmlRequest r) => [for (final e in r.entries) (e.key, e.value)];

void main() {
  group('HtmlRequest', () {
    test('is a download where the link names one', () {
      expect(const HtmlRequest.link(uri: '/a').kind, HtmlRequestKind.link);
      expect(const HtmlRequest.link(uri: '/a', download: '').kind, HtmlRequestKind.download);
      expect(const HtmlRequest.form(uri: '/a').kind, HtmlRequestKind.form);
      expect(const HtmlRequest.form(uri: '/a').method, 'GET');
    });

    test('is a fragment where the link is one in the page', () {
      expect(const HtmlRequest.link(uri: '#top').fragment, 'top');
      for (final r in const [
        HtmlRequest.link(uri: '#'),
        HtmlRequest.link(uri: '/a#top'),
        HtmlRequest.form(uri: '#top'),
        HtmlRequest.link(uri: '#top', download: ''),
      ]) {
        expect(r.fragment, isNull, reason: '$r');
      }
    });

    test('is one value with another of the same attributes, repeated names in order', () {
      HtmlRequest form(List<(String, String)> entries) => HtmlRequest.form(
        uri: '/s',
        fields: {for (final (k, v) in entries) k: v},
        entries: [for (final (k, v) in entries) MapEntry(k, v)],
      );
      expect(form([('a', '1'), ('a', '2')]), form([('a', '1'), ('a', '2')]));
      expect(form([('a', '1'), ('a', '2')]).hashCode, form([('a', '1'), ('a', '2')]).hashCode);
      expect(form([('a', '1'), ('a', '2')]), isNot(form([('a', '3'), ('a', '2')])));
      expect(form([('a', '1')]), const HtmlRequest.form(uri: '/s', fields: {'a': '1'}));
      expect(const HtmlRequest.link(uri: '/a', target: '_blank'), isNot(const HtmlRequest.link(uri: '/a')));
    });
  });

  group('HtmlLink', () {
    testWidgets('hands its request to the scope, by a tap and by Enter', (t) async {
      final log = <Object>[];
      const request = HtmlRequest.link(uri: '/pricing', target: '_blank', rel: 'noopener');
      await t.pumpWidget(
        _page(
          HtmlRequestScope(
            onRequest: log.add,
            child: HtmlLink(request: request, onTap: () => log.add('tap'), child: const Text('Pricing')),
          ),
        ),
      );
      await t.tap(find.text('Pricing'));
      expect(log, ['tap', request]);
      log.clear();
      Focus.of(t.element(find.text('Pricing'))).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      expect(log, isEmpty, reason: 'Space scrolls a page past a link');
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(log, ['tap', request]);
    });

    testWidgets('is inert with no handler and with no scope, and read as a link', (t) async {
      final handle = t.ensureSemantics();
      const link = HtmlLink(
        request: HtmlRequest.link(uri: '/a'),
        label: 'Read more',
        child: Text('More'),
      );
      for (final page in [link, const HtmlRequestScope(child: link)]) {
        await t.pumpWidget(_page(page));
        await t.tap(find.text('More'));
        expect(t.takeException(), isNull);
        final data = t.getSemantics(find.byType(HtmlLink)).getSemanticsData();
        expect(data.label, 'Read more');
        expect(data.flagsCollection.isLink, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }
      handle.dispose();
    });
  });

  group('a fragment link', () {
    testWidgets('scrolls to its target and is the page\'s :target', (t) async {
      final requests = <HtmlRequest>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await t.pumpWidget(
        _page(
          SizedBox(
            width: 300,
            height: 200,
            child: HtmlRequestScope(
              onRequest: requests.add,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    const HtmlLink(
                      request: HtmlRequest.link(uri: '#faq'),
                      child: Text('FAQ'),
                    ),
                    const HtmlLink(
                      request: HtmlRequest.link(uri: '#gone'),
                      child: Text('Gone'),
                    ),
                    Builder(builder: (context) => Text('at ${HtmlRequestScope.fragmentOf(context)}')),
                    const SizedBox(height: 500),
                    const HtmlAnchorTarget(
                      id: 'faq',
                      child: SizedBox(height: 400, child: Text('Questions')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('at null'), findsOneWidget);
      await t.tap(find.text('Gone'));
      await t.pumpAndSettle();
      expect(find.text('at gone'), findsOneWidget);
      expect(requests, const [HtmlRequest.link(uri: '#gone')], reason: 'no such target here: the host may know it');
      await t.tap(find.text('FAQ'));
      await t.pumpAndSettle();
      expect(find.text('at faq'), findsOneWidget);
      expect(requests, hasLength(1));
      expect(t.getTopLeft(find.text('Questions')).dy, 0);
    });

    testWidgets('outside a scope there is no fragment', (t) async {
      String? at = 'unset';
      await t.pumpWidget(
        Builder(
          builder: (context) {
            at = HtmlRequestScope.fragmentOf(context);
            return const SizedBox();
          },
        ),
      );
      expect(at, isNull);
    });
  });

  group('HtmlFormScope', () {
    testWidgets('submits what its controls hold now, in their order, and the authored fields after', (t) async {
      final requests = <HtmlRequest>[];
      final note = TextEditingController(text: 'hello');
      addTearDown(note.dispose);
      Widget form({bool news = true}) => _page(
        HtmlRequestScope(
          onRequest: requests.add,
          child: HtmlFormScope(
            child: Column(
              children: [
                const HtmlLink(
                  request: HtmlRequest.form(
                    uri: '/join',
                    method: 'POST',
                    enctype: 'multipart/form-data',
                    fields: {'plan': 'old', 'token': 't1'},
                  ),
                  child: Text('Join'),
                ),
                // Built out of the form's order.
                HtmlFormField(name: 'topic', value: 'news', order: 3, active: news, child: const Text('News')),
                const HtmlFormField(name: 'topic', value: 'jobs', order: 4, child: Text('Jobs')),
                SizedBox(
                  width: 200,
                  height: 20,
                  child: HtmlTextInput(controller: note, fieldName: 'note', restChild: const Text('Note')),
                ),
                const SizedBox(
                  width: 200,
                  height: 20,
                  child: HtmlRangeInput(initialValue: 40, fieldName: 'size', fieldOrder: 1),
                ),
                const SizedBox(
                  width: 200,
                  height: 30,
                  child: HtmlSelect(
                    options: [
                      HtmlSelectOption(label: 'Free', value: 'f'),
                      HtmlSelectOption(label: 'Pro', value: 'p'),
                    ],
                    fieldName: 'plan',
                    fieldOrder: 2,
                    child: HtmlSelectValue(restChild: Text('Free')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpWidget(form());
      await t.tap(find.text('Join'));
      final first = requests.single;
      expect(_pairs(first), [
        ('note', 'hello'),
        ('size', '40'),
        ('plan', 'f'),
        ('topic', 'news'),
        ('topic', 'jobs'),
        ('token', 't1'),
      ]);
      expect((first.uri, first.method, first.enctype), ('/join', 'POST', 'multipart/form-data'));
      expect(first.fields['topic'], 'jobs');

      requests.clear();
      note.text = 'again';
      await t.pumpWidget(form(news: false));
      await t.tapAt(t.getTopLeft(find.byType(HtmlRangeInput)) + const Offset(199, 10));
      await t.pump();
      await t.tap(find.byType(HtmlSelect));
      await t.pumpAndSettle();
      await t.tap(find.text('Pro').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Join'));
      expect(_pairs(requests.single), [
        ('note', 'again'),
        ('size', '100'),
        ('plan', 'p'),
        ('topic', 'jobs'),
        ('token', 't1'),
      ]);
    });

    testWidgets('a control taken out of the form is not submitted', (t) async {
      final requests = <HtmlRequest>[];
      Widget form({required bool field}) => _page(
        HtmlRequestScope(
          onRequest: requests.add,
          child: HtmlFormScope(
            child: Column(
              children: [
                const HtmlLink(
                  request: HtmlRequest.form(uri: '/s'),
                  child: Text('Go'),
                ),
                if (field) const HtmlFormField(name: 'a', value: '1', child: Text('A')),
              ],
            ),
          ),
        ),
      );
      await t.pumpWidget(form(field: true));
      await t.tap(find.text('Go'));
      await t.pumpWidget(form(field: false));
      await t.tap(find.text('Go'));
      expect(
        [for (final r in requests) r.fields],
        [
          {'a': '1'},
          <String, String>{},
        ],
      );
    });

    testWidgets('outside one, a request is as authored', (t) async {
      const request = HtmlRequest.form(uri: '/s', fields: {'q': 'x'});
      await t.pumpWidget(const SizedBox());
      expect(HtmlFormScope.resolveRequest(t.element(find.byType(SizedBox)), request), same(request));
    });
  });

  testWidgets('Escape and a press outside put a select\'s list away', (t) async {
    await t.pumpWidget(
      _page(
        const HtmlRequestScope(
          child: SizedBox(
            width: 400,
            height: 400,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 140,
                height: 30,
                child: HtmlSelect(
                  options: ['One', 'Two'],
                  child: HtmlSelectValue(restChild: Text('One')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Finder list() => find.text('Two').hitTestable();
    await t.tap(find.byType(HtmlSelect));
    await t.pumpAndSettle();
    expect(list(), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(list(), findsNothing);
    await t.tap(find.byType(HtmlSelect));
    await t.pumpAndSettle();
    expect(list(), findsOneWidget);
    await t.tapAt(const Offset(390, 390));
    await t.pumpAndSettle();
    expect(list(), findsNothing);
  });
}
