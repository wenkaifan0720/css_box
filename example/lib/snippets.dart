// The snippets of css_box's README, one function each, so that every one of
// them compiles and lays out: test/readme_test.dart checks that each Dart
// block of the README is in this file, and test/snippets_test.dart pumps
// every function here.
// ignore_for_file: deprecated_member_use
import 'package:css_box/css_box.dart';
import 'package:css_box/legacy.dart';
import 'package:css_box/runtime.dart';
import 'package:flutter/material.dart';

/// Every snippet, by the README section it illustrates.
final snippets = <String, Widget Function()>{
  'LineBox': lineBox,
  'InlineFlow': inlineFlow,
  'GlyphBackgrounds': glyphBackgrounds,
  'LastBaseline': lastBaseline,
  'MiddleBaseline, TopBaseline': middleAndTopBaseline,
  'ShrinkWidth': shrinkWidth,
  'MinContentWidth': minContentWidth,
  'Compressible': compressible,
  'FractionalWidth, FractionalConstraints': fractionalWidth,
  'RatioBox': ratioBox,
  'Inset': inset,
  'Spill': spill,
  'FlexLine, FlexCell': flexLine,
  'Tracks, TrackCell': tracks,
  'FloatFlow, FloatSlot, FloatText': floatFlow,
  'TableBox, TableSlot, TableBand, TableShift': tableBox,
  'TableCaptions': tableCaptions,
  'MultiColumn': multiColumn,
  'Sticky, StickyBlock': sticky,
  'ClipBox': clipBox,
  'ScrollBox': scrollBox,
  'DocumentExtent, FixedLayer': documentExtent,
  'Blend': blend,
  'PictureTile': pictureTile,
  'Shadows': shadows,
  'Borders': borders,
  'Gradients': gradients,
  'Clips': clips,
  'Width bands': widthBands,
};

Widget lineBox() =>
    const SizedBox(width: 48, child: LineBox(child: Text('Unbreakable word')));

Widget inlineFlow() => const InlineFlow(
  font: InlineFont(size: 14, ascent: 13, descent: 3, lineHeight: 20),
  children: [
    InlineText('Pick from the list '),
    InlineBox(
      padding: EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: Color(0xFFFFF3B0)),
      children: [InlineText('or type a name of your own')],
    ),
    InlineText(' and press '),
    InlineAtom(child: SizedBox.square(dimension: 14)),
  ],
);

Widget glyphBackgrounds() => const GlyphBackgrounds(
  child: Text.rich(
    GlyphBackgroundSpan(
      background: LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFFDB2777)],
      ),
      text: 'Gradient words',
      style: TextStyle(color: Color(0x00000000)),
    ),
  ),
);

Widget lastBaseline() => const Row(
  crossAxisAlignment: CrossAxisAlignment.baseline,
  textBaseline: TextBaseline.alphabetic,
  children: [
    Text('Total '),
    LastBaseline(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text('12 items'), Text('USD 48.00')],
      ),
    ),
  ],
);

Widget middleAndTopBaseline() => const Text.rich(
  TextSpan(
    children: [
      TextSpan(text: 'middle '),
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: MiddleBaseline(
          over: 4,
          child: SizedBox.square(
            dimension: 24,
            child: ColoredBox(color: Color(0xFF0EA5E9)),
          ),
        ),
      ),
      TextSpan(text: ' and text-top '),
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: TopBaseline(
          at: 11,
          child: SizedBox.square(
            dimension: 24,
            child: ColoredBox(color: Color(0xFFF97316)),
          ),
        ),
      ),
    ],
  ),
);

Widget shrinkWidth() => const ShrinkWidth(
  child: DecoratedBox(
    decoration: BoxDecoration(color: Color(0xFFE2E8F0)),
    child: Text('as wide as its words, up to the room it has'),
  ),
);

Widget minContentWidth() => const MinContentWidth(
  child: DecoratedBox(
    decoration: BoxDecoration(color: Color(0xFFE2E8F0)),
    child: Text('as narrow as its longest word'),
  ),
);

Widget compressible() => const Row(
  children: [
    Expanded(
      child: Compressible(
        natural: 304,
        child: SizedBox(
          height: 80,
          child: ColoredBox(color: Color(0xFFCBD5E1)),
        ),
      ),
    ),
    Text('beside it'),
  ],
);

Widget fractionalWidth() => const FractionalConstraints(
  maxFactor: 1,
  maxOffset: -32,
  child: FractionalWidth(
    factor: 0.5,
    child: Text('half the room, and no wider than the room less 32'),
  ),
);

Widget ratioBox() => const SizedBox(
  width: 120,
  child: RatioBox(
    aspectRatio: 2,
    child: Text('aspect-ratio: 2, and never shorter than its content'),
  ),
);

Widget inset() => const Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    SizedBox(height: 60, child: ColoredBox(color: Color(0xFF1E293B))),
    Inset(
      insets: EdgeInsets.only(top: -24, left: 16, right: 16),
      child: SizedBox(height: 80, child: ColoredBox(color: Color(0xFFFDE68A))),
    ),
  ],
);

Widget spill() => const SizedBox(
  height: 60,
  child: Spill(
    axis: Axis.vertical,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 100, child: ColoredBox(color: Color(0xFFFECACA))),
      ],
    ),
  ),
);

Widget flexLine() => const FlexLine(
  spacing: 12,
  children: [
    FlexCell(child: Text('a headline that gives up room grudgingly')),
    FlexCell(
      shrink: 3,
      child: Text('a caption that gives up three times as much'),
    ),
    FlexCell(shrink: 0, child: Icon(Icons.chevron_right)),
  ],
);

Widget tracks() => const Tracks(
  columns: [TrackSize.auto, TrackSize.flex(1), TrackSize.fixed(64)],
  spacing: 16,
  runSpacing: 8,
  children: [
    TrackCell(columnSpan: 3, child: Text('A header across all three tracks')),
    Text('Name'),
    Text('A column as wide as the widest item in it'),
    Text('64px'),
    Text('A longer name'),
    Text('shares what is left'),
    Text('64px'),
  ],
);

Widget floatFlow() => const FloatFlow(
  children: [
    FloatSlot(
      float: FloatSide.left,
      width: 80,
      height: 60,
      margin: EdgeInsets.only(right: 8),
      child: ColoredBox(color: Color(0xFFBAE6FD)),
    ),
    FloatText(
      TextSpan(
        text:
            'The lines of this paragraph shorten beside the float, '
            'and run the full width again below it.',
      ),
    ),
  ],
);

Widget tableBox() => const TableBox(
  spacing: Size(8, 4),
  children: [
    TableBand(row: 0, rows: 1, child: ColoredBox(color: Color(0xFFF1F5F9))),
    TableSlot(row: 0, column: 0, child: TableShift(child: Text('Plan'))),
    TableSlot(
      row: 0,
      column: 1,
      child: TableShift(child: Text('Price a month')),
    ),
    TableSlot(row: 1, column: 0, child: TableShift(child: Text('Pro'))),
    TableSlot(
      row: 1,
      column: 1,
      align: TableAlign.middle,
      child: TableShift(child: Text('12')),
    ),
  ],
);

Widget tableCaptions() => TableCaptions(
  above: const [Text('Plans and prices, a caption wider than its table')],
  table: const TableBox(
    children: [
      TableSlot(row: 0, column: 0, child: TableShift(child: Text('Pro'))),
      TableSlot(row: 0, column: 1, child: TableShift(child: Text('12'))),
    ],
  ),
);

Widget multiColumn() => const MultiColumn(
  count: 2,
  gap: 8,
  spaces: [0, 12, 12],
  children: [
    SizedBox(height: 80, child: ColoredBox(color: Color(0xFF1E293B))),
    SizedBox(height: 40, child: ColoredBox(color: Color(0xFF64748B))),
    SizedBox(height: 40, child: ColoredBox(color: Color(0xFFCBD5E1))),
  ],
);

Widget sticky() => SizedBox(
  height: 160,
  child: SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in ['A', 'B', 'C'])
          StickyBlock(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Sticky(top: 0, child: Text('Section $section')),
                const SizedBox(height: 160),
              ],
            ),
          ),
      ],
    ),
  ),
);

Widget clipBox() => const SizedBox(
  width: 120,
  child: ClipBox(
    vertical: false,
    child: Text('cut across, and as tall as its lines', softWrap: false),
  ),
);

Widget scrollBox() => SizedBox(
  height: 100,
  child: ScrollBox(
    vertical: true,
    child: Spill(
      axis: Axis.vertical,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < 12; i++) Text('Row $i')],
      ),
    ),
  ),
);

Widget documentExtent() => const SizedBox(
  height: 120,
  child: SingleChildScrollView(
    child: DocumentExtent(
      child: SizedBox(
        height: 60,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxHeight: 300,
          child: ColoredBox(color: Color(0xFFE0F2FE)),
        ),
      ),
    ),
  ),
);

Widget blend() => const Stack(
  children: [
    SizedBox(
      width: 120,
      height: 60,
      child: ColoredBox(color: Color(0xFF38BDF8)),
    ),
    Positioned(
      left: 40,
      top: 20,
      child: Blend(
        mode: BlendMode.multiply,
        child: SizedBox(
          width: 80,
          height: 40,
          child: ColoredBox(color: Color(0xFFF59E0B)),
        ),
      ),
    ),
  ],
);

Widget pictureTile() => const SizedBox(
  height: 60,
  child: PictureTile(
    width: 8,
    height: 8,
    child: Center(
      child: SizedBox.square(
        dimension: 2,
        child: ColoredBox(color: Color(0xFF64748B)),
      ),
    ),
  ),
);

Widget shadows() => const Row(
  children: [
    DecoratedBox(
      decoration: OuterShadow(
        shadows: [
          BoxShadow(
            color: Color(0x40000000),
            offset: Offset(0, 4),
            blurRadius: 12,
          ),
        ],
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: SizedBox(width: 120, height: 60),
    ),
    SizedBox(width: 24),
    DecoratedBox(
      decoration: InnerShadow(
        shadows: [BoxShadow(color: Color(0xFF2563EB), offset: Offset(0, -2))],
      ),
      child: SizedBox(
        width: 120,
        height: 40,
        child: Center(child: Text('Tab')),
      ),
    ),
  ],
);

Widget borders() => const Row(
  children: [
    DecoratedBox(
      decoration: BoxDecoration(
        border: DashedBorder.fromBorderSide(
          BorderSide(color: Color(0xFF475569)),
        ),
      ),
      child: SizedBox(width: 80, height: 40),
    ),
    SizedBox(width: 16),
    DecoratedBox(
      decoration: BoxDecoration(
        border: MiteredBorder(
          top: BorderSide(color: Color(0xFF2563EB), width: 3),
          right: BorderSide(color: Color(0xFFE2E8F0), width: 3),
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 3),
          left: BorderSide(color: Color(0xFFE2E8F0), width: 3),
        ),
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      child: SizedBox.square(dimension: 40),
    ),
  ],
);

Widget gradients() => const Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFF06B6D4)],
          transform: GradientAngle(135),
        ),
      ),
      child: SizedBox(height: 40),
    ),
    DecoratedBox(
      decoration: BoxDecoration(
        gradient: LengthStopsGradient(
          colors: [
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000),
            Color(0x00000000),
          ],
          stops: [0, 0, 1, 1],
          lengths: [0, 40, -40, 0],
        ),
      ),
      child: SizedBox(height: 20),
    ),
  ],
);

Widget clips() => Row(
  children: [
    ClipPath(
      clipper: const PolygonClip([
        ClipPoint(),
        ClipPoint(yShare: 1),
        ClipPoint(xShare: 1),
      ]),
      child: Container(width: 60, height: 60, color: const Color(0xFFF43F5E)),
    ),
    const SizedBox(width: 16),
    ClipRRect(
      clipper: const RoundInsetClip(
        share: EdgeInsets.all(0.1),
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Container(width: 60, height: 60, color: const Color(0xFF8B5CF6)),
    ),
  ],
);

Widget widthBands() => Builder(
  builder: (context) => Padding(
    padding: context.w.bp(const EdgeInsets.all(12), {
      768: const EdgeInsets.all(24),
    }),
    child: context.w >= 768
        ? const Text('a row of links')
        : const Text('a menu button'),
  ),
);
