/// The state runtime of a page whose stylesheet drives its states: hover,
/// focus, press and toggles held by [StateOwner] and [StateToggle] under one
/// [CssStates], and each property read from them, through its transition, as
/// `context.state({WidgetState.hovered: a, WidgetState.any: b})`.
///
/// Kept in its own library, apart from `package:css_box/runtime.dart`: it adds
/// `state`, `stateOf`, `isOn` and `keyframes` to every [BuildContext]
/// ([CssStateReads]), which only a page that uses [CssStates] can read.
library;

export 'src/css_states.dart'
    show
        CssAnimation,
        CssState,
        CssStateReads,
        CssStates,
        CssStatesState,
        StateOwner,
        StateToggle,
        Steps,
        Timing,
        cssKey,
        focusVisible,
        focusWithin;
