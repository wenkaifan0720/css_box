/// The width switches -- `context.band`, `context.wrap`,
/// `context.widthFrom`, `context.widthBelow` -- for a page laid out on its
/// own, with no app round it. An app writes its own, in stock Flutter,
/// beside its breakpoints, so an app that imports this package for its
/// widgets sees one `band`, not two.
///
/// Deprecated: `package:css_box/runtime.dart` reads the window's width
/// (`context.w`) and picks by it (`context.w.bp(12, {768: 24})`).
library;

// ignore: deprecated_member_use_from_same_package
export 'src/bands.dart' show WidthBands;
