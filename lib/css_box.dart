/// Layout widgets for the sizes Flutter's own cannot express.
///
/// Flutter's box protocol is one pass: a parent hands down constraints and
/// a child answers with a size. That is enough for most layouts and not
/// for many that browsers do routinely -- a word too wide for its line
/// that overflows whole, a box as wide as its content up to the room it
/// has, a row of items that shrink by how wide they want to be, items on
/// tracks shared across rows, a paragraph whose inline boxes are boxes.
/// Each widget here is one CSS rule Flutter's own widgets cannot state, and
/// each is an ordinary
/// `RenderBox` underneath: it answers the intrinsic, dry-layout and
/// baseline questions Flutter's own boxes ask, so it composes with them.
///
/// Nothing here is a CSS renderer and nothing here parses a stylesheet.
///
/// Floats, multi-column blocks and the boxes that only match a browser's
/// pixels are `package:css_box/legacy.dart`, imported beside this one.
///
/// The render objects behind these widgets, and what a render object needs
/// to sit inside one or to host one, are `package:css_box/rendering.dart`.
library;

// ignore: deprecated_member_use_from_same_package
export 'src/backdrop_blur.dart' show ClippedBackdropBlur, CssBackdropFilter;
export 'src/baseline.dart' show LastBaseline, MiddleBaseline, TopBaseline;
export 'src/blend.dart' show Blend, CanvasFiltered;
export 'src/clip.dart' show ClipBox, InsetClip, RoundInsetClip;
export 'src/compressible.dart' show Compressible;
export 'src/content.dart' show MinContentWidth;
export 'src/dashed.dart' show DashedBorder;
export 'src/edge_span.dart' show edgeSpan;
export 'src/edges.dart' show AutoEdges;
export 'src/extent.dart' show FixedLayer;
export 'src/face_metrics.dart' show FaceMetrics;
export 'src/flex_line.dart' show FlexCell, FlexKeyword, FlexLine;
export 'src/fraction.dart' show FractionalConstraints, FractionalWidth;
export 'src/glyph_background.dart' show GlyphBackgroundSpan, GlyphBackgrounds;
export 'src/gradient.dart'
    show
        GradientAngle,
        GradientBand,
        GradientOval,
        GradientStripe,
        LengthStopsGradient,
        LengthStopsRadialGradient,
        OvalExtent;
export 'src/inline_flow.dart'
    show
        InlineAtom,
        InlineBox,
        InlineBreak,
        InlineFlow,
        InlineFont,
        InlineNode,
        InlineText,
        OverflowWrap,
        TextWrapStyle,
        VerticalAlign,
        VerticalAlignKeyword,
        WhiteSpace,
        WordBreak;
export 'src/inset.dart' show Inset;
export 'src/layered_decoration.dart' show LayeredDecoration;
export 'src/lifted.dart' show Lifted;
export 'src/linebox.dart' show LineBox;
export 'src/mitered.dart' show MiteredBorder;
export 'src/natural.dart' show NaturalSize;
export 'src/picture_tile.dart' show PictureTile;
export 'src/ratio.dart' show RatioBox;
export 'src/scroll.dart' show ScrollBox;
export 'src/shadow.dart' show InnerShadow, OuterShadow;
export 'src/shape_clip.dart' show ClipPoint, PolygonClip;
export 'src/shrink.dart' show ShrinkWidth;
export 'src/spill.dart' show Spill;
export 'src/sticky.dart' show Sticky, StickyBlock;
export 'src/table.dart' show TableAlign, TableBand, TableBox, TableCaptions, TableShift, TableSlot;
export 'src/tracks.dart' show CellAlign, TrackCell, TrackContent, TrackFlow, TrackSize, Tracks;
