/// The widgets of older documents, and of a page held to a browser's pixels.
///
/// A responsive app is laid out in flex lines, grid tracks and inline flows:
/// `package:css_box/css_box.dart`. These are the CSS rules it does without,
/// and are imported beside that library where a page has them:
///
///  * floats with text running round them ([FloatFlow], [FloatSlot],
///    [FloatText]; [InlineFrameSpan] is an inline box's frame in that text),
///  * a block poured into columns ([MultiColumn]),
///  * a page as tall as its content, whatever the window (`DocumentExtent`),
///  * backgrounds, clips and pictures drawn on whole logical pixels, where a
///    browser puts them ([SnappedBackground], [SnappedClipRRect],
///    [SnappedPicture]).
///
/// The render objects behind them are `package:css_box/rendering.dart`.
library;

// ignore: deprecated_member_use_from_same_package
export 'src/extent.dart' show DocumentExtent;
export 'src/float_flow.dart' show FloatClear, FloatFlow, FloatSide, FloatSlot, FloatText, FloatWidth;
export 'src/inline_frames.dart' show InlineFrameSpan;
export 'src/multi_column.dart' show MultiColumn;
export 'src/snapped_background.dart' show SnappedBackground, SnappedClipRRect;
export 'src/snapped_picture.dart' show SnappedPicture;
