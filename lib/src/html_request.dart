/// Typed navigation, download and form-submission requests: what activating
/// an `<a href>` or submitting a `<form>` of a converted page asks its host
/// for.
library;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

/// The kind of HTML request triggered by activating a link or submitting a form.
enum HtmlRequestKind {
  /// A link followed.
  link,

  /// A form submitted.
  form,

  /// A link with a `download` attribute.
  download,
}

/// Optional host callback receiving typed navigation, download, or form requests.
typedef HtmlRequestHandler = void Function(HtmlRequest request);

/// A typed HTML navigation, download, or form-submission request (HTML §§4.6, 4.10).
///
/// Equality compares every request attribute so links to the same URI with
/// different targets, referrer policies, download names, or form entries are
/// distinct requests.
@immutable
class HtmlRequest {
  /// A request of any [kind], as [HtmlRequest.link] and [HtmlRequest.form] make them.
  const HtmlRequest({
    required this.uri,
    this.kind = HtmlRequestKind.link,
    this.target,
    this.referrerPolicy,
    this.download,
    this.rel,
    this.method,
    this.enctype,
    this.fields = const <String, String>{},
    List<MapEntry<String, String>>? entries,
  }) : _entries = entries;

  /// A link to [uri]: a [HtmlRequestKind.download] where [download] is given.
  const HtmlRequest.link({required this.uri, this.target, this.referrerPolicy, this.download, this.rel})
    : kind = download != null ? HtmlRequestKind.download : HtmlRequestKind.link,
      method = null,
      enctype = null,
      fields = const <String, String>{},
      _entries = null;

  /// A form submitted to [uri]. [entries] are its fields in order where a name
  /// repeats; else they are read off [fields].
  const HtmlRequest.form({
    required this.uri,
    this.method = 'GET',
    this.target,
    this.referrerPolicy,
    this.enctype,
    this.fields = const <String, String>{},
    List<MapEntry<String, String>>? entries,
  }) : kind = HtmlRequestKind.form,
       download = null,
       rel = null,
       _entries = entries;

  /// Target address from `href` or `action` / `formaction`.
  final String uri;

  /// Whether this request is a link navigation, download, or form submission.
  final HtmlRequestKind kind;

  /// Target browsing context (`_blank`, `_self`, named frame), if authored.
  final String? target;

  /// Authored `referrerpolicy`, if present.
  final String? referrerPolicy;

  /// Authored `download` file name (`''` for default name), if present.
  final String? download;

  /// Authored link relationship (`rel`), if present.
  final String? rel;

  /// HTTP form submission method (`GET` or `POST`), for form requests.
  final String? method;

  /// Form encoding type (`application/x-www-form-urlencoded`, etc.), if authored.
  final String? enctype;

  /// Submitted form field name/value pairs (last value wins per name), for form requests.
  final Map<String, String> fields;

  final List<MapEntry<String, String>>? _entries;

  /// Ordered submitted form entries, preserving repeated field names (HTML §4.10.21).
  List<MapEntry<String, String>> get entries => _entries ?? [for (final e in fields.entries) e];

  /// Whether this is an in-page fragment link (`#section-id`).
  bool get isFragment => kind == HtmlRequestKind.link && uri.startsWith('#') && uri.length > 1;

  /// The fragment identifier without the leading `#`, or null.
  String? get fragment => isFragment ? uri.substring(1) : null;

  bool get _hasMultiEntries => _entries != null && _entries.length != fields.length;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HtmlRequest) return false;
    if (other.uri != uri ||
        other.kind != kind ||
        other.target != target ||
        other.referrerPolicy != referrerPolicy ||
        other.download != download ||
        other.rel != rel ||
        other.method != method ||
        other.enctype != enctype ||
        other.fields.length != fields.length) {
      return false;
    }
    for (final entry in fields.entries) {
      if (!other.fields.containsKey(entry.key) || other.fields[entry.key] != entry.value) {
        return false;
      }
    }
    if (_hasMultiEntries || other._hasMultiEntries) {
      final a = entries, b = other.entries;
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i].key != b[i].key || a[i].value != b[i].value) return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    uri,
    kind,
    target,
    referrerPolicy,
    download,
    rel,
    method,
    enctype,
    Object.hashAllUnordered([for (final e in fields.entries) Object.hash(e.key, e.value)]),
    _hasMultiEntries ? Object.hashAll([for (final e in entries) Object.hash(e.key, e.value)]) : 0,
  );

  @override
  String toString() =>
      'HtmlRequest(${kind.name}, uri: $uri'
      '${target == null ? '' : ', target: $target'}'
      '${download == null ? '' : ', download: $download'}'
      '${method == null ? '' : ', method: $method'}'
      '${fields.isEmpty ? '' : ', fields: $fields'})';
}

/// Provides the optional [onRequest] handler and in-page `#fragment` anchor
/// registry to a converted screen subtree without affecting layout or paint.
class HtmlRequestScope extends StatefulWidget {
  /// Creates an [HtmlRequestScope] handing the requests of [child] to [onRequest].
  const HtmlRequestScope({super.key, this.onRequest, this.hasDarkStyles, required this.child});

  /// Called with each request but an in-page `#fragment` one that finds its
  /// target. Null leaves every other link inert.
  final HtmlRequestHandler? onRequest;

  /// Whether the page is drawn dark when the platform is (it has `@media
  /// (prefers-color-scheme: dark)` styles). False keeps the form controls in it
  /// light on a dark phone, as the page round them is. A dark `Theme` draws
  /// them dark either way. Null is as the scope outside says, and true in
  /// none.
  final bool? hasDarkStyles;

  /// The converted screen.
  final Widget child;

  /// Dispatches [request]: in-page `#fragment` links update [fragmentOf] for
  /// `:target` selectors and scroll internally to the matching [HtmlAnchorTarget];
  /// all other requests invoke the enclosing [onRequest] handler when supplied.
  static void dispatch(BuildContext context, HtmlRequest request) {
    final data = context.getInheritedWidgetOfExactType<_HtmlRequestData>();
    if (data == null) return;
    final frag = request.fragment;
    if (frag != null) {
      data.activeFragment.value = frag;
      final target = data.anchors[frag];
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: 0.0,
        );
        return;
      }
      if (data.onRequest == null) return;
    }
    data.onRequest?.call(request);
  }

  /// Active `#fragment` identifier for CSS `:target` matching, subscribing the
  /// caller to fragment changes via an [InheritedNotifier].
  static String? fragmentOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HtmlFragmentScope>()?.notifier?.value;

  @override
  State<HtmlRequestScope> createState() => _HtmlRequestScopeState();
}

class _HtmlRequestScopeState extends State<HtmlRequestScope> {
  final Map<String, BuildContext> _anchors = <String, BuildContext>{};
  final ValueNotifier<String?> _activeFragment = ValueNotifier<String?>(null);
  DateTime? _lastKeyDown;
  Object? _popupOwner;
  WidgetBuilder? _popupBuilder;
  VoidCallback? _onPopupDismiss;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  bool _onHardwareKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      _lastKeyDown = DateTime.now();
      if (event.logicalKey == LogicalKeyboardKey.escape && _popupBuilder != null) {
        _dismissPopup();
        return true;
      }
    }
    return false;
  }

  bool _isOffscreen(Rect r) => r.top < 0 || r.left < 0 || r.right <= 0 || r.bottom <= 0;

  void _onFocusChange() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || primary is FocusScopeNode) {
      return;
    }
    final recentKey = _lastKeyDown != null && DateTime.now().difference(_lastKeyDown!).inMilliseconds < 250;
    if (!recentKey && _isOffscreen(primary.rect)) {
      primary.unfocus();
    }
  }

  void _showPopup(Object owner, WidgetBuilder builder, VoidCallback onDismiss) {
    if (_popupOwner != null && !identical(_popupOwner, owner)) {
      _onPopupDismiss?.call();
    }
    setState(() {
      _popupOwner = owner;
      _popupBuilder = builder;
      _onPopupDismiss = onDismiss;
    });
  }

  void _hidePopup(Object owner, {bool defer = false}) {
    if (!identical(_popupOwner, owner)) {
      return;
    }
    _popupOwner = null;
    _popupBuilder = null;
    _onPopupDismiss = null;
    if (!mounted) {
      return;
    }
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _dismissPopup() {
    final cb = _onPopupDismiss;
    setState(() {
      _popupOwner = null;
      _popupBuilder = null;
      _onPopupDismiss = null;
    });
    cb?.call();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _activeFragment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = _HtmlRequestData(
      onRequest: widget.onRequest,
      anchors: _anchors,
      activeFragment: _activeFragment,
      showPopup: _showPopup,
      hidePopup: _hidePopup,
      child: _HtmlFragmentScope(notifier: _activeFragment, child: widget.child),
    );
    final page = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _lastKeyDown = null;
        final primary = FocusManager.instance.primaryFocus;
        if (primary != null &&
            primary is! FocusScopeNode &&
            _isOffscreen(primary.rect) &&
            !primary.rect.contains(event.position)) {
          primary.unfocus();
        }
      },
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          content,
          if (_popupBuilder != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _dismissPopup,
                child: const SizedBox.expand(),
              ),
            ),
          if (_popupBuilder != null) _popupBuilder!(context),
        ],
      ),
    );
    return ControlScheme.maybe(widget.hasDarkStyles, page);
  }
}

class _HtmlFragmentScope extends InheritedNotifier<ValueNotifier<String?>> {
  const _HtmlFragmentScope({required super.notifier, required super.child});
}

class _HtmlRequestData extends InheritedWidget {
  const _HtmlRequestData({
    required this.onRequest,
    required this.anchors,
    required this.activeFragment,
    required this.showPopup,
    required this.hidePopup,
    required super.child,
  });

  final HtmlRequestHandler? onRequest;
  final Map<String, BuildContext> anchors;
  final ValueNotifier<String?> activeFragment;
  final void Function(Object owner, WidgetBuilder builder, VoidCallback onDismiss) showPopup;
  final void Function(Object owner, {bool defer}) hidePopup;

  @override
  bool updateShouldNotify(_HtmlRequestData oldWidget) => oldWidget.onRequest != onRequest;
}

/// Zero-layout registration marker for an element `id` targeted by an in-page
/// `#fragment` link.
class HtmlAnchorTarget extends StatefulWidget {
  /// Registers [child] as what `#id` scrolls to.
  const HtmlAnchorTarget({super.key, required this.id, required this.child});

  /// The element's `id`, without the `#`.
  final String id;

  /// The element.
  final Widget child;

  @override
  State<HtmlAnchorTarget> createState() => _HtmlAnchorTargetState();
}

class _HtmlAnchorTargetState extends State<HtmlAnchorTarget> {
  Map<String, BuildContext>? _anchors;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.dependOnInheritedWidgetOfExactType<_HtmlRequestData>()?.anchors;
    if (!identical(_anchors, next)) {
      _unregister();
      _anchors = next;
      _anchors?[widget.id] = context;
    }
  }

  void _unregister() {
    if (_anchors?[widget.id] == context) {
      _anchors?.remove(widget.id);
    }
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _HtmlFormRegistration {
  const _HtmlFormRegistration({required this.name, required this.order, required this.read});

  final String name;
  final int order;
  final List<MapEntry<String, String>> Function() read;
}

class _HtmlFormData extends InheritedWidget {
  const _HtmlFormData({required this.state, required super.child});

  final _HtmlFormScopeState state;

  @override
  bool updateShouldNotify(_HtmlFormData oldWidget) => !identical(oldWidget.state, state);
}

/// Collects live form-control values in document order when a nested submit
/// control activates (HTML §4.10.21). Zero visual or layout impact.
class HtmlFormScope extends StatefulWidget {
  /// Creates an [HtmlFormScope] collecting the named controls in [child].
  const HtmlFormScope({super.key, required this.child});

  /// The form's content.
  final Widget child;

  /// [base] with the live values of the enclosing form in the place of the
  /// authored ones of the same names; [base] itself outside a form.
  static HtmlRequest resolveRequest(BuildContext context, HtmlRequest base) {
    final data = context.getInheritedWidgetOfExactType<_HtmlFormData>();
    if (data == null) return base;
    return data.state.buildRequest(base);
  }

  @override
  State<HtmlFormScope> createState() => _HtmlFormScopeState();
}

class _HtmlFormScopeState extends State<HtmlFormScope> {
  final Map<Object, _HtmlFormRegistration> _fields = <Object, _HtmlFormRegistration>{};

  VoidCallback register(Object owner, String name, int order, List<MapEntry<String, String>> Function() read) {
    final reg = _HtmlFormRegistration(name: name, order: order, read: read);
    _fields[owner] = reg;
    return () {
      if (identical(_fields[owner], reg)) _fields.remove(owner);
    };
  }

  HtmlRequest buildRequest(HtmlRequest base) {
    if (_fields.isEmpty) return base;
    final regs = _fields.values.toList()..sort((a, b) => a.order.compareTo(b.order));
    final liveNames = <String>{for (final r in regs) r.name};
    final outEntries = <MapEntry<String, String>>[];
    for (final r in regs) {
      outEntries.addAll(r.read());
    }
    for (final e in base.entries) {
      if (!liveNames.contains(e.key)) outEntries.add(e);
    }
    final outFields = <String, String>{for (final e in outEntries) e.key: e.value};
    return HtmlRequest.form(
      uri: base.uri,
      method: base.method ?? 'GET',
      target: base.target,
      referrerPolicy: base.referrerPolicy,
      enctype: base.enctype,
      fields: outFields,
      entries: outEntries,
    );
  }

  @override
  Widget build(BuildContext context) => _HtmlFormData(state: this, child: widget.child);
}

/// Registers a non-text form control (e.g. checkbox or radio) with its
/// enclosing [HtmlFormScope] so live checked/unchecked state and repeated names
/// are collected in form order at submit time.
class HtmlFormField extends StatefulWidget {
  /// Submits [name] as [value] with the enclosing form while [active].
  const HtmlFormField({
    super.key,
    required this.name,
    required this.value,
    this.order = 0,
    this.active = true,
    required this.child,
  });

  /// The control's `name`.
  final String name;

  /// What it submits.
  final String value;

  /// The control's place among the form's, lowest first.
  final int order;

  /// Whether it is submitted: a checkbox or radio button that is on.
  final bool active;

  /// The control as drawn.
  final Widget child;

  @override
  State<HtmlFormField> createState() => _HtmlFormFieldState();
}

class _HtmlFormFieldState extends State<HtmlFormField> {
  VoidCallback? _unregister;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HtmlFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name || oldWidget.order != widget.order) {
      _sync();
    }
  }

  void _sync() {
    _unregister?.call();
    final scope = context.getInheritedWidgetOfExactType<_HtmlFormData>()?.state;
    _unregister = scope?.register(
      this,
      widget.name,
      widget.order,
      () => widget.active ? [MapEntry(widget.name, widget.value)] : const [],
    );
  }

  @override
  void dispose() {
    _unregister?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Focusable, semantically announced HTML link or form-submit control.
///
/// Works with or without an enclosing [HtmlRequestScope.onRequest] handler:
/// always focusable and announced as a link/button, and inert when no handler
/// is supplied (except in-page `#fragment` links, which scroll internally).
class HtmlLink extends StatelessWidget {
  /// Creates an [HtmlLink] dispatching [request] when [child] is activated.
  const HtmlLink({super.key, required this.request, required this.child, this.label, this.onTap});

  /// What activating it asks for. A form's is resolved against the enclosing
  /// [HtmlFormScope] first.
  final HtmlRequest request;

  /// What a screen reader says in the place of the text of [child].
  final String? label;

  /// Called before the request is dispatched.
  final VoidCallback? onTap;

  /// The link as drawn.
  final Widget child;

  static const _linkShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
  };

  static const _submitShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  @override
  Widget build(BuildContext context) {
    final isForm = request.kind == HtmlRequestKind.form;
    void activate() {
      onTap?.call();
      final effective = isForm ? HtmlFormScope.resolveRequest(context, request) : request;
      HtmlRequestScope.dispatch(context, effective);
    }

    return Semantics(
      link: !isForm,
      button: isForm,
      label: label,
      excludeSemantics: label != null,
      onTap: activate,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        shortcuts: isForm ? _submitShortcuts : _linkShortcuts,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              activate();
              return null;
            },
          ),
        },
        child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: activate, child: child),
      ),
    );
  }
}

/// Shows [popup] over the enclosing [HtmlRequestScope]'s page for [owner], and
/// calls [dismiss] when a press outside it or Escape puts it away. Answers
/// what hides it, or null with no scope to show it in.
@internal
void Function({bool defer})? requestPopup(
  BuildContext context,
  Object owner,
  WidgetBuilder popup,
  VoidCallback dismiss,
) {
  final scope = context.getInheritedWidgetOfExactType<_HtmlRequestData>();
  if (scope == null) return null;
  scope.showPopup(owner, popup, dismiss);
  return ({bool defer = false}) => scope.hidePopup(owner, defer: defer);
}

/// Has the enclosing [HtmlFormScope] submit what [read] answers as the control
/// [name] of [owner], in its [order]. Answers what takes it out again, or null
/// for a control with no name or in no form.
@internal
VoidCallback? registerFormField(
  BuildContext context,
  Object owner,
  String? name,
  int order,
  List<MapEntry<String, String>> Function() read,
) {
  if (name == null || name.isEmpty) return null;
  final scope = context.getInheritedWidgetOfExactType<_HtmlFormData>()?.state;
  return scope?.register(owner, name, order, read);
}

/// Whether the page round a form control has dark styles of its own
/// ([HtmlRequestScope.hasDarkStyles]); it has where nothing says.
@internal
class ControlScheme extends InheritedWidget {
  const ControlScheme({super.key, required this.hasDarkStyles, required super.child});

  final bool hasDarkStyles;

  /// [child] in the scheme stated; null leaves it in the one outside.
  static Widget maybe(bool? hasDarkStyles, Widget child) =>
      hasDarkStyles == null ? child : ControlScheme(hasDarkStyles: hasDarkStyles, child: child);

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ControlScheme>()?.hasDarkStyles ?? true;

  @override
  bool updateShouldNotify(ControlScheme oldWidget) => oldWidget.hasDarkStyles != hasDarkStyles;
}
