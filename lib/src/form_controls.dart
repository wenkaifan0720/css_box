/// The form controls of a converted page: each is the control as the page draws
/// it until it is used, then a live one.
library;

// `Theme` says whether the host draws itself dark; `material.dart` is
// deprecated where Material has moved to a package of its own.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import 'dry.dart';
import 'html_request.dart';

// Whether the controls are drawn dark: in a dark `Theme`, or on a dark
// platform where the page has dark styles of its own.
bool _dark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ||
    (ControlScheme.of(context) && MediaQuery.platformBrightnessOf(context) == Brightness.dark);

Color _ink(BuildContext context, Color? color) =>
    color ?? DefaultTextStyle.of(context).style.color ?? _foreground(context);

Color _foreground(BuildContext context) => _dark(context) ? const Color(0xFFF3F6FA) : const Color(0xFF1F1F1F);

Color _surface(BuildContext context) => _dark(context) ? const Color(0xFF242831) : const Color(0xFFFFFFFF);

Color _border(BuildContext context) => _dark(context) ? const Color(0xFFA7B0BF) : const Color(0xFF767676);

Color _accent(BuildContext context) => _dark(context) ? const Color(0xFF78B5FF) : const Color(0xFF0075FF);

/// Ensures an [Overlay] exists for [HtmlSelect] popups even when hosted inside
/// a bare [WidgetsApp.builder] without an enclosing [Navigator]. Passes [child]
/// through directly whenever an ancestor [Overlay] is already present.
class FormOverlay extends StatefulWidget {
  /// Creates a [FormOverlay] wrapping [child].
  const FormOverlay({super.key, this.hasDarkStyles, required this.child});

  /// Whether the page is drawn dark when the platform is, as
  /// [HtmlRequestScope.hasDarkStyles] says of its own.
  final bool? hasDarkStyles;

  /// Subtree to display inside an [Overlay] if none is already present.
  final Widget child;

  @override
  State<FormOverlay> createState() => _FormOverlayState();
}

class _FormOverlayState extends State<FormOverlay> {
  OverlayEntry? _entry;

  @override
  void didUpdateWidget(FormOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry?.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;
    if (Overlay.maybeOf(context) != null) {
      page = widget.child;
    } else {
      _entry ??= OverlayEntry(builder: (_) => widget.child);
      page = Overlay(initialEntries: [_entry!]);
    }
    return ControlScheme.maybe(widget.hasDarkStyles, page);
  }
}

/// Interactive text input (`<input>` and `<textarea>`): renders [restChild]
/// identically at rest and activates a live [EditableText] when focused or edited.
class HtmlTextInput extends StatefulWidget {
  /// Creates an [HtmlTextInput] that displays [restChild] at rest and activates
  /// an [EditableText] on tap, or on Enter or Space while it holds focus.
  const HtmlTextInput({
    super.key,
    required this.restChild,
    this.initialValue = '',
    this.placeholder = '',
    this.style = const TextStyle(),
    this.textAlign = TextAlign.start,
    this.obscureText = false,
    this.multiline = false,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.fieldName,
    this.fieldOrder = 0,
    this.label,
    this.onFocusChanged,
    this.onEmptyChanged,
  });

  /// Visual representation displayed before the field is focused or edited.
  final Widget restChild;

  /// Initial text value seeded into the text controller.
  final String initialValue;

  /// Placeholder text shown faintly in the live field while it is empty.
  final String placeholder;

  /// Text style applied to the live [EditableText], over the one around it.
  final TextStyle style;

  /// Horizontal text alignment for the live [EditableText].
  final TextAlign textAlign;

  /// Whether input characters are obscured (e.g. password fields).
  final bool obscureText;

  /// Whether the input allows multiple lines (`<textarea>`).
  final bool multiline;

  /// The app's own controller, used in place of one seeded with [initialValue].
  final TextEditingController? controller;

  /// Called with the text each time it changes.
  final ValueChanged<String>? onChanged;

  /// Called with the text when the keyboard submits it.
  final ValueChanged<String>? onSubmitted;

  /// The keyboard to ask for; by default the one [multiline] calls for.
  final TextInputType? keyboardType;

  /// The `name` it submits its text as with the enclosing [HtmlFormScope]; null
  /// submits nothing.
  final String? fieldName;

  /// The control's place among the form's, lowest first.
  final int fieldOrder;

  /// What a screen reader calls the field.
  final String? label;

  /// Optional callback invoked when focus changes.
  final ValueChanged<bool>? onFocusChanged;

  /// Optional callback invoked when emptiness changes.
  final ValueChanged<bool>? onEmptyChanged;

  @override
  State<HtmlTextInput> createState() => _HtmlTextInputState();
}

class _HtmlTextInputState extends State<HtmlTextInput> {
  TextEditingController? _ownController;
  FocusNode? _focusNode;
  VoidCallback? _unregisterField;
  bool _focused = false;

  /// Whether the live field shows: from the press that asks for it, a frame
  /// before it takes focus, until it loses it.
  bool _live = false;
  bool _empty = true;
  String _lastText = '';

  static const _activateShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  TextEditingController? get _activeController => widget.controller ?? _ownController;
  String get _currentText => _activeController?.text ?? widget.initialValue;

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller?.text ?? widget.initialValue;
    _empty = _lastText.isEmpty;
    widget.controller?.addListener(_onText);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFormRegistration();
  }

  @override
  void didUpdateWidget(HtmlTextInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?.removeListener(_onText);
      widget.controller?.addListener(_onText);
      _lastText = _currentText;
      _empty = _lastText.isEmpty;
    }
    if (oldWidget.fieldName != widget.fieldName || oldWidget.fieldOrder != widget.fieldOrder) {
      _syncFormRegistration();
    }
  }

  void _syncFormRegistration() {
    _unregisterField?.call();
    _unregisterField = registerFormField(
      context,
      this,
      widget.fieldName,
      widget.fieldOrder,
      () => widget.fieldName == null ? const [] : [MapEntry(widget.fieldName!, _currentText)],
    );
  }

  void _ensureActive() {
    if (widget.controller == null && _ownController == null) {
      _ownController = TextEditingController(text: widget.initialValue)..addListener(_onText);
    }
    _focusNode ??= FocusNode(debugLabel: 'css_box:input')..addListener(_onFocus);
  }

  void _onText() {
    final text = _currentText;
    final empty = text.isEmpty;
    if (empty != _empty) {
      _empty = empty;
      widget.onEmptyChanged?.call(empty);
    }
    if (text != _lastText) {
      _lastText = text;
      widget.onChanged?.call(text);
    }
    if (mounted) setState(() {});
  }

  void _onFocus() {
    final focused = _focusNode!.hasFocus;
    if (focused != _focused) {
      _focused = _live = focused;
      widget.onFocusChanged?.call(focused);
      if (mounted) setState(() {});
    }
  }

  void _activate() {
    _ensureActive();
    setState(() => _live = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode?.requestFocus();
    });
  }

  @override
  void dispose() {
    _unregisterField?.call();
    widget.controller?.removeListener(_onText);
    _ownController?.dispose();
    _focusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeCtrl = _activeController;
    final edited = activeCtrl != null && activeCtrl.text != widget.initialValue;
    if (!_live && !edited) {
      return Semantics(
        textField: true,
        label: widget.label,
        obscured: widget.obscureText,
        value: widget.obscureText ? '•' * _currentText.length : _currentText,
        hint: widget.placeholder.isNotEmpty ? widget.placeholder : null,
        onTap: _activate,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.text,
          shortcuts: _activateShortcuts,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _activate,
            // A `<textarea>` cuts the lines past its rows, which it scrolls to.
            child: widget.multiline
                ? ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      fit: OverflowBoxFit.deferToChild,
                      child: widget.restChild,
                    ),
                  )
                : widget.restChild,
          ),
        ),
      );
    }
    _ensureActive();
    final ctrl = _activeController!;
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final cursor = style.color ?? _foreground(context);
    final field = EditableText(
      controller: ctrl,
      focusNode: _focusNode!,
      style: style,
      cursorColor: cursor,
      backgroundCursorColor: const Color(0x33808080),
      selectionColor: const Color(0x443B82F6),
      textAlign: widget.textAlign,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType ?? (widget.multiline ? TextInputType.multiline : TextInputType.text),
      maxLines: widget.multiline ? null : 1,
      onSubmitted: widget.onSubmitted,
    );
    if (ctrl.text.isEmpty && widget.placeholder.isNotEmpty) {
      return Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          IgnorePointer(
            child: Text(
              widget.placeholder,
              style: style.copyWith(color: (style.color ?? _foreground(context)).withValues(alpha: 0.55)),
              textAlign: widget.textAlign,
              maxLines: widget.multiline ? null : 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          field,
        ],
      );
    }
    return field;
  }
}

/// Interactive range slider (`<input type="range">`).
class HtmlRangeInput extends StatefulWidget {
  /// Creates an [HtmlRangeInput] spanning [min]..[max] starting at [initialValue].
  const HtmlRangeInput({
    super.key,
    this.min = 0,
    this.max = 100,
    required this.initialValue,
    this.step = 1,
    this.accentColor,
    this.trackColor,
    this.thumbSize = 18,
    this.trackHeight,
    this.solidThumb = false,
    this.paintTrackAtRest = false,
    this.paintTrackOnDrag = true,
    this.onChanged,
    this.fieldName,
    this.fieldOrder = 0,
  });

  /// Minimum slider value.
  final double min;

  /// Maximum slider value.
  final double max;

  /// Initial slider value.
  final double initialValue;

  /// Step increment when dragging or tapping (`<= 0` for continuous).
  final double step;

  /// Active fill and thumb accent color; null is a browser's own, light or dark.
  final Color? accentColor;

  /// Inactive track rail color; null is a browser's own, light or dark.
  final Color? trackColor;

  /// Diameter of the draggable thumb circle.
  final double thumbSize;

  /// Optional explicit track rail height.
  final double? trackHeight;

  /// Whether the thumb is filled with the accent color instead of the page's
  /// surface.
  final bool solidThumb;

  /// Whether to paint the rail before user interaction.
  final bool paintTrackAtRest;

  /// Whether to paint the rail once the user interacts with the slider.
  final bool paintTrackOnDrag;

  /// Called with the value each time it changes.
  final ValueChanged<double>? onChanged;

  /// The `name` it submits its value as with the enclosing [HtmlFormScope]; null
  /// submits nothing.
  final String? fieldName;

  /// The control's place among the form's, lowest first.
  final int fieldOrder;

  @override
  State<HtmlRangeInput> createState() => _HtmlRangeInputState();
}

class _HtmlRangeInputState extends State<HtmlRangeInput> {
  late double _value = widget.initialValue.clamp(widget.min, widget.max);
  bool _interacted = false;
  bool _dragging = false;
  VoidCallback? _unregisterField;

  String _formatValue(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFormRegistration();
  }

  @override
  void didUpdateWidget(HtmlRangeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fieldName != widget.fieldName || oldWidget.fieldOrder != widget.fieldOrder) {
      _syncFormRegistration();
    }
  }

  void _syncFormRegistration() {
    _unregisterField?.call();
    _unregisterField = registerFormField(
      context,
      this,
      widget.fieldName,
      widget.fieldOrder,
      () => widget.fieldName == null ? const [] : [MapEntry(widget.fieldName!, _formatValue(_value))],
    );
  }

  @override
  void dispose() {
    _unregisterField?.call();
    super.dispose();
  }

  double get _fraction {
    final span = widget.max - widget.min;
    if (span <= 0) return 0;
    return ((_value - widget.min) / span).clamp(0.0, 1.0);
  }

  void _updateFromDx(double dx, double width) {
    final usable = (width - widget.thumbSize).clamp(1.0, double.infinity);
    final rawFrac = ((dx - widget.thumbSize / 2) / usable).clamp(0.0, 1.0);
    var next = widget.min + rawFrac * (widget.max - widget.min);
    if (widget.step > 0) {
      next = widget.min + ((next - widget.min) / widget.step).round() * widget.step;
    }
    next = next.clamp(widget.min, widget.max);
    if (next != _value || !_interacted) {
      final changed = next != _value;
      setState(() {
        _value = next;
        _interacted = true;
      });
      if (changed) widget.onChanged?.call(next);
    }
  }

  double _currentWidth() {
    final ro = context.findRenderObject();
    return ro is RenderBox && ro.hasSize ? ro.size.width : 120.0;
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor ?? _accent(context);
    final showTrack = widget.paintTrackAtRest || (_interacted && widget.paintTrackOnDrag);
    final thumb = Align(
      alignment: Alignment(_fraction * 2 - 1, 0),
      child: SizedBox(
        width: widget.thumbSize,
        height: 0,
        child: OverflowBox(
          minWidth: widget.thumbSize,
          maxWidth: widget.thumbSize,
          minHeight: widget.thumbSize,
          maxHeight: widget.thumbSize,
          child: AnimatedScale(
            scale: _dragging ? 1.15 : 1.0,
            duration: const Duration(milliseconds: 90),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.solidThumb ? accent : _surface(context),
                shape: BoxShape.circle,
                border: widget.solidThumb ? null : Border.fromBorderSide(BorderSide(color: accent, width: 2)),
                boxShadow: widget.solidThumb
                    ? null
                    : const [BoxShadow(color: Color(0x28000000), blurRadius: 4, offset: Offset(0, 1))],
              ),
            ),
          ),
        ),
      ),
    );
    return LimitedBox(
      maxWidth: 120.0,
      maxHeight: 6.0,
      child: SizedBox.expand(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _updateFromDx(d.localPosition.dx, _currentWidth()),
            onHorizontalDragStart: (d) {
              setState(() => _dragging = true);
              _updateFromDx(d.localPosition.dx, _currentWidth());
            },
            onHorizontalDragUpdate: (d) => _updateFromDx(d.localPosition.dx, _currentWidth()),
            onHorizontalDragEnd: (_) => setState(() => _dragging = false),
            onHorizontalDragCancel: () => setState(() => _dragging = false),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (showTrack)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _HtmlRangeTrackPainter(
                        fraction: _fraction,
                        accentColor: accent,
                        trackColor:
                            widget.trackColor ?? (_dark(context) ? const Color(0xFF4A5361) : const Color(0xFFEFEFEF)),
                        borderColor: _border(context).withValues(alpha: 0.5),
                        thumbSize: widget.thumbSize,
                        trackHeight: widget.trackHeight,
                      ),
                    ),
                  ),
                Positioned.fill(child: thumb),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HtmlRangeTrackPainter extends CustomPainter {
  const _HtmlRangeTrackPainter({
    required this.fraction,
    required this.accentColor,
    required this.trackColor,
    required this.borderColor,
    required this.thumbSize,
    required this.trackHeight,
  });

  final double fraction;
  final Color accentColor;
  final Color trackColor;
  final Color borderColor;
  final double thumbSize;
  final double? trackHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final isNativeRail = trackHeight == null && h > 8.0;
    final railH = trackHeight ?? (h > 8.0 ? 8.0 : h);
    final railTop = (h - railH) / 2;
    final usable = (w - thumbSize).clamp(0.0, double.infinity);
    final fillW = (fraction * usable + thumbSize / 2).clamp(0.0, w);
    final rr = Radius.circular(railH / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, railTop, w, railH), rr), Paint()..color = trackColor);
    if (isNativeRail && w > 1.0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, railTop + 0.5, w - 1.0, railH - 1.0),
          Radius.circular((railH - 1.0) / 2),
        ),
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, railTop, fillW, railH), rr),
      Paint()..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(_HtmlRangeTrackPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.thumbSize != thumbSize ||
      oldDelegate.trackHeight != trackHeight;
}

class _HtmlSelectScope extends InheritedWidget {
  const _HtmlSelectScope({
    required this.selectedLabel,
    required this.longestLabel,
    required this.changed,
    required super.child,
  });

  final String selectedLabel;
  final String longestLabel;
  final bool changed;

  @override
  bool updateShouldNotify(_HtmlSelectScope oldWidget) =>
      oldWidget.selectedLabel != selectedLabel ||
      oldWidget.longestLabel != longestLabel ||
      oldWidget.changed != changed;
}

/// One `<option>` of an [HtmlSelect].
@immutable
class HtmlSelectOption {
  /// An option shown as [label] and submitted as [value], which is the label
  /// where none is given.
  const HtmlSelectOption({required this.label, String? value, this.disabled = false}) : value = value ?? label;

  /// The text of the option.
  final String label;

  /// What choosing it submits, and what [HtmlSelect.onChanged] is told.
  final String value;

  /// Whether it is listed but cannot be chosen.
  final bool disabled;

  @override
  bool operator ==(Object other) =>
      other is HtmlSelectOption && label == other.label && value == other.value && disabled == other.disabled;

  @override
  int get hashCode => Object.hash(label, value, disabled);
}

/// Interactive select menu (`<select>`): preserves the exact rest appearance of
/// [child] and opens an anchored option list via [Overlay] when tapped.
class HtmlSelect extends StatefulWidget {
  /// Creates an [HtmlSelect] presenting [options], each a label or an
  /// [HtmlSelectOption], starting at [initialIndex].
  const HtmlSelect({
    super.key,
    required List<Object> options,
    this.onChanged,
    int? initialIndex,
    this.fieldName,
    this.fieldOrder = 0,
    this.label,
    required this.child,
  }) : _options = options,
       _initialIndex = initialIndex;

  final List<Object> _options;

  /// Called with the value of each option chosen.
  final ValueChanged<String>? onChanged;

  /// The `name` it submits its value as with the enclosing [HtmlFormScope]; null
  /// submits nothing.
  final String? fieldName;

  /// The control's place among the form's, lowest first.
  final int fieldOrder;

  /// What a screen reader calls the menu.
  final String? label;

  /// The options, one given as a label alone submitting it.
  List<HtmlSelectOption> get options => _options is List<HtmlSelectOption>
      ? _options
      : [for (final o in _options) o is HtmlSelectOption ? o : HtmlSelectOption(label: o as String)];
  final int? _initialIndex;

  /// The option selected at first: the one given, else the first that is not
  /// disabled, as a browser picks it.
  int get initialIndex {
    if (_initialIndex != null) return _initialIndex;
    final first = options.indexWhere((o) => !o.disabled);
    return first < 0 ? 0 : first;
  }

  /// Trigger subtree, typically containing an [HtmlSelectValue].
  final Widget child;

  @override
  State<HtmlSelect> createState() => _HtmlSelectState();
}

class _HtmlSelectState extends State<HtmlSelect> {
  final LayerLink _link = LayerLink();
  late int _selectedIndex = widget.options.isEmpty ? 0 : widget.initialIndex.clamp(0, widget.options.length - 1);
  bool _changed = false;
  OverlayEntry? _entry;
  VoidCallback? _unregisterField;

  void Function({bool defer})? _hideRequest;

  static const _activateShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFormRegistration();
  }

  void _syncFormRegistration() {
    _unregisterField?.call();
    _unregisterField = registerFormField(context, this, widget.fieldName, widget.fieldOrder, () {
      final opts = widget.options;
      if (widget.fieldName == null || opts.isEmpty) return const [];
      return [MapEntry(widget.fieldName!, opts[_selectedIndex].value)];
    });
  }

  bool _sameOptions(HtmlSelect previous) {
    if (identical(widget._options, previous._options)) return true;
    final a = previous.options, b = widget.options;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(HtmlSelect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fieldName != widget.fieldName || oldWidget.fieldOrder != widget.fieldOrder) {
      _syncFormRegistration();
    }
    if (!_sameOptions(oldWidget) || oldWidget.initialIndex != widget.initialIndex) {
      _close(defer: true);
      final options = widget.options;
      final previous = oldWidget.options;
      final index = _changed && _selectedIndex < previous.length
          ? options.indexWhere((o) => !o.disabled && o.value == previous[_selectedIndex].value)
          : -1;
      _changed = index >= 0;
      _selectedIndex = _changed
          ? index
          : options.isEmpty
          ? 0
          : widget.initialIndex.clamp(0, options.length - 1);
    }
  }

  void _close({bool defer = false}) {
    _hideRequest?.call(defer: defer);
    _hideRequest = null;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }

  void _toggle() {
    if (widget.options.isEmpty) return;
    if (_entry != null || _hideRequest != null) {
      _close();
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    final minW = (box?.size.width ?? 140.0).clamp(150.0, 320.0);
    final screenW = MediaQuery.maybeSizeOf(context)?.width ?? 1000.0;
    final globalLeft = box?.localToGlobal(Offset.zero).dx ?? 0.0;
    final alignRight = globalLeft + minW > screenW - 12;
    Widget popup(BuildContext ctx) => _buildPopup(ctx, minW, alignRight: alignRight);
    _hideRequest = requestPopup(context, this, popup, () => _hideRequest = null);
    if (_hideRequest != null) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _entry = OverlayEntry(
      builder: (popupContext) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: _close),
          ),
          popup(popupContext),
        ],
      ),
    );
    overlay.insert(_entry!);
  }

  void _select(int index) {
    final options = widget.options;
    if (index < 0 || index >= options.length || options[index].disabled) return;
    setState(() {
      _selectedIndex = index;
      _changed = true;
    });
    _close();
    widget.onChanged?.call(options[index].value);
  }

  Widget _buildPopup(BuildContext popupContext, double minW, {bool alignRight = false}) {
    final isDark = _dark(context);
    final options = widget.options;
    final bg = isDark ? const Color(0xFF1F242D) : const Color(0xFFFFFFFF);
    final border = isDark ? const Color(0xFF3A4252) : const Color(0xFFD5DBE3);
    final fg = isDark ? const Color(0xFFF3F6FA) : const Color(0xFF14181F);
    final activeBg = isDark ? const Color(0xFF2B3445) : const Color(0xFFEFF6FC);
    final accent = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D6FB8);

    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: alignRight ? Alignment.bottomRight : Alignment.bottomLeft,
        followerAnchor: alignRight ? Alignment.topRight : Alignment.topLeft,
        offset: const Offset(0, 4),
        showWhenUnlinked: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: minW, maxWidth: 320, maxHeight: 260),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: border),
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 16, offset: Offset(0, 6))],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(9)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < options.length; i++)
                      _HtmlSelectOption(
                        label: options[i].label,
                        selected: i == _selectedIndex,
                        textColor: fg,
                        activeBg: activeBg,
                        accentColor: accent,
                        onTap: options[i].disabled ? null : () => _select(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _unregisterField?.call();
    _close(defer: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final label = options.isEmpty ? '' : options[_selectedIndex].label;
    var longest = label;
    for (final opt in options) {
      if (opt.label.length > longest.length) longest = opt.label;
    }
    return CompositedTransformTarget(
      link: _link,
      child: Semantics(
        button: true,
        label: widget.label,
        value: label,
        onTap: _toggle,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          shortcuts: _activateShortcuts,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _toggle();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: _HtmlSelectScope(
              selectedLabel: label,
              longestLabel: longest,
              changed: _changed || (widget._initialIndex == null && _selectedIndex != 0),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class _HtmlSelectOption extends StatefulWidget {
  const _HtmlSelectOption({
    required this.label,
    required this.selected,
    required this.textColor,
    required this.activeBg,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color textColor;
  final Color activeBg;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  State<_HtmlSelectOption> createState() => _HtmlSelectOptionState();
}

class _HtmlSelectOptionState extends State<_HtmlSelectOption> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: widget.onTap == null ? null : (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: (widget.selected || _hovered) ? widget.activeBg : const Color(0x00000000),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
                    color: widget.onTap == null
                        ? widget.textColor.withAlpha(120)
                        : widget.selected
                        ? widget.accentColor
                        : widget.textColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.selected) ...[
                const SizedBox(width: 10),
                CustomPaint(size: const Size(12, 12), painter: _HtmlCheckmarkPainter(widget.accentColor)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders the chosen option label inside an [HtmlSelect], keeping [restChild]
/// pixel-identical until the user selects a new option.
class HtmlSelectValue extends StatelessWidget {
  /// Creates an [HtmlSelectValue] displaying [restChild] until changed.
  const HtmlSelectValue({super.key, required this.restChild, this.style = const TextStyle(), this.showChevron = false});

  /// Initial label subtree shown before selection changes.
  final Widget restChild;

  /// Text style applied once the selected option changes.
  final TextStyle style;

  /// Whether to draw a trailing dropdown chevron. The label then keeps clear of
  /// it: one too long for the box is cut before the chevron, however far past
  /// its own box [restChild] paints.
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_HtmlSelectScope>();
    final ink = _ink(context, style.color);
    final labelStyle = style.copyWith(color: ink);
    Widget label;
    if (scope == null) {
      label = restChild;
    } else {
      final active = !scope.changed
          ? restChild
          : Text(scope.selectedLabel, style: labelStyle, softWrap: false, overflow: TextOverflow.clip);
      label = scope.longestLabel.isEmpty
          ? active
          : Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                ExcludeSemantics(
                  child: IgnorePointer(
                    child: Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: IntrinsicWidth(child: Text(scope.longestLabel, style: style, softWrap: false)),
                    ),
                  ),
                ),
                active,
              ],
            );
    }
    label = DefaultTextStyle.merge(
      style: TextStyle(color: ink),
      child: label,
    );
    if (!showChevron) return label;
    // The label keeps to its side of the row whatever it paints: a `nowrap`
    // line set in less than its width spills past its own box, over the 8px
    // and the chevron both.
    label = ClipRect(clipper: _ShortOfChevron(Directionality.of(context)), child: label);
    return Row(
      mainAxisSize: MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(child: label),
        const SizedBox(width: 8),
        CustomPaint(size: const Size(10, 6), painter: _HtmlSelectChevronPainter(ink)),
      ],
    );
  }
}

/// Cuts a label where the room for the chevron after it begins, and on no
/// other side: descenders and shadows show past the line box as they did.
class _ShortOfChevron extends CustomClipper<Rect> {
  const _ShortOfChevron(this.direction);

  final TextDirection direction;

  /// How far a last glyph may lean out of its own advance.
  static const _lean = 2.0;
  static const _far = 1e4;

  @override
  Rect getClip(Size size) => switch (direction) {
    TextDirection.ltr => Rect.fromLTRB(-_far, -_far, size.width + _lean, size.height + _far),
    TextDirection.rtl => Rect.fromLTRB(-_lean, -_far, size.width + _far, size.height + _far),
  };

  @override
  bool shouldReclip(_ShortOfChevron oldClipper) => oldClipper.direction != direction;
}

class _HtmlSelectChevronPainter extends CustomPainter {
  const _HtmlSelectChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(1, 1)
      ..lineTo(size.width / 2, size.height - 1)
      ..lineTo(size.width - 1, 1);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_HtmlSelectChevronPainter oldDelegate) => oldDelegate.color != color;
}

/// Semantic HTML checkbox (`<input type="checkbox">`).
class HtmlCheckbox extends StatelessWidget {
  /// Creates an [HtmlCheckbox] drawn [checked] or not, filling its box.
  const HtmlCheckbox({super.key, required this.checked, this.accentColor, this.label, this.enabled = true});

  /// Whether it is on.
  final bool checked;

  /// `accent-color`; null is a browser's own, light or dark.
  final Color? accentColor;

  /// What a screen reader calls it.
  final String? label;

  /// Whether a screen reader says it can be used.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? _accent(context);
    return Semantics(
      checked: checked,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: checked ? accent : _surface(context),
          border: Border.fromBorderSide(BorderSide(color: checked ? accent : _border(context))),
          borderRadius: const BorderRadius.all(Radius.circular(2.5)),
        ),
        child: checked
            ? SizedBox.expand(
                child: CustomPaint(
                  painter: _HtmlCheckmarkPainter(
                    accent.computeLuminance() > 0.35 ? const Color(0xFF10151D) : const Color(0xFFFFFFFF),
                  ),
                ),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

/// Semantic HTML radio button (`<input type="radio">`).
class HtmlRadio extends StatelessWidget {
  /// Creates an [HtmlRadio] drawn [selected] or not, filling its box.
  const HtmlRadio({super.key, required this.selected, this.accentColor, this.label, this.enabled = true});

  /// Whether it is the one chosen of its group.
  final bool selected;

  /// `accent-color`; null is a browser's own, light or dark.
  final Color? accentColor;

  /// What a screen reader calls it.
  final String? label;

  /// Whether a screen reader says it can be used.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? _accent(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _surface(context),
          border: Border.fromBorderSide(BorderSide(color: selected ? accent : _border(context))),
          shape: BoxShape.circle,
        ),
        child: selected
            ? Center(
                child: SizedBox(
                  width: 6,
                  height: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                ),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

/// Native calendar picker indicator (`::-webkit-calendar-picker-indicator`) for
/// temporal HTML inputs (`<input type="date|datetime-local|month|week">`).
class HtmlDatePickerIcon extends StatelessWidget {
  /// Creates an [HtmlDatePickerIcon] [size] wide and tall.
  const HtmlDatePickerIcon({super.key, this.color, this.size = 14});

  /// The ink it is drawn in, faded; null is the text around it.
  final Color? color;

  /// Its width and height.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 3),
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _HtmlDatePickerPainter(color: _ink(context, color))),
      ),
    );
  }
}

class _HtmlDatePickerPainter extends CustomPainter {
  const _HtmlDatePickerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 14.0;
    final tint = color.withValues(alpha: 0.54);
    final stroke = Paint()
      ..color = tint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25 * s;
    final fill = Paint()..color = tint;
    // Outer rounded calendar frame.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(1.1 * s, 2.6 * s, 11.8 * s, 10.6 * s), Radius.circular(1.4 * s)),
      stroke,
    );
    // Solid header bar.
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(1.1 * s, 2.3 * s, 11.8 * s, 3.0 * s),
        topLeft: Radius.circular(1.4 * s),
        topRight: Radius.circular(1.4 * s),
      ),
      fill,
    );
    // Two top binder tabs.
    canvas.drawRect(Rect.fromLTWH(3.2 * s, 0.7 * s, 1.5 * s, 2.0 * s), fill);
    canvas.drawRect(Rect.fromLTWH(9.3 * s, 0.7 * s, 1.5 * s, 2.0 * s), fill);
  }

  @override
  bool shouldRepaint(_HtmlDatePickerPainter oldDelegate) => oldDelegate.color != color;
}

enum _HtmlDateSlot { text, icon }

/// Overflow-safe layout for temporal HTML inputs pairing [child] with a
/// trailing [icon]. Shrinks [child] within bounded widths, shrink-wraps when
/// unbounded, supports intrinsic sizing and baselines, and hides [icon] when
/// the box is too narrow to fit it without overflowing.
class HtmlDateField extends StatelessWidget {
  /// Creates an [HtmlDateField] of [child] and its trailing [icon].
  const HtmlDateField({super.key, required this.child, required this.icon, this.color, this.expand = false});

  /// The date as written.
  final Widget child;

  /// The picker indicator, typically an [HtmlDatePickerIcon].
  final Widget icon;

  /// The ink of both; null is the text around them.
  final Color? color;

  /// Whether it is as wide as its room, the icon at its end.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: TextStyle(color: _ink(context, color)),
      child: _HtmlDateLayout(
        expand: expand,
        icon: icon,
        child: ClipRect(child: child),
      ),
    );
  }
}

class _HtmlDateLayout extends SlottedMultiChildRenderObjectWidget<_HtmlDateSlot, RenderBox> {
  const _HtmlDateLayout({required this.child, required this.icon, this.expand = false});

  final Widget child;
  final Widget icon;
  final bool expand;

  @override
  Iterable<_HtmlDateSlot> get slots => _HtmlDateSlot.values;

  @override
  Widget? childForSlot(_HtmlDateSlot slot) => switch (slot) {
    _HtmlDateSlot.text => child,
    _HtmlDateSlot.icon => icon,
  };

  @override
  _RenderHtmlDateField createRenderObject(BuildContext context) => _RenderHtmlDateField(expand: expand);

  @override
  void updateRenderObject(BuildContext context, _RenderHtmlDateField renderObject) {
    renderObject.expand = expand;
  }
}

class _RenderHtmlDateField extends RenderBox with SlottedContainerRenderObjectMixin<_HtmlDateSlot, RenderBox> {
  _RenderHtmlDateField({required bool expand}) : _expand = expand;

  bool _expand;
  bool get expand => _expand;
  set expand(bool value) {
    if (_expand == value) return;
    _expand = value;
    markNeedsLayout();
  }

  bool _showIcon = true;

  RenderBox? get _text => childForSlot(_HtmlDateSlot.text);
  RenderBox? get _icon => childForSlot(_HtmlDateSlot.icon);

  double get _gap => _expand ? 4.0 : 8.0;

  static double _max(double a, double b) => a > b ? a : b;
  static double _min(double a, double b) => a < b ? a : b;

  @override
  double computeMinIntrinsicWidth(double height) {
    final t = _text?.getMinIntrinsicWidth(height) ?? 0.0;
    final i = _icon?.getMinIntrinsicWidth(height) ?? 0.0;
    return t + (i > 0 ? _gap + i : 0.0);
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final t = _text?.getMaxIntrinsicWidth(height) ?? 0.0;
    final i = _icon?.getMaxIntrinsicWidth(height) ?? 0.0;
    return t + (i > 0 ? _gap + i : 0.0);
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final iW = _icon?.getMaxIntrinsicWidth(double.infinity) ?? 0.0;
    final tW = width.isFinite && iW > 0 && width >= iW + 4.0 ? _max(0.0, width - iW - _gap) : width;
    final tH = _text?.getMinIntrinsicHeight(tW) ?? 0.0;
    final iH = _icon?.getMinIntrinsicHeight(width) ?? 0.0;
    return _max(tH, iH);
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final iW = _icon?.getMaxIntrinsicWidth(double.infinity) ?? 0.0;
    final tW = width.isFinite && iW > 0 && width >= iW + 4.0 ? _max(0.0, width - iW - _gap) : width;
    final tH = _text?.getMaxIntrinsicHeight(tW) ?? 0.0;
    final iH = _icon?.getMaxIntrinsicHeight(width) ?? 0.0;
    return _max(tH, iH);
  }

  /// Whether an icon of [iconW] shows in [constraints], and what is left for
  /// the text beside it.
  ({bool shows, double gap, BoxConstraints text}) _split(BoxConstraints constraints, double iconW) {
    final bounded = constraints.hasBoundedWidth;
    final shows = _icon != null && (!bounded || constraints.maxWidth >= iconW + 4.0);
    final gap = !shows
        ? 0.0
        : bounded
        ? _min(_gap, _max(0.0, constraints.maxWidth - iconW))
        : _gap;
    final room = bounded ? _max(0.0, constraints.maxWidth - (shows ? iconW + gap : 0.0)) : double.infinity;
    return (shows: shows, gap: gap, text: BoxConstraints(maxWidth: room, maxHeight: constraints.maxHeight));
  }

  Size _sizeOf(BoxConstraints constraints, Size text, Size icon, {required bool shows, required double gap}) {
    final natural = text.width + (shows ? gap + icon.width : 0.0);
    return constraints.constrain(
      Size(
        _expand && constraints.hasBoundedWidth ? constraints.maxWidth : natural,
        _max(text.height, shows ? icon.height : 0.0),
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final icon = _icon?.getDryLayout(BoxConstraints(maxHeight: constraints.maxHeight)) ?? Size.zero;
    final split = _split(constraints, icon.width);
    final text = _text?.getDryLayout(split.text) ?? Size.zero;
    return _sizeOf(constraints, text, icon, shows: split.shows, gap: split.gap);
  }

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final text = _text;
    if (text == null) return null;
    final icon = _icon?.getDryLayout(BoxConstraints(maxHeight: constraints.maxHeight)) ?? Size.zero;
    final room = _split(constraints, icon.width).text;
    final b = dryBaselineOf(text, room, baseline);
    if (b == null) return null;
    return b + (getDryLayout(constraints).height - text.getDryLayout(room).height) / 2;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final text = _text;
    if (text == null) return null;
    final b = text.getDistanceToActualBaseline(baseline);
    if (b == null) return null;
    return b + (text.parentData! as BoxParentData).offset.dy;
  }

  @override
  void performLayout() {
    final text = _text;
    final icon = _icon;
    icon?.layout(BoxConstraints(maxHeight: constraints.maxHeight), parentUsesSize: true);
    final iconSize = icon?.size ?? Size.zero;
    final split = _split(constraints, iconSize.width);
    _showIcon = split.shows;
    text?.layout(split.text, parentUsesSize: true);
    final textSize = text?.size ?? Size.zero;
    size = _sizeOf(constraints, textSize, iconSize, shows: split.shows, gap: split.gap);
    if (text != null) {
      (text.parentData! as BoxParentData).offset = Offset(0, (size.height - textSize.height) / 2);
    }
    if (icon != null) {
      final x = _max(0.0, size.width - iconSize.width);
      (icon.parentData! as BoxParentData).offset = Offset(x, (size.height - iconSize.height) / 2);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final text = _text;
    if (text != null) {
      final td = text.parentData! as BoxParentData;
      context.paintChild(text, offset + td.offset);
    }
    final icon = _icon;
    if (_showIcon && icon != null) {
      final id = icon.parentData! as BoxParentData;
      context.paintChild(icon, offset + id.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final icon = _icon;
    if (_showIcon && icon != null) {
      final id = icon.parentData! as BoxParentData;
      if (result.addWithPaintOffset(
        offset: id.offset,
        position: position,
        hitTest: (res, transformed) => icon.hitTest(res, position: transformed),
      )) {
        return true;
      }
    }
    final text = _text;
    if (text != null) {
      final td = text.parentData! as BoxParentData;
      if (result.addWithPaintOffset(
        offset: td.offset,
        position: position,
        hitTest: (res, transformed) => text.hitTest(res, position: transformed),
      )) {
        return true;
      }
    }
    return false;
  }
}

class _HtmlCheckmarkPainter extends CustomPainter {
  const _HtmlCheckmarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final minDim = w < h ? w : h;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (minDim * 0.16).clamp(1.2, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(w * 0.22, h * 0.52)
      ..lineTo(w * 0.43, h * 0.73)
      ..lineTo(w * 0.78, h * 0.29);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_HtmlCheckmarkPainter oldDelegate) => oldDelegate.color != color;
}
