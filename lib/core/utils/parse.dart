/// Tolerant scalar parsing for backend JSON payloads.
///
/// Django REST serializers occasionally emit counts as floats or strings
/// (e.g. a Decimal or a str in a hand-rolled dict) — a hard `as int` cast
/// would then throw and the screen would show "could not reach the server"
/// even though the request succeeded. These helpers never throw.
library;

/// int from int/num/String — anything else (or null) becomes [fallback].
int asInt(dynamic v, {int fallback = 0}) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) {
    final parsed = int.tryParse(v.trim());
    if (parsed != null) return parsed;
    final asDouble = double.tryParse(v.trim());
    if (asDouble != null) return asDouble.round();
  }
  return fallback;
}

/// double from num/String — anything else (or null) becomes [fallback].
double asDouble(dynamic v, {double fallback = 0}) {
  if (v is num) return v.toDouble();
  if (v is String) {
    final parsed = double.tryParse(v.trim());
    if (parsed != null) return parsed;
  }
  return fallback;
}
