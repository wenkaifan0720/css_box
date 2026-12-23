/// Runtime interaction, form control, navigation, and responsive extensions
/// for CSS-generated Flutter pages.
///
/// Kept in its own library so apps importing `package:css_box/css_box.dart`
/// for layout widgets do not pull in `BuildContext`/`double` extensions
/// (`isDark`, `w`, `h`, `bp`) or form/route helpers unless they opt in.
library;

export 'src/form_controls.dart'
    show
        FormOverlay,
        HtmlCheckbox,
        HtmlDateField,
        HtmlDatePickerIcon,
        HtmlRadio,
        HtmlRangeInput,
        HtmlSelect,
        HtmlSelectOption,
        HtmlSelectValue,
        HtmlTextInput;
export 'src/html_request.dart'
    show
        HtmlAnchorTarget,
        HtmlFormField,
        HtmlFormScope,
        HtmlLink,
        HtmlRequest,
        HtmlRequestHandler,
        HtmlRequestKind,
        HtmlRequestScope;
export 'src/interact.dart'
    show
        AnimatedDecoratedBox,
        AnimatedRotate,
        AnimatedTranslate,
        FocusState,
        FocusWithin,
        HoverRegion,
        Interact,
        KeyframeDriver,
        TapAction,
        unfocus;
export 'src/navigation.dart' show RouteHandler, RouteScope;
export 'src/responsive.dart' show DarkScheme, ResponsiveContext, ResponsiveWidth;
