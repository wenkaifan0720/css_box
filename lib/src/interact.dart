import 'dart:async' show Timer;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

/// Tracks hover and pointer-press state for interactive elements.
class Interact extends StatefulWidget {
  /// Creates an [Interact] widget that rebuilds via [builder] when hover or
  /// pointer-press state changes.
  const Interact({super.key, this.cursor = MouseCursor.defer, required this.builder});

  /// Mouse cursor displayed while the pointer hovers over the widget.
  final MouseCursor cursor;

  /// Builds the child widget given the current `hovered` and `pressed` states.
  final Widget Function(BuildContext context, bool hovered, bool pressed) builder;

  @override
  State<Interact> createState() => _InteractState();
}

class _InteractState extends State<Interact> {
  var _hovered = false;
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor,
      opaque: false,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: widget.builder(context, _hovered, _pressed),
      ),
    );
  }
}

/// Tells [onChanged] when a pointer comes over [child] and when the last one
/// leaves it (`:hover`), for a page that keeps the state itself.
///
/// It holds no state a build reads, takes no hover from what is under it, and
/// counts each pointing device on its own, so one that leaves while another
/// is over the box changes nothing. Taken out of the tree it tells nothing:
/// the page that held the state decides what becomes of it.
class HoverRegion extends StatefulWidget {
  /// Creates a [HoverRegion] calling [onChanged] with `true` on enter and
  /// `false` on exit.
  const HoverRegion({super.key, this.cursor = MouseCursor.defer, required this.onChanged, required this.child});

  /// Mouse cursor displayed while the pointer hovers over the widget.
  final MouseCursor cursor;

  /// Called with whether a pointer is over [child], each time that changes.
  final ValueChanged<bool> onChanged;

  /// The widget the pointer is tracked over.
  final Widget child;

  @override
  State<HoverRegion> createState() => _HoverRegionState();
}

class _HoverRegionState extends State<HoverRegion> {
  final _devices = <int>{};

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor,
      opaque: false,
      onEnter: (event) {
        if (!mounted) return;
        final first = _devices.isEmpty;
        _devices.add(event.device);
        if (first) widget.onChanged(true);
      },
      onExit: (event) {
        if (!mounted || !_devices.remove(event.device)) return;
        if (_devices.isEmpty) widget.onChanged(false);
      },
      child: widget.child,
    );
  }
}

/// A control that calls [onTap] for a tap and for Enter or Space while it
/// holds focus, as a browser activates a `<button>`.
class TapAction extends StatelessWidget {
  /// Creates a [TapAction] calling [onTap] when [child] is activated.
  const TapAction({
    super.key,
    required this.onTap,
    this.cursor = SystemMouseCursors.click,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    required this.child,
  });

  /// Called once for each activation, by pointer, keyboard or a screen reader.
  final VoidCallback onTap;

  /// Mouse cursor displayed while the pointer hovers over the widget.
  final MouseCursor cursor;

  /// The focus node to use in place of the widget's own.
  final FocusNode? focusNode;

  /// Whether to take focus when first shown.
  final bool autofocus;

  /// Whether the control takes focus: false for one a page keeps out of the
  /// keyboard's way (`tabindex="-1"`), which still takes a tap.
  final bool canRequestFocus;

  /// The control as drawn. All of its box takes the tap.
  final Widget child;

  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  Object? _activate(Intent _) {
    onTap();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: _shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: _activate),
        },
        child: MouseRegion(
          cursor: cursor,
          child: Focus(
            focusNode: focusNode,
            autofocus: autofocus,
            canRequestFocus: canRequestFocus,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
          ),
        ),
      ),
    );
  }
}

/// A [DecoratedBox] that runs to each new [decoration] over [duration]
/// (`transition: background-color, border-color, box-shadow`).
///
/// The first decoration shows at once. Unlike an [AnimatedContainer], whose
/// decoration pads what it holds by its border, it takes no room.
class AnimatedDecoratedBox extends StatelessWidget {
  /// Creates an [AnimatedDecoratedBox] painting [decoration] on [child].
  const AnimatedDecoratedBox({
    super.key,
    required this.decoration,
    this.position = DecorationPosition.background,
    required this.duration,
    this.curve = Curves.linear,
    this.onEnd,
    this.child,
  });

  /// The decoration to come to.
  final Decoration decoration;

  /// Whether it paints under [child] or over it.
  final DecorationPosition position;

  /// How long a change takes.
  final Duration duration;

  /// The easing of a change.
  final Curve curve;

  /// Called when a change is over.
  final VoidCallback? onEnd;

  /// The widget the decoration is painted on.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Decoration>(
      tween: DecorationTween(end: decoration),
      duration: duration,
      curve: curve,
      onEnd: onEnd,
      builder: (context, decoration, child) => DecoratedBox(decoration: decoration, position: position, child: child),
      child: child,
    );
  }
}

/// A [Transform.translate] that runs to each new [offset] over [duration]
/// (`transition: transform` of a `translate()`). The first offset shows at
/// once.
class AnimatedTranslate extends StatelessWidget {
  /// Creates an [AnimatedTranslate] painting [child] moved by [offset].
  const AnimatedTranslate({
    super.key,
    required this.offset,
    this.transformHitTests = true,
    this.filterQuality,
    required this.duration,
    this.curve = Curves.linear,
    this.onEnd,
    this.child,
  });

  /// How far to come to, in logical pixels.
  final Offset offset;

  /// Whether a press finds [child] where it is painted.
  final bool transformHitTests;

  /// How the moved child is sampled; see [Transform.filterQuality].
  final FilterQuality? filterQuality;

  /// How long a change takes.
  final Duration duration;

  /// The easing of a change.
  final Curve curve;

  /// Called when a change is over.
  final VoidCallback? onEnd;

  /// The widget to move.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Offset>(
      tween: Tween<Offset>(end: offset),
      duration: duration,
      curve: curve,
      onEnd: onEnd,
      builder: (context, offset, child) => Transform.translate(
        offset: offset,
        transformHitTests: transformHitTests,
        filterQuality: filterQuality,
        child: child,
      ),
      child: child,
    );
  }
}

/// A [Transform.rotate] that runs to each new [angle] over [duration]
/// (`transition: transform` of a `rotate()`). The first angle shows at once.
///
/// The angle is in radians, as `Transform.rotate` takes it, where an
/// [AnimatedRotation] counts turns.
class AnimatedRotate extends StatelessWidget {
  /// Creates an [AnimatedRotate] painting [child] turned by [angle].
  const AnimatedRotate({
    super.key,
    required this.angle,
    this.origin,
    this.alignment = Alignment.center,
    this.transformHitTests = true,
    this.filterQuality,
    required this.duration,
    this.curve = Curves.linear,
    this.onEnd,
    this.child,
  });

  /// The clockwise angle to come to, in radians.
  final double angle;

  /// The point to turn about, from [alignment]'s; see [Transform.origin].
  final Offset? origin;

  /// The point of the box to turn about (`transform-origin`).
  final AlignmentGeometry? alignment;

  /// Whether a press finds [child] where it is painted.
  final bool transformHitTests;

  /// How the turned child is sampled; see [Transform.filterQuality].
  final FilterQuality? filterQuality;

  /// How long a change takes.
  final Duration duration;

  /// The easing of a change.
  final Curve curve;

  /// Called when a change is over.
  final VoidCallback? onEnd;

  /// The widget to turn.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: angle),
      duration: duration,
      curve: curve,
      onEnd: onEnd,
      builder: (context, angle, child) => Transform.rotate(
        angle: angle,
        origin: origin,
        alignment: alignment,
        transformHitTests: transformHitTests,
        filterQuality: filterQuality,
        child: child,
      ),
      child: child,
    );
  }
}

/// Tracks whether any descendant currently holds focus (`:focus-within`).
class FocusWithin extends StatefulWidget {
  /// Creates a [FocusWithin] scope rebuilding via [builder] whenever descendant
  /// focus enters or leaves.
  const FocusWithin({super.key, required this.builder});

  /// Builds the child widget given whether any descendant currently has focus.
  final Widget Function(BuildContext context, bool focusWithin) builder;

  @override
  State<FocusWithin> createState() => _FocusWithinState();
}

class _FocusWithinState extends State<FocusWithin> {
  var _focusWithin = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (hasFocus) => setState(() => _focusWithin = hasFocus),
      child: widget.builder(context, _focusWithin),
    );
  }
}

/// Tracks `:focus` and `:focus-visible` state for focusable elements.
class FocusState extends StatefulWidget {
  /// Creates a [FocusState] widget rebuilding via [builder] when focus changes.
  const FocusState({super.key, required this.builder});

  /// Builds the child widget given the current `focused` and `focusVisible` flags.
  final Widget Function(BuildContext context, bool focused, bool focusVisible) builder;

  @override
  State<FocusState> createState() => _FocusStateState();
}

class _FocusStateState extends State<FocusState> {
  var _focused = false;
  var _focusVisible = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (hasFocus) => setState(() {
        _focused = hasFocus;
        _focusVisible = hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
      }),
      child: widget.builder(context, _focused, _focusVisible),
    );
  }
}

/// Drives a CSS `@keyframes` animation timeline with delay, repeat, and
/// reduced-motion support.
class KeyframeDriver extends StatefulWidget {
  /// Creates a [KeyframeDriver] running for [duration] with optional [delay],
  /// [iterations] (`-1` for infinite), direction, and pause controls.
  const KeyframeDriver({
    super.key,
    required this.duration,
    this.delay = Duration.zero,
    this.iterations = -1,
    this.reverse = false,
    this.alternate = false,
    this.paused = false,
    this.restValue = 0.0,
    this.child,
    required this.builder,
  });

  /// Duration of one animation cycle.
  final Duration duration;

  /// Initial delay before starting the animation.
  final Duration delay;

  /// Number of iterations to run, or negative for infinite repetition.
  final int iterations;

  /// Whether each iteration runs in reverse (`1.0` to `0.0`).
  final bool reverse;

  /// Whether consecutive iterations alternate forward and reverse.
  final bool alternate;

  /// Whether playback is currently paused.
  final bool paused;

  /// Static value used when `MediaQuery.disableAnimationsOf(context)` is true.
  final double restValue;

  /// Optional subtree passed through unchanged to [builder].
  final Widget? child;

  /// Builds the animated subtree from the controller's `0..1` [Animation].
  final Widget Function(BuildContext context, Animation<double> anim, Widget? child) builder;

  @override
  State<KeyframeDriver> createState() => _KeyframeDriverState();
}

class _KeyframeDriverState extends State<KeyframeDriver> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delayTimer;
  var _remaining = 0;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration, value: widget.reverse ? 1.0 : 0.0);
    if (widget.iterations > 1) {
      _controller.addStatusListener((status) {
        if ((status != AnimationStatus.completed && status != AnimationStatus.dismissed) || --_remaining <= 0) return;
        if (widget.alternate) {
          status == AnimationStatus.completed ? _controller.reverse() : _controller.forward();
        } else {
          widget.reverse ? _controller.reverse(from: 1.0) : _controller.forward(from: 0.0);
        }
      });
    }
  }

  void _start() {
    if (widget.paused) return;
    if (widget.iterations < 0) {
      _controller.repeat(reverse: widget.alternate);
      return;
    }
    _remaining = widget.iterations;
    widget.reverse ? _controller.reverse(from: 1.0) : _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _delayTimer?.cancel();
      _controller
        ..stop()
        ..value = widget.restValue;
      return;
    }
    if (_started) return;
    _started = true;
    if (widget.delay > Duration.zero) {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _start();
      });
    } else {
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant KeyframeDriver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused == oldWidget.paused) return;
    if (widget.paused) {
      _controller.stop(canceled: false);
    } else if (!MediaQuery.disableAnimationsOf(context)) {
      _start();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => widget.builder(context, _controller, child),
    );
  }
}

/// Dismisses the active focus node, if any.
void unfocus() => FocusManager.instance.primaryFocus?.unfocus();
