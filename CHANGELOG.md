## 0.2.5

Fixes:

- `KeyframeDriver`: clear internal startup state when `MediaQuery.disableAnimations`
  turns on so toggling reduced motion off → on → off restarts playback cleanly,
  and handle `duration`, `iterations`, `reverse`, `alternate`, `delay`, `paused`,
  `restValue`, and reduced-motion updates in `didUpdateWidget` without stale
  state lockouts or duplicate iteration decrements.
- `Interact`: track active pointer IDs in a `Set<int>` (and hovered pointer
  devices by ID) so `:active` stays pressed while multiple pointers are down
  until every pointer releases or cancels.

Changes:

- Deduplicate internal sizing-proxy helpers in `RenderMinContentWidth`,
  `RenderNaturalSize`, and `RenderCompressible` (public API unchanged).

## 0.2.4

Fixes:

- `HtmlRangeInput`: native rail track height is now `8.0px` (`6px` interior plus
  `1px` border stroke), matching Chrome's native `<input type="range">` geometry.
- `HtmlSelectValue`: selected labels now clip (`TextOverflow.clip`) instead of
  ellipsizing, matching Chrome `<select>`, while keeping tight clearance before
  the chevron.

Changes:

- `CssBackdropFilter`: add `clipped` (default `false`) to consolidate
  `ClippedBackdropBlur`; `ClippedBackdropBlur` is now deprecated and forwards to
  `CssBackdropFilter(clipped: true, ...)`.
- `TopBaseline` / `MiddleBaseline`: unify `RenderTopBaseline` and
  `RenderMiddleBaseline` behind a shared internal `_RenderOffsetBaseline` class
  (public API unchanged).
- Remove deprecated `package:css_box/bands.dart` (`WidthBands`).
- Deprecate `DocumentExtent` and `RenderDocumentExtent` (unused in plain h2f
  emission; to be removed in `0.3.0`). `FixedLayer` and `furthestEdge` are
  unchanged.

## 0.2.3

Fixes:

- `LineBox`: under a text scale (Dynamic Type at `1.3x`, `1.5x`), lines set by
  `lineHeight` are left as the paragraph draws them. Counted at their unscaled
  height, two lines were taken for three and cut through their glyphs. With
  `reverseLines` the height and `ascent` scale with the text instead.
- `InlineFlow`: `text-wrap: balance` and `pretty` treat soft hyphens
  (`U+00AD`) as Chrome does. A break at one costs what Blink charges for it,
  lines whose greedy break is at one are balanced too, and no line breaks at
  one without room for its hyphen.
- `InlineFlow`: content rebuilt with equal nodes is not laid out or painted
  again.
- `TableBand`: a new `row`, `rows`, `column`, `columns`, `width`,
  `widthFactor` or `height` lays the table out again.
- `MinContentWidth`: intrinsic heights are those of the width it takes, not of
  the room. It answers the last baseline of its child.
- `NaturalSize`, `Lifted`, `SnappedClipRRect`: a dry baseline asked over a
  child that has none no longer asserts. `Lifted` repaints its scope for a new
  `z`, and `ScrollBox` lays out again when it scrolls another axis.
- `HtmlSelectValue`: a label too long for its box is cut before the chevron.
- `HtmlTextInput`: `onFocusChanged` is told of the focus a tap gives.

New in `package:css_box/css_box.dart`:

- `LayeredDecoration`: several decorations on one box, in one `DecoratedBox`.
- `CssBackdropFilter`: the blur and colours of a `backdrop-filter`.

New in `package:css_box/runtime.dart`:

- `HoverRegion`, `TapAction`, `AnimatedDecoratedBox`, `AnimatedTranslate` and
  `AnimatedRotate`.
- `HtmlRequest`, `HtmlRequestScope`, `HtmlLink`, `HtmlAnchorTarget`,
  `HtmlFormScope` and `HtmlFormField`: links, downloads, `#fragment` targets
  and form submissions, handed to the app as typed requests.
- `HtmlCheckbox`, `HtmlRadio`, `HtmlDateField`, `HtmlDatePickerIcon` and
  `HtmlSelectOption`.
- `HtmlTextInput`, `HtmlRangeInput` and `HtmlSelect` submit with a form
  (`fieldName`, `fieldOrder`), tell what changes (`onChanged`), take focus from
  the keyboard and are read out by a screen reader. A color not stated follows
  a dark `Theme` or, where the page has dark styles (`hasDarkStyles`), a dark
  phone. `HtmlRangeInput`'s own track is now `0xFFEFEFEF`, 6px and outlined, as
  Chrome draws it, and a `solidThumb` has no border or shadow.

New library `package:css_box/states.dart`: `CssStates`, `StateOwner`,
`StateToggle`, `CssStateReads`, `CssState`, `CssAnimation`, `Timing` and
`Steps`, the states of a page whose stylesheet drives them.

Deprecated: `WidthBands` (`package:css_box/bands.dart`), for `context.w` and
`bp` of `package:css_box/runtime.dart`.

## 0.2.2

- `LineBox`: scale the font size by `textScaler` in `_numberLine` so unitless
  `height:` line-heights match Skia under Dynamic Type (`1.3x`/`1.5x`).
- `LineBox`: guard `_room` and `_width` against IEEE-754 floating-point
  round-trip noise (`<= 0.001px` below `computeMaxIntrinsicWidth`) so single-line
  labels inside `FlexLine` chips do not spuriously wrap onto two lines.
- `InlineFlow`: treat soft hyphen (`U+00AD`, `&shy;`) as a conditional break
  opportunity (zero-width when unbroken, materializing a visible `-` when broken
  across lines in both greedy and `text-wrap: balance` breaking).
- `TableBox`: propagate `markNeedsLayout()` from `RenderTableSlot` and
  `RenderTableShift` to their enclosing `RenderTableBox` (bypassing tight
  pass-2 relayout boundaries) so stateful height changes inside table cells
  (such as `<details>` disclosures) re-measure row heights without overflowing.
- `HtmlSelect`: paint the selected option checkmark via `CustomPaint` instead of
  a Unicode `'✓'` glyph so it never falls back to tofu when the page font lacks
  U+2713.

## 0.2.1

- `TableBox`: size `fixed: true` tables against the offered finite width during
  `computeMinIntrinsicHeight` / `computeMaxIntrinsicHeight` instead of
  collapsing unstated columns to `0px` (fixes inflated `IntrinsicHeight` rows
  containing `table-layout: fixed` tables).
- `TableSlot`: hit-test children even outside the slot's laid-out bounds so
  pinned `Sticky` header cells receive presses where they are drawn over
  scrolled body rows.

## 0.2.0

A smaller package: what no page is made of is gone, and what only an older
document needs is a library of its own.

- **Breaking:** add `package:css_box/legacy.dart`, and move there from
  `package:css_box/css_box.dart`:
  - `FloatFlow`, `FloatSlot`, `FloatText`, `FloatClear`, `FloatSide`,
    `FloatWidth`, `InlineFrameSpan`
  - `MultiColumn`
  - `DocumentExtent` (`FixedLayer` stays)
  - `SnappedBackground`, `SnappedClipRRect`, `SnappedPicture`
- **Breaking:** remove, with their render objects:
  - Text: `Balance`, `Pretty`, `IndentedText`, `BlockEllipsis`, `LineClamp`,
    `ClampedBlock`, `InlineFrame`, `InlineFrames`, `InlineMark`, `OffsetSpan`,
    `OffsetSpans`, `SmallCapsSpan`, `indentSpan`. `InlineFlow` still balances
    its lines, sets them pretty and indents the first.
  - Sizing and alignment: `AlignBox`, `EdgeBaseline`, `FixedWidth`,
    `KeywordClamp`, `ContentWidth`, `FractionalHeight`, `FractionalMinHeight`,
    `LooseHeight`, `FloorBox`, `GapWrap`
  - Position and order: `Layers`, `PressWhereDrawn`, `SectionPin`,
    `StickyPort`, `StickyRows`, and `SpotScope` with the rest of the `Spot*`
    widgets
  - Paint: `TileMask`, `MaskLayers`, `MaskLayer`, `ColorMatrix`, `OutlineRing`,
    `CornerShapeBorder`, `PercentCornerBorder`, `FractionalRadius`,
    `PaddingEdgeClip`, `CircleClip`, `EllipseClip`, `RingClip`
- **Breaking:** remove the parameters that only those took: `corners` of
  `DashedBorder`, `MiteredBorder`, `OuterShadow`, `InnerShadow` and
  `GradientBand`, `OuterShadow.shape`, `LineBox.grown` (a `GrownLine`),
  `TableBox.sticky`, `Spill.room`.
- **Breaking:** `package:css_box/rendering.dart` no longer shows `StatedWidth`,
  `contentIntrinsicWidth`, `Overhangs`, `HearsScrolls`, `scrollsRound` or
  `stickyPortOf`.
- `han` is internal: no library shows it.

## 0.1.7

- `RenderInset`, `FlexLine`, `Tracks`, `Shrink`, and dry-layout walkers:
  - Restore room-aware intrinsic width reporting and parent dependency coupling
    in `RenderInset` (`computeMinIntrinsicWidth`/`computeMaxIntrinsicWidth`) and
    restore the previous room offer after `computeDryLayout` so subsequent
    queries and layouts cannot observe stale room state.
  - Wire fresh dry-layout, dry-baseline, and height walkers across `FlexLine`,
    `Tracks`, `Shrink`, and `Content`, clearing actual baselines under
    `KeptUnderHatch` to avoid stale dry caches.
  - Scope and preserve live `Tracks._rooms` (including nested subgrids) across
    intrinsic and subgrid sizing queries.

## 0.1.6

- Add `package:css_box/runtime.dart`, a separate opt-in library exporting
  standalone runtime helpers for CSS-derived Flutter pages without polluting
  `package:css_box/css_box.dart`:
  - Interaction & animation: `Interact`, `FocusWithin`, `FocusState`,
    `KeyframeDriver`, `unfocus`.
  - Form controls: `FormOverlay`, `HtmlTextInput`, `HtmlRangeInput`,
    `HtmlSelect`, `HtmlSelectValue`.
  - Routing & responsive context helpers: `RouteHandler`, `RouteScope`,
    `DarkScheme`, `ResponsiveContext`, `ResponsiveWidth`.

## 0.1.5

- Bug fixes from the `0.1.4` audit:
  - `PictureTile`: fix `StateError("PictureRecorder did not start recording.")`
    during compositing when a composited child's non-repeating tile lies
    outside the painted rect; short-circuit `_paintLive` and
    `_TileLayer.addToScene` when nothing is covered.
  - `SnappedPicture`: size `natural` pictures from dry layout instead of
    laying the child out twice, so child-driven resizes propagate past the
    tight relayout boundary.
  - `LineBox`: hit-test horizontal rebroken paragraphs through their moved
    word bands (matching `paint`), relayout on sub-1/64 `lineHeight` updates
    when `face` is set, scale `face` struts with `TextScaler`, and include
    `strutStyle`/`locale`/`textHeightBehavior`/`textWidthBasis` +
    `systemFontsDidChange` in the rebreak cache.
  - `Lifted` & `FlexLine`: stop lifting across ancestor clips and
    compositing/canvas effect groups (`Clip*`, `Blend`, `CanvasFiltered`,
    `ColorFiltered`, etc.), and paint lifted boxes below positive-`z` flex
    items (CSS 2.1 Appendix E step 8 before step 9).
  - `Tracks`: override `hitTest` when `containerPadding` is non-zero so
    positioned items placed against the padding edge receive taps.
  - `Blend`: keep unbounded `saveLayer(null, ...)` for CSS `mix-blend-mode`
    modes (preserving visual overflow) while bounding destructive Porter-Duff
    modes (`clear`, `src`, `srcIn`, `dstIn`, `srcOut`, `dstATop`, `modulate`)
    to the box.
  - `ClippedBackdropBlur`: set `alwaysNeedsCompositing => sigma > 0` (calling
    `markNeedsCompositingBitsUpdate` on `0` transitions) and drop the redundant
    identity backdrop-filter pass when unclipped.
  - `InlineFlow`: preserve `FaceMetrics` in `InlineFont._scaledBy`, respect
    RTL start edges in `_onlyHung`, and add `RenderInlineFlow.maxLines` getter.
  - `FlexLine`: fold vertical percentage margins into `min` alongside stated
    height and `max` in column margin-box layout.
  - `NaturalSize`: override `computeDryBaseline` with tight fitted constraints,
    assert finite non-negative dimensions, and expose `RenderNaturalSize.natural`.
  - Formatting & docs: formatted `lib/` with `dart format`, documented
    paint-time snapping semantics on `Snapped*`, and corrected `0.1.4` notes.

## 0.1.4

- New widgets exported by `package:css_box/css_box.dart` (and render objects in
  `package:css_box/rendering.dart`):
  - `ClippedBackdropBlur`: keeps the full blur source when an ancestor clips a
    backdrop filter.
  - `FaceMetrics`: Blink-exact rounded vertical font metrics for `InlineFlow`
    and `LineBox`.
  - `Lifted`: paints a stacking context in a static flex item alongside its
    line's positioned layer (`FlexLine.liftScope`).
  - `NaturalSize`: sizes a replaced box to its known natural dimensions before
    decoding arrives.
  - `SnappedBackground`, `SnappedClipRRect`, and `SnappedPicture`: snaps
    coincident rectangular backgrounds, scaled fills/clips, and full-bleed
    pictures to whole pixel edges (keeping at least 1px for sub-pixel fills).
- Layout & text fidelity improvements:
  - `LineBox`: rebreaks lines greedily in the actual room when a wide word
    hangs past the room, snaps painted baselines of uniform paragraphs, adds
    `LineBox.face` and `LineBox.reverseLines` (for `vertical-lr` sideways Latin
    line painting).
  - `InlineFlow`: omits empty fragments for hung trailing spaces, derives
    struts from style + `FaceMetrics` (note: `InlineFlow.font` became nullable
    `InlineFont?`), adds `InlineFlow.maxLines` and `InlineFont.face`, and
    starts tracked text at the cluster origin.
  - `FlexLine`: combines stated column height with percentage margins into the
    margin box, adds `FlexCell.marginShare` and `FlexCell.widthFromHeight`,
    resolves percentage widths in absolutely positioned shrink-to-fit columns,
    sizes wrapping columns to the longest run under a height limit, and lets
    items grow past ratio-transferred cross maxima.
  - `Tracks`: supports end-anchored spans without start, resolves `fr` tracks
    for content-sized grids, counts `auto-repeat` against min-size, adds
    `Tracks.minWidth`, `Tracks.minHeight`, `Tracks.containerPadding`, and
    `TrackCell.atHeight`, offers grid area width while measuring auto rows,
    aligns collapsed `auto-fit` lines, uses the padding edge for positioned
    automatic grid lines, and resolves intrinsic widths at assigned row heights.
  - `TableBox`: lays out at a width floor without ceiling (behaviour change
    from max-content under `minWidth > 0, maxWidth = infinity`) and snaps
    collapsed border half-widths on both edges.
  - `OuterShadow` & `InnerShadow`: add `lerp`, `lerpFrom`, and `lerpTo`.
  - `PictureTile`, `Blend`, and `ShapeClip`: add `PictureTile.inset`, clean
    edges for single-pass tiles, visible overflow inside blend groups, and
    `ClipPoint.resolveX`/`resolveY` reference-box polygon comparisons.
- Robustness fixes:
  - `ScrollBox` / `RenderScrollPort`, `furthestEdge`, and `Sticky`: guard
    non-finite extents and offsets when mounted inside an unbounded outer
    scroll view so scroll extents and sticky shifts clamp cleanly to `0.0`
    instead of producing `NaN`.
  - `Compressible`: delegates finite-width `computeMinIntrinsicHeight` /
    `computeMaxIntrinsicHeight` directly to `RenderRatioBox` /
    `RenderAspectRatio` children so intrinsic queries match `performLayout`
    bit-for-bit without sub-pixel rounding drift.

## 0.1.3

- A face that loads after text was laid out lays the text out again in the
  face, without the widget being mounted again, in `InlineFlow`,
  `FloatText` and `IndentedText`: an app that loads its fonts as it runs
  (`google_fonts`, a font fetched or read from a file, `FontLoader`) drew
  them in the fallback face's widths until the page was built anew, and a
  float that held one kept the fallback's width beside the floats around
  it. Each now relayouts when the system fonts change, as `RenderParagraph`
  does, and drops what it measured in the fallback (word widths, a
  paragraph measured whole, a style's extents). A face loaded before the
  first frame (an app's bundled fonts, which Flutter registers before
  `main`) changes nothing.
  Not fixed here, a Flutter gap (3.38 and 3.47): a `Text` whose width a box
  asks before laying it out -- a float, a flex item sized by its content,
  `IntrinsicWidth` -- keeps the fallback's width after the face loads,
  because `RenderParagraph.systemFontsDidChange` lays out its text again
  but not the painter its intrinsic widths and dry layout read.
- An intrinsic height is no less than the height the box lays out at, at
  the width it lays out at, under a parent that hands it no height
  (`test/intrinsic_height_asked_test.dart`, over every box that answers
  one). Three answered short, and an `IntrinsicHeight` or a row measured by
  its items handed the short answer back and overflowed:
  - `LineBox` round a line of nothing but atomic inlines on a forced strut
    answered the strut's line whatever stood on it, while laid out on a
    line of a fractional height it reads the line off the boxes Skia
    placed, which comes to more where a box reaches past the strut: an
    inline-block whose own text a larger text scale raises came to 31 on a
    25.59375px line and answered 25.6. Where a box reaches past the strut
    the line is now read the same way before layout, off a dry paragraph;
    where nothing does, it is the strut's line, as before.
  - `FixedWidth` asked in less room than its width answered at its own
    width, where it lays its child out at the room: its words came out on
    fewer lines than it drew them on. It is asked at the width it lays its
    child out at; in room as wide as it or wider, as before.
  - `ShrinkWidth` with a `roomFactor`, offered no height, asked its child
    how wide it is laid out with no bound on either axis, which a box of a
    ratio cannot be: `RenderAspectRatio` asserted in a debug build, and in
    release took the whole room. It lays the child out in the width it is
    offered instead: a child that takes all of it, as a ratio with no
    height to transfer does, is as wide as its content (css-sizing-4 5.1),
    what the intrinsic question answers; one short of it is the wider of
    the two, so words that wrap there keep their unwrapped width and a
    turned box (`RotatedBox`) under a height cap is as wide as the columns
    it sets at the cap, which the intrinsic question cannot see
    (`RenderConstrainedBox` asks what it holds at the height it is asked,
    not the one it caps). Offered a height, as before.
- `FloatSlot.frameShare` (new, optional): a padding written as a share of
  the containing block's width (CSS 2.1 8.4), which the `FloatFlow`'s pass
  resolves against the width it lays the child out in and adds to the
  child's `frame` -- the one width a float, laid out at a width of its own,
  is never handed. A share of a width still being worked out comes to
  nothing (css-sizing-3 5.2.1), as a `marginShare` does. For a child with
  nothing inside to place: a ratio spacer, an empty `float: left; width:
  1px; padding-bottom: 56.25%` held in by a clear after it, now holds its
  flow open at 16:9 of the flow's width at every width. Every existing call
  is unchanged.
- Every size and baseline a box of css_box's asks of what it holds before
  layout (intrinsic widths and heights, dry layout, dry baseline) is asked
  under Flutter's `debugCheckingIntrinsics` hatch where it may reach a box
  that answers nothing dry, on every Flutter: a `LayoutBuilder`, whatever
  it is asked, and a box with no dry baseline of its own (a picture, a
  flow, a rotated box, a scroll view, a viewport; on 3.38 an `Align` and an
  `AnimatedSize` too) asked a baseline. Such a box answers what a release
  build answers (no size, no baseline) where it threw in a debug build:
  a `LineBox` holding a stack on its baseline with a `LayoutBuilder` placed
  over it threw at its first layout on 3.38, and nothing under it was
  drawn. Release builds are unchanged, and so is every question that
  reaches no such box.

## 0.1.2

- A `BlockEllipsis` under a `LineClamp` that has been laid out answers a
  height asked before the clamp lays out again (intrinsic heights, dry
  layout) as the clamp will cut it, once the room it is asked in is not the
  one the clamp counted its lines in, or once anything under the clamp has
  changed (a text, a text scale, a style). It answered the budget the
  clamp's last layout told it: a title built at one line that a clamp of two
  let break into two lines once the text scale went from 1.3 to 2.0 answered
  its one line, and a grid of such cards sized its rows one line short and
  overflowed them until the page was laid out anew. Laid out and asked in
  the same room with nothing changed, a block answers as before.
  `RenderLineClamp.markNeedsLayout` only clears a flag.
- `LineBox` round a line of nothing but atomic inlines on a forced strut
  (`StrutStyle.forceStrutHeight`) answers the strut's line height and
  ascent when asked before layout (intrinsic heights, dry layout, dry
  baseline), as it is laid out: Skia sets the line at the strut whatever
  stands on it. It worked the line out of each box's own ascent and
  descent, which are Skia's unrounded ones where Blink rounds them, and a
  glyph at `vertical-align: -4px` on a 32px line answered 32.73 to an
  `IntrinsicHeight` round it. A strut that is a minimum is unchanged.
- New `OffsetSpan` and `OffsetSpans`: a run of text painted off its place
  on the line by `dx` and `dy`, as a relatively positioned inline box is
  (CSS 2.1 9.4.3, `position: relative` with `top`/`left`). The span lays
  out as the `TextSpan` it is, so the line keeps the place and no line
  grows; `OffsetSpans` round the paragraph paints it moved, each piece on
  its own line, and `FloatText` paints the pieces on its lines moved
  itself. A footnote mark at `top: -0.5em` on the baseline is drawn half
  an em up with the words round it where they were.
- New `SmallCapsSpan`: a `TextSpan` for `font-variant: small-caps` (and
  `petite-caps`, `all-small-caps`, `all-petite-caps`) in a face with no
  small capitals of its own. Each letter that changes when uppercased is
  drawn as its capital at `size`, the rest at the text's size; under `all`
  the whole run is small capitals (css-fonts-4 6.4, as a browser makes
  them up). Its `text` stays the string written, and reads back so:
  `SmallCapsSpan(text: 'oct 31, 2026', size: 11)` draws `OCT` at 11 and
  ` 31, 2026` at the paragraph's size.

## 0.1.1

- A vertical `FlexLine` handed no width of its own (fit-content) reads its
  items' `FlexCell.crossSizeFraction` against the width it comes to, where
  it read them as no size at all. The share counts as the item's content
  while the width is worked out (css-sizing-3 5.2.1), then the line is laid
  out again at that width: a `width: 90%` item of a 351-wide column is
  315.9 wide, and a column narrower than the room is its widest item's
  width, the share 90% of that. A line given its width is unchanged.
- `RatioBox` at an indefinite width is as wide as its content's max-content
  width, and as tall as that width gives through the ratio (css-sizing-3
  5.1), where it answered 0 tall. A `Column` measuring how wide the box
  wants to be asks it how tall it is with no width, then how wide at that
  height, so a picture at `width: 100%` with an `aspect-ratio` in a
  shrink-to-fit parent (`ShrinkWidth`, `IntrinsicWidth`) came out 0x0.
  Asked how wide at the height it comes to by itself, which states no height
  (css-sizing-4 5.2), it now answers its content's widths, not the ratio's:
  a percentage-width picture keeps no min-content (css-sizing-3 5.2.2), and
  its parent shrinks to the room instead of overflowing it. A height the
  box is given is still read through the ratio.
- `FractionalConstraints` asks its child how tall it is at the width the
  child is laid out at in the room, where it asked at the whole room. A
  picture of a stated width under `max-width: 100%` in a wider room stays
  its own width (CSS 2.1 10.4), but a `SizedBox` hands the width it is asked
  at on to the `AspectRatio` inside, so the picture answered the room's
  height: under an `IntrinsicHeight` it stood taller than it is. A child
  that fills its room (an `AspectRatio` of no width) is still asked at the
  room, and so is one that answers no width.
- `FloatText` sets a long paragraph in work that grows with its length when
  it is right to left, holds right-to-left letters or bidi controls, or has a
  letter or word spacing. Each of its lines was set from all the rest of the
  paragraph, so 4 times the words took 16 times the work. A paragraph set
  right to left, or holding right-to-left letters, is now read off a cut a
  little past the line, where a letter after the line settles the bidi levels
  (UAX #9). A spaced paragraph, or one with an embedding or an isolate, is
  laid out once at the line's width, and the lines after it are read off
  that layout until the width changes. Its lines break where they did.

## 0.1.0

First published version.

- Widgets for the CSS rules that Flutter's box protocol cannot state, each
  an ordinary `RenderBox` that answers Flutter's intrinsic, dry-layout and
  baseline questions:
  - lines and words: `LineBox` (and `LineBox.grown`, CSS 2.1 10.8),
    `Balance`, `Pretty`, `IndentedText`, `BlockEllipsis` (with
    `text-wrap: balance`/`pretty` under a clamp), `LineClamp`,
    `ClampedBlock`;
  - inline formatting: `InlineFlow`, `InlineFrame`, `InlineFrames`,
    `GlyphBackgrounds`;
  - baselines: `LastBaseline`, `EdgeBaseline`, `MiddleBaseline`,
    `TopBaseline`, `AlignBox`;
  - sizing: `ShrinkWidth`, `MinContentWidth`, `FixedWidth`, `KeywordClamp`,
    `Compressible`, `FractionalWidth`, `FractionalConstraints`,
    `FractionalHeight`, `FractionalMinHeight`, `LooseHeight`, `RatioBox`,
    `FloorBox`, `Inset`, `Spill`;
  - flex, grid, floats, tables and columns: `FlexLine`, `GapWrap`, `Tracks`,
    `FloatFlow`, `TableBox`, `TableCaptions`, `Layers`, `MultiColumn`
    (balanced columns with `orphans` and `widows`, css-multicol-1);
  - positioning, scrolling and clipping: `Sticky`, `SpotScope`, `SpotMark`,
    `SpotShift`, `SpotText`, `SpotArea`, `ClipBox`, `ScrollBox`,
    `DocumentExtent`;
  - painting: `Blend`, `TileMask`, `MaskLayers`, `PictureTile`, and the
    decorations and clippers (`OuterShadow`, `InnerShadow`, `DashedBorder`,
    `CornerShapeBorder`, `OutlineRing`, the gradient transforms, the
    `clip-path` shapes and others);
  - interaction: `PressWhereDrawn`.
- Text scaling: `FloatText` and `InlineFlow` scale their text by a
  `textScaler`, the ambient `MediaQuery.textScalerOf` where none is given,
  as `Text` does: the glyphs, the strut and every inline box's
  `InlineFont` together. Only text scales: an `InlineAtom`, or a
  `WidgetSpan` on a `FloatText`'s line, is laid out at its own size and
  the text in it scales once, by its own `Text` -- unlike `RichText`, which
  scales a `WidgetSpan`'s box as a whole and the text in it again.
  `TextScaler.noScaling` keeps a layout of fixed pixel metrics as written.
- Three libraries: `css_box.dart` (what a page uses), `rendering.dart` (the
  render objects and the dry-question protocols) and `bands.dart` (width
  bands), each showing its names by name; the helpers the package's own
  files share are `@internal` and in none of them.
- Tested on Flutter 3.38.5 (Dart 3.10.4) through 3.47.6, with
  `tool/test_range.sh`. The shadow cut is also tested in Chrome.
- An example app that shows every snippet of the README, and benchmarks for
  `Tracks`, `InlineFlow` and `FloatFlow` on large pages, and of how
  `FloatText` and `InlineFlow` scale with their content: a line of a
  `FloatText` is set from the words up to a cut not far past it, and an
  `InlineFlow` keeps the widths it measured for its last two contents,
  not all it ever held.
