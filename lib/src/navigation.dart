import 'package:flutter/widgets.dart';

/// Host callback invoked when a link or action navigates to another route.
typedef RouteHandler = void Function(String route);

/// Provides an optional [onNavigate] handler to descendant links without
/// affecting layout or paint.
class RouteScope extends InheritedWidget {
  /// Creates a [RouteScope] carrying [onNavigate] for descendant widgets.
  const RouteScope({super.key, this.onNavigate, required super.child});

  /// Callback invoked by [RouteScope.go].
  final RouteHandler? onNavigate;

  /// Invokes the enclosing [RouteScope.onNavigate] callback for [route], if any.
  static void go(BuildContext context, String route) {
    context.getInheritedWidgetOfExactType<RouteScope>()?.onNavigate?.call(route);
  }

  @override
  bool updateShouldNotify(RouteScope oldWidget) => onNavigate != oldWidget.onNavigate;
}
