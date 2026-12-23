# css_box

Layout widgets for the CSS rules that Flutter's box protocol cannot state.

Flutter lays out in one pass: a parent hands its child constraints, and the
child answers with a size. Most layouts fit that. Many that browsers do every
day do not:

- a word too wide for its line that overflows whole instead of breaking;
- a box as wide as its content, up to the room it has;
- a row of items that each shrink by how wide they want to be;
- items on tracks that are shared across rows;
- floats with text running round them;
- a paragraph whose inline boxes are boxes.

Each widget here states one such CSS rule. Each is an ordinary `RenderBox`
underneath. It answers the intrinsic, dry-layout and baseline questions that
Flutter's own boxes ask, so it composes with `Row`, `Column`, `Table`,
`IntrinsicWidth` and the rest, and its children can be any widgets.

css_box is not a CSS renderer and does not parse stylesheets. You write the
widgets yourself, or a generator writes them for you.

## Getting started

```yaml
dependencies:
  css_box: ^0.2.0
```

```dart
import 'package:css_box/css_box.dart';
```

css_box depends only on Flutter. It is tested on Flutter 3.38.5 (Dart 3.10.4)
through 3.47.6 on the VM, and in Chrome for the painting that differs on the
web. `tool/test_range.sh` runs the suite and the analyzer on both ends of that
range.

### Six libraries

| Library | What it holds |
| --- | --- |
| `package:css_box/css_box.dart` | The widgets, decorations, clippers, enums and value classes of a responsive page. A page needs only this one. |
| `package:css_box/legacy.dart` | The widgets of older documents, and of a page held to a browser's pixels: floats, columns, a document's extent, pixel snapping. See [Legacy](#legacy). |
| `package:css_box/rendering.dart` | The render objects behind the widgets (`Render*`, `*ParentData`), and the dry-question protocols (`AsksGuarded`, `ChildDryBaseline`, `DryLastBaseline`, `OneBaseline`, `dryBaselineOf`, `dryLastBaselineOf`). Use it for code that composes at the render layer. |
| `package:css_box/runtime.dart` | Helpers a generated page runs on: hover, taps, focus, transitions and keyframes, form controls and forms, links and routes, window widths and the dark scheme. |
| `package:css_box/states.dart` | `CssStates`, for a page whose stylesheet drives its states: `:hover`, `:focus`, `:active` and toggles of one element read by others, with their transitions and animations. |
| `package:css_box/bands.dart` | Deprecated: `context.band` and the rest of `WidthBands`. See [Width bands](#width-bands). |

### How the boxes measure

Every box answers `getMinIntrinsicWidth`, `getMaxIntrinsicWidth`, the two
intrinsic heights, `getDryLayout` and `getDryBaseline` from its children, and
asks its children the same questions. Some Flutter boxes answer a dry
baseline only by asserting in a debug build: `Align` on Flutter 3.38, and on
3.41 through 3.47 a proxy over a box that has no baseline
([flutter#189711](https://github.com/flutter/flutter/issues/189711)). css_box
asks a question under Flutter's own `debugCheckingIntrinsics` guard only where
it can reach one of those boxes. Everywhere else it asks as a release build
asks, so the answers there are a release build's too. Release builds never use
the guard.

## Widgets

Each section names the CSS rule, says what Flutter cannot say about it, and
shows the widget in a short snippet. The snippets are the functions in
`example/lib/snippets.dart`, which the example's
tests compile and pump. The example app shows all of them in a gallery.

- [Lines and words](#lines-and-words): `LineBox`
- [Inline formatting](#inline-formatting): `InlineFlow`, `GlyphBackgrounds`
- [Baselines](#baselines): `LastBaseline`, `MiddleBaseline`, `TopBaseline`
- [Sizing](#sizing): `ShrinkWidth`, `MinContentWidth`, `Compressible`,
  `FractionalWidth`, `FractionalConstraints`, `RatioBox`, `Inset`, `Spill`
- [Flex, grid and tables](#flex-grid-and-tables): `FlexLine`, `FlexCell`,
  `Tracks`, `TrackCell`, `TableBox`, `TableSlot`, `TableBand`, `TableShift`,
  `TableCaptions`
- [Positioning, scrolling and clipping](#positioning-scrolling-and-clipping):
  `Sticky`, `StickyBlock`, `ClipBox`, `ScrollBox`
- [Painting](#painting): `Blend`, `PictureTile`, and the decorations and
  clippers
- [The rest](#the-rest): `FaceMetrics`, `AutoEdges`, `NaturalSize`, `Lifted`,
  `FixedLayer`, `CanvasFiltered`, `ClippedBackdropBlur`, `edgeSpan`
- [Legacy](#legacy): `legacy.dart`
- [Width bands](#width-bands): `bands.dart`

## Lines and words

### LineBox

**CSS:** css-text-3 §5.5 (`overflow-wrap: normal`) and §7.1. A word wider than
its line overflows the line's end edge. It is never broken inside.

**Flutter:** a paragraph laid out narrower than its longest word breaks that
word wherever it runs out of room. A 48px column that holds `Unbreakable word`
breaks the first word into pieces, where a browser draws two lines and lets
the first word hang past the edge. No constraint can say "report this width,
but lay the text out wider".

**Widget:** `LineBox` lays its paragraph out at the paragraph's min-content
width whenever the room is narrower, and still reports the room as its size.
It also keeps lines as tall as CSS makes them under a forced strut, on
Blink's 1/64px grid (`lineHeight`, `ascent`).

```dart
Widget lineBox() =>
    const SizedBox(width: 48, child: LineBox(child: Text('Unbreakable word')));
```

## Inline formatting

### InlineFlow

**CSS:** CSS 2.1 §9.4.2 and §10.8, css-text-3. This is one inline formatting
context:

- `white-space`, `word-break` and `overflow-wrap`, set per run;
- inline boxes that are one fragment on each line, framed round each fragment;
- `vertical-align` for each fragment, measured by what is on its line;
- `text-align`, `text-indent`, bidi reordering, and balanced and pretty
  wrapping.

**Flutter:** a `Text` stands every run on one baseline under one strut. A
`WidgetSpan` is one unbreakable piece. Nothing frames an inline box that a
line breaks inside, or moves each of its pieces off the baseline.

**Widget:** `InlineFlow` lays out `InlineText`, `InlineBox`, `InlineAtom` and
`InlineBreak` nodes the way a browser lays out a block's lines. `InlineFont` is the box's font, as a line reads it.

```dart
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
```

### GlyphBackgrounds

**CSS:** css-backgrounds-4 §2.3, `background-clip: text`. An inline box's
background shows only inside its glyphs. A box broken over lines is laid out
as one strip (css-break-3 §5.4), so a gradient runs on from line to line.

**Flutter:** a `ShaderMask` covers a whole widget, not the pieces of a span
on each line.

**Widget:** `GlyphBackgrounds` paints each `GlyphBackgroundSpan`'s
background inside that span's own glyphs, under the text.

```dart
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
```

## Baselines

### LastBaseline

**CSS:** CSS 2.1 §10.8.1. An inline-block's baseline is the baseline of its
last line box.

**Flutter:** every box answers with its first baseline. A `Column` asks its
first child, and a paragraph answers with its first line.

**Widget:** `LastBaseline` answers the baseline of the last line inside it,
laid out and dry.

```dart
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
```

### MiddleBaseline, TopBaseline

**CSS:** CSS 2.1 §10.8.1, `vertical-align: middle` and `text-top`.

**Flutter:** `PlaceholderAlignment.middle` and `.top` place a box by the text
of the line it is on. CSS places it by the parent's baseline: its middle half
the parent's x-height over it, or its top at the parent's ascent.

**Widget:** `MiddleBaseline` answers a baseline at half its height and `over`
down. `TopBaseline` answers one at `at` down. A paragraph that stands its
placeholders on the baseline then puts the box where CSS puts it, whatever
its height.

```dart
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
```

## Sizing

### ShrinkWidth

**CSS:** CSS 2.1 §10.3.5, shrink-to-fit:
`min(max(min-content, room), max-content)`. This is the width of a float, an
inline-block, or an item that a line does not stretch.

**Flutter:** a stretching `Column` takes all the room, and `IntrinsicWidth`
takes the content's width whatever the room is. Nothing narrows to the room
and stops at the content.

**Widget:** `ShrinkWidth` narrows when the room is tight and stops at its
content's width when the room is wide. It passes both intrinsic widths up
unchanged, so a line can still shrink it.

```dart
Widget shrinkWidth() => const ShrinkWidth(
  child: DecoratedBox(
    decoration: BoxDecoration(color: Color(0xFFE2E8F0)),
    child: Text('as wide as its words, up to the room it has'),
  ),
);
```

### MinContentWidth

**CSS:** css-sizing-3 §5.1, `width: min-content`.

**Flutter:** `IntrinsicWidth` is `max-content`, and `ShrinkWidth` is
`fit-content`. Nothing gives the third keyword.

**Widget:** `MinContentWidth` is as narrow as its longest unbreakable piece.

```dart
Widget minContentWidth() => const MinContentWidth(
  child: DecoratedBox(
    decoration: BoxDecoration(color: Color(0xFFE2E8F0)),
    child: Text('as narrow as its longest word'),
  ),
);
```

### Compressible

**CSS:** css-sizing-3 §5.2.1. In a replaced box (a picture) that is sized by a
percentage, the percentage resolves against zero for the box's min-content
contribution.

**Flutter:** an `Image` reports nothing until it has decoded, and its own
width after that. So a layout that asks it is a different layout before the
decode and after.

**Widget:** `Compressible` answers 0 for its min-content width and `natural`
for its max-content width, whatever the picture says.

```dart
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
```

### FractionalWidth, FractionalConstraints

**CSS:** CSS 2.1 §10.2 and §10.4. A percentage width against a containing
block with no definite width resolves as `auto`. A percentage `min-width` or
`max-width`, with a `calc()` offset, resolves at layout.

**Flutter:** `FractionallySizedBox` measured at an unbounded width hands its
child a tight width of `infinity * factor`. `ConstrainedBox` takes only
numbers.

**Widget:** `FractionalWidth` gives its child a share of the room, and
`auto` where there is no room to take a share of. `FractionalConstraints`
puts a floor and a cap on the width, each a share plus an offset.

```dart
Widget fractionalWidth() => const FractionalConstraints(
  maxFactor: 1,
  maxOffset: -32,
  child: FractionalWidth(
    factor: 0.5,
    child: Text('half the room, and no wider than the room less 32'),
  ),
);
```

### RatioBox

**CSS:** css-sizing-4 §4.3. A box with a preferred aspect ratio is never
shorter than its min-content height on the axis that the ratio sets.

**Flutter:** `AspectRatio` is only the first half. A card at `aspect-ratio: 2`
that holds a 100px child comes out 60 tall where CSS makes it 100, and the
card spills into the row below.

**Widget:** `RatioBox` is as tall as its ratio says, and no shorter than its
content. It answers the same height to the flex line or grid track that asks.

```dart
Widget ratioBox() => const SizedBox(
  width: 120,
  child: RatioBox(
    aspectRatio: 2,
    child: Text('aspect-ratio: 2, and never shorter than its content'),
  ),
);
```

### Inset

**CSS:** CSS 2.1 §8.3, negative margins. A box that takes less room than its
content makes what follows it overlap it.

**Flutter:** `Padding` asserts that its insets are not negative. `Transform`
moves paint and not the box, and `Align`'s factors are multiplicative.

**Widget:** `Inset` is `Padding` that allows negative insets. The child is
laid out with more room than the box, and the box reports less.

```dart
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
```

### Spill

**CSS:** CSS 2.1 §11.1.1, `overflow: visible`. The box is the size the room
says, and its content is the size the content says, painted past the edge.

**Flutter:** a child is never given more room than its parent has. A `Column`
under content taller than the window paints a striped overflow band.

**Widget:** `Spill` gives its child no ceiling on `axis`, reports the size the
room gives it, and paints the child wherever that leaves it.

```dart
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
```

## Flex, grid and tables

### FlexLine, FlexCell

**CSS:** css-flexbox-1 §9. Each item shrinks by `flex-shrink` times its base
size (§9.7). Each item stops shrinking at its min-content size, its automatic
minimum (§4.5). Margins can be `auto`, items can wrap, and `align-content`
places the lines.

**Flutter:** `Flexible` shares out what is left over, by factors written
before anything is measured. It has no floor, so it crushes the longest word.

**Widget:** `FlexLine` lays out its `FlexCell`s as a CSS flex line does,
through Flutter's own intrinsic and dry-layout questions.

```dart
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
```

### Tracks, TrackCell

**CSS:** css-grid-1. Placement follows §8.5, including `dense`, and track
sizing follows §11 (fixed, `fr`, `minmax()`, `min-content`, `max-content`,
`fit-content()`, `repeat()`). It covers spans, gaps, and content and item
alignment.

**Flutter:** nothing sizes a track from items in other rows. `Table` has no
spans and no `fr` columns, and `GridView` scrolls and makes every cell alike.

**Widget:** `Tracks` is a grid. A child in a `TrackCell` says where it goes
and what box it asks for. Any other child is placed in flow order, `dense` or
not.

```dart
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
```

### TableBox, TableSlot, TableBand, TableShift

**CSS:** CSS 2.1 §17. It covers the automatic and fixed table layouts
(§17.5.2), cells that span rows and columns, `border-spacing`, and the
backgrounds of rows, row groups and columns. Cell content is aligned at the
top, middle, bottom or on the row's shared baseline (§17.5.3).

**Flutter:** `Table` has no spans. Its rows cannot align cells on a shared
baseline while the cells still fill the row.

**Widget:** `TableBox` is the grid. A `TableSlot` is a cell that fills its
slot, and its `TableShift` is the content that the row's alignment moves. A
`TableBand` is a row's or a column's background.

```dart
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
```

### TableCaptions

**CSS:** CSS 2.1 §17.4 and css-tables-3. Captions go above or below the table
box, and the wrapper is as wide as the widest caption's min-content width.

**Widget:** `TableCaptions` is the table wrapper box.

```dart
Widget tableCaptions() => TableCaptions(
  above: const [Text('Plans and prices, a caption wider than its table')],
  table: const TableBox(
    children: [
      TableSlot(row: 0, column: 0, child: TableShift(child: Text('Pro'))),
      TableSlot(row: 0, column: 1, child: TableShift(child: Text('12'))),
    ],
  ),
);
```

## Positioning, scrolling and clipping

### Sticky, StickyBlock

**CSS:** css-position-3 §3.4, `position: sticky`. The box is laid out in flow
and drawn shifted to stay inside its scrollport's edges, moved in by its
insets, and never out of its containing block.

**Flutter:** sliver headers are slivers, not boxes in a column.

**Widget:** a `Sticky` box is held to the nearest `ScrollBox` or viewport,
and capped by the nearest `StickyBlock`. It is hit where it is drawn.

```dart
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
```

### ClipBox

**CSS:** css-overflow-3 §3. `overflow-x` and `overflow-y` clip each axis on
its own, and a box that clips has an automatic minimum size of zero
(css-grid-1 §6.6, css-flexbox-1 §4.5).

**Flutter:** a clip passes its child's intrinsic sizes up unchanged. A strip
of cards in a 358px scroller then sizes the page round it at 1594px.

**Widget:** `ClipBox` clips on the axes you name and reports a zero floor
there. With `scrollsHorizontally` or `scrollsVertically`, it scrolls what it
cuts.

```dart
Widget clipBox() => const SizedBox(
  width: 120,
  child: ClipBox(
    vertical: false,
    child: Text('cut across, and as tall as its lines', softWrap: false),
  ),
);
```

### ScrollBox

**CSS:** css-overflow-3 §3.1, `overflow: auto | scroll`. A scroll container's
content is laid out at the box's size, and the box scrolls over the furthest
edge anything inside it reaches.

**Flutter:** a scrollable lays its content out unbounded on its axis and
scrolls over the child's size, not over what hangs out of it.

**Widget:** `ScrollBox` is what `ClipBox` builds when it scrolls.

```dart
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
```

## Painting

### Blend

**CSS:** compositing-1 §5.1, `mix-blend-mode`, with the box's opacity in the
same group (§3.3).

**Flutter:** no layer blends a box into what is already painted.

**Widget:** `Blend` paints its child in a layer restored with `mode` and
`opacity`.

```dart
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
```

### PictureTile

**CSS:** css-backgrounds-3 §3.4 and §3.9. A `background-image` is drawn at a
tile size and repeated, `round`, or `space`. With a colour, it is a
`mask-image`.

**Flutter:** `DecorationImage` repeats an `ImageProvider`, and a vector
picture is a widget.

**Widget:** `PictureTile` paints its child once into a tile and repeats the
tile over the box.

```dart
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
```

### Decorations and clippers

These are not widgets. They are the decorations, borders, gradient
transforms, clippers and values that Flutter's own widgets take.

| Class | CSS | What Flutter's own cannot say |
| --- | --- | --- |
| `OuterShadow` | css-backgrounds-3 §7.1.1 | A `box-shadow` cut out of the box, so a box with no background is not in its own shade. |
| `InnerShadow` | css-backgrounds-3 §7.1.1 | An `inset` shadow inside the padding edge. |
| `DashedBorder` | css-backgrounds-3 §4.2 | `dashed` and `dotted` sides, laid out as Blink lays them out. |
| `MiteredBorder` | css-backgrounds-3 §5.5 | Rounded corners between sides of different colours or widths. |
| `GradientAngle`, `GradientStripe`, `GradientOval` | css-images-3 §3 | Gradient angles and `repeating-*` gradients at any box size, and `radial-gradient()` shapes. |
| `LengthStopsGradient`, `LengthStopsRadialGradient` | css-images-3 §3.5.1 | Stops in px, such as `black 160px`. |
| `GradientBand` | css-backgrounds-3 §3.7 and §3.9 | A background layer that is a band. |
| `InsetClip`, `RoundInsetClip` | css-masking-1 §5.1, css-shapes-1 §3.1.1 | `clip-path: inset()`, including negative insets and share corners. |
| `PolygonClip`, `ClipPoint` | css-shapes-1 §3.1 | `polygon()`, in px plus shares of the box. |

```dart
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
```

```dart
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
```

```dart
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
```

```dart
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
```

The outer shadow's cut is the same on every renderer. On the web, every
shadow is cut by an even-odd path, because `Path.combine` did not cut the hole
there. `test/shadow_cut_parity_test.dart` reads the same pixels on the VM and
in Chrome.

## The rest

| Name | CSS | What Flutter's own cannot say |
| --- | --- | --- |
| `FaceMetrics` | CSS 2.1 §10.8.1 | A font's own ascent, descent and line gap, rounded as Blink rounds them, for `LineBox` and `InlineFont`. |
| `AutoEdges` | css-flexbox-1 §8.1 | `auto` margins, which share the room left over before any alignment does. |
| `NaturalSize` | css-sizing-3 §5.1 | A picture's natural size and ratio, before the picture has arrived. |
| `Lifted` | CSS 2.1 Appendix E, step 8 | A stacking context in a static flex item, painted over the static items after it. |
| `FixedLayer` | css-position-3 §3.3 | A `position: fixed` layer, which adds nothing to what a page scrolls over. |
| `CanvasFiltered` | filter-effects-1 §2 | A `filter` inside a blended group, which a layer of its own would leave. |
| `CssBackdropFilter` | filter-effects-2 §2 | A `backdrop-filter`'s blur and colours, the blur mirrored at the box's own edge. |
| `ClippedBackdropBlur` | filter-effects-2 §2.1 | A `backdrop-filter` whose blur still reads past an ancestor's clip. |
| `LayeredDecoration` | css-backgrounds-3 §2 | Several backgrounds, borders and shadows on one box, in one `DecoratedBox`. |
| `edgeSpan` | CSS 2.1 §8.1 | The room an inline box's margin, border and padding take in a line of text. |

## Legacy

`package:css_box/legacy.dart` holds what a responsive app does not need: the
layouts of older documents, and the boxes that hold a page to a browser's
pixels.

```dart
import 'package:css_box/legacy.dart';
```

### FloatFlow, FloatSlot, FloatText

**CSS:** CSS 2.1 §9.5 (floats), §9.5.2 (`clear`), §9.4.1 (block formatting
contexts) and §8.3.1 (collapsing margins).

**Flutter:** a `Column` cannot take a child out of the stack. It adds margins
that CSS collapses, and nothing in it shortens the lines of a paragraph beside
a float.

**Widget:** `FloatFlow` is a block formatting context. A `FloatSlot` floats a
child left or right, clears it, or makes it a context of its own. A
`FloatText` paragraph is set a line at a time in the room each line has beside
the floats.

```dart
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
```

### MultiColumn

**CSS:** css-multicol-1. `column-count` and `column-width` cut a block's flow
into columns side by side, balanced: as short as they can be with the flow
in them. A piece the browser never cuts (css-break-3 §4.4) -- a line box, a
replaced box, a scroll container -- stands whole in one column; a break
leaves `orphans` and `widows` lines of a paragraph on either side where it
can, and a margin at a break is truncated.

**Flutter:** a `Column` is one column, and no widget measures its children
before it chooses where to cut them.

**Widget:** `MultiColumn` lays each child out at the column's width, kept
whole, and balances the columns the way Blink does: a first guess of the
flow's height over the count, grown by the least shortage until the pieces
fit. `MultiColumn.lines` is a flow whose children are the lines of one
paragraph.

```dart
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
```

### DocumentExtent, FixedLayer

**CSS:** css-overflow-3 §2.2 and css-position-3 §3.3. A document scrolls over
every box in it, not over the root's box alone. A `position: fixed` layer
never scrolls.

**Flutter:** `SingleChildScrollView` scrolls over its child's size.

**Widget:** `DocumentExtent` is as tall as the furthest bottom edge of
anything laid out inside it. `FixedLayer`, in `css_box.dart`, marks a layer that
it does not look inside.

```dart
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
```

### InlineFrameSpan, SnappedBackground, SnappedClipRRect, SnappedPicture

- `InlineFrameSpan` is an inline box's background and border on every line it
  is on, in a `FloatText` (css-break-3 §5.4).
- `SnappedBackground`, `SnappedClipRRect` and `SnappedPicture` paint on whole
  logical pixels, as Blink snaps a background, a clip and a picture.

## Width bands

**CSS:** mediaqueries-4 `min-width`. A page is a different page on each side
of a breakpoint.

`package:css_box/runtime.dart` picks a value by the window's width: `context.w`
is the width, and `bp` takes the base value and the ones that replace it, each
keyed by its least width, as `(min-width: 768px)` is.

```dart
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
```

## Testing and benchmarks

- `flutter test` runs the suite (synthetic tests, with numbers checked
  against Chrome where the comments say so).
- `tool/test_range.sh` runs the suite, the analyzer, the example's tests and
  the web parity tests on each end of the supported Flutter range.
- `benchmark/` holds large pages of `Tracks`, `InlineFlow` and `FloatFlow`,
  timed beside the stock widgets' pages of the same content. See
  `benchmark/README.md`.

## License

css_box is under the BSD 3-Clause license (`LICENSE`). `Tracks` and
`FloatFlow` port Taffy's grid, block and float layout (MIT), and `InlineFlow`
ports Blink's balanced and pretty line breakers (Chromium, BSD 3-Clause).
`NOTICES` holds those notices. Flutter collects `NOTICES` into an app's
license page. The test fonts (`test/fonts`) are under the SIL Open Font
License 1.1.
