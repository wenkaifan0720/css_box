/// Where a line of text may break, by the characters either side: the tables
/// `InlineFlow`, `LineBox` and `FloatText` share.
library;

import 'package:flutter/foundation.dart' show internal;

/// Han, kana, hangul and the fullwidth forms, which a line may break beside
/// with no space between them (UAX #14 ID).
@internal
bool isCjk(int r) =>
    (r >= 0x4E00 && r <= 0x9FFF) ||
    (r >= 0x3400 && r <= 0x4DBF) ||
    (r >= 0x3040 && r <= 0x30FF) ||
    (r >= 0xAC00 && r <= 0xD7AF) ||
    (r >= 0xF900 && r <= 0xFAFF) ||
    (r >= 0xFF00 && r <= 0xFFEF);

/// [isCjk] with the CJK radicals and every block between them and the kana,
/// their brackets and full stops among them: what `FloatText` breaks beside,
/// which asks neither [noBreakBefore] nor [noBreakAfter].
@internal
bool isWideCjk(int c) =>
    (c >= 0x2E80 && c <= 0x9FFF) ||
    (c >= 0xAC00 && c <= 0xD7AF) ||
    (c >= 0xF900 && c <= 0xFAFF) ||
    (c >= 0xFF00 && c <= 0xFFEF);

/// A space or a tab, which a line breaks after and drops at its end.
@internal
bool isBreakSpace(int c) => c == 0x20 || c == 0x09;

/// Closing brackets, commas, full stops, the small kana and the other
/// glyphs a line may not begin with (UAX #14 CL, CP, EX, IS, NS).
@internal
bool noBreakBefore(int r) =>
    r == 0x29 ||
    r == 0x5D ||
    r == 0x7D ||
    r == 0x2C ||
    r == 0x2E ||
    r == 0x21 ||
    r == 0x3F ||
    r == 0x3A ||
    r == 0x3B ||
    r == 0x25 ||
    r == 0x3001 ||
    r == 0x3002 ||
    r == 0x3005 ||
    r == 0x3009 ||
    r == 0x300B ||
    r == 0x300D ||
    r == 0x300F ||
    r == 0x3011 ||
    r == 0x3015 ||
    r == 0x3017 ||
    r == 0x3019 ||
    r == 0x301B ||
    r == 0x301C ||
    r == 0x301E ||
    r == 0x301F ||
    r == 0x3041 ||
    r == 0x3043 ||
    r == 0x3045 ||
    r == 0x3047 ||
    r == 0x3049 ||
    r == 0x3063 ||
    r == 0x3083 ||
    r == 0x3085 ||
    r == 0x3087 ||
    r == 0x308E ||
    r == 0x3095 ||
    r == 0x3096 ||
    r == 0x309B ||
    r == 0x309C ||
    r == 0x309D ||
    r == 0x309E ||
    r == 0x30A1 ||
    r == 0x30A3 ||
    r == 0x30A5 ||
    r == 0x30A7 ||
    r == 0x30A9 ||
    r == 0x30C3 ||
    r == 0x30E3 ||
    r == 0x30E5 ||
    r == 0x30E7 ||
    r == 0x30EE ||
    r == 0x30F5 ||
    r == 0x30F6 ||
    r == 0x30FB ||
    r == 0x30FC ||
    r == 0x30FD ||
    r == 0x30FE ||
    r == 0xFF01 ||
    r == 0xFF05 ||
    r == 0xFF09 ||
    r == 0xFF0C ||
    r == 0xFF0E ||
    r == 0xFF1A ||
    r == 0xFF1B ||
    r == 0xFF1F ||
    r == 0xFF3D ||
    r == 0xFF5D ||
    r == 0xFF60 ||
    r == 0xFF61 ||
    r == 0xFF63 ||
    r == 0xFF64 ||
    r == 0xFF65 ||
    (r >= 0xFF67 && r <= 0xFF70) ||
    r == 0xFF9E ||
    r == 0xFF9F;

/// Opening brackets and quotes a line may not end with (UAX #14 OP).
@internal
bool noBreakAfter(int r) =>
    r == 0x28 ||
    r == 0x5B ||
    r == 0x7B ||
    r == 0x3008 ||
    r == 0x300A ||
    r == 0x300C ||
    r == 0x300E ||
    r == 0x3010 ||
    r == 0x3014 ||
    r == 0x3016 ||
    r == 0x3018 ||
    r == 0x301A ||
    r == 0x301D ||
    r == 0xFF08 ||
    r == 0xFF3B ||
    r == 0xFF5B ||
    r == 0xFF5F ||
    r == 0xFF62;
