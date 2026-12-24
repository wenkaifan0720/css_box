/// The render objects behind css_box's widgets, those of `legacy.dart`
/// among them, and what a render object needs to sit inside one of them or
/// to host one.
///
/// A page needs none of this: its widgets are `package:css_box/css_box.dart`.
/// This library is for code that composes at the render layer -- a
/// `RenderBox` of its own that holds css_box's boxes, or a test that reads
/// what they laid out -- and is imported beside that one.
///
/// THE DRY QUESTIONS. Every box here answers Flutter's dry layout and dry
/// baseline questions, and asks them of what it holds through
/// [dryBaselineOf] and [dryLastBaselineOf]: a box that answers no dry
/// baseline but by asserting -- an `Align` on Flutter 3.38, a proxy over
/// a box with no baseline from 3.41 to 3.47 -- is asked under Flutter's
/// own `debugCheckingIntrinsics` hatch, and only where the question can
/// reach one. A box of your own that does the same mixes in
/// [AsksGuarded]; one that can say where its last line's baseline is
/// without being laid out mixes in [DryLastBaseline]; a proxy that answers
/// its child's dry baseline, and none where the child has none, mixes in
/// [ChildDryBaseline]; a container that has one baseline whichever is asked
/// mixes in [OneBaseline].
library;

export 'src/backdrop_blur.dart' show RenderClippedBackdropBlur;
export 'src/baseline.dart' show RenderLastBaseline, RenderMiddleBaseline, RenderTopBaseline;
export 'src/blend.dart' show RenderBlend, RenderCanvasFiltered;
export 'src/clip.dart' show RenderClipBox;
export 'src/compressible.dart' show RenderCompressible;
export 'src/content.dart' show RenderMinContentWidth;
export 'src/dry.dart'
    show AsksGuarded, ChildDryBaseline, DryLastBaseline, OneBaseline, dryBaselineOf, dryLastBaselineOf;
// ignore: deprecated_member_use_from_same_package
export 'src/extent.dart' show RenderDocumentExtent, RenderFixedLayer, furthestEdge;
export 'src/flex_line.dart' show FlexLineParentData, RenderFlexLine;
export 'src/float_flow.dart' show FloatFlowParentData, RenderFloatFlow, RenderFloatText;
export 'src/fraction.dart' show RenderFractionalConstraints, RenderFractionalWidth;
export 'src/glyph_background.dart' show RenderGlyphBackgrounds;
export 'src/inline_flow.dart' show InlineFlowParentData, RenderInlineFlow;
export 'src/inset.dart' show RenderInset, RoomHost;
export 'src/lifted.dart' show RenderLifted;
export 'src/snapped_picture.dart' show RenderSnappedPicture;
export 'src/linebox.dart' show RenderLineBox;
export 'src/multi_column.dart' show MultiColumnParentData, RenderMultiColumn;
export 'src/picture_tile.dart' show RenderPictureTile;
export 'src/ratio.dart' show RenderRatioBox;
export 'src/natural.dart' show RenderNaturalSize;
export 'src/scroll.dart' show RenderScrollPort;
export 'src/shrink.dart' show RenderShrinkWidth;
export 'src/spill.dart' show RenderSpill;
export 'src/sticky.dart' show HoldsSticky, RenderSticky, RenderStickyBlock, RenderStickyPort;
export 'src/table.dart'
    show
        RenderTableBand,
        RenderTableBox,
        RenderTableCaptions,
        RenderTableShift,
        RenderTableSlot,
        TableBoxParentData,
        TableCaptionsParentData;
export 'src/tracks.dart' show RenderTracks, TrackCellParentData;
