import 'package:flutter/widgets.dart';

/// Convenience getter for `prefers-color-scheme: dark` on [BuildContext].
extension DarkScheme on BuildContext {
  /// Whether the ambient platform brightness is [Brightness.dark].
  bool get isDark => MediaQuery.platformBrightnessOf(this) == Brightness.dark;
}

/// Convenience viewport width/height getters on [BuildContext].
extension ResponsiveContext on BuildContext {
  /// Current viewport width from `MediaQuery.sizeOf(this)`.
  double get w => MediaQuery.sizeOf(this).width;

  /// Current viewport height from `MediaQuery.sizeOf(this)`.
  double get h => MediaQuery.sizeOf(this).height;
}

/// Mobile-first breakpoint lookup on a viewport width.
extension ResponsiveWidth on double {
  /// Returns [base], overridden by the last entry in [at] whose key is `<= this`.
  T bp<T>(T base, Map<int, T> at) {
    var out = base;
    for (final MapEntry(:key, :value) in at.entries) {
      if (this >= key) out = value;
    }
    return out;
  }
}
