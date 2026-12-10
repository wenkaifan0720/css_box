import 'dart:async' show Timer;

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
