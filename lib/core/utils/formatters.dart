/// Small formatting helpers shared across screens.
library;

import 'package:intl/intl.dart';

import '../constants/app_constants.dart';
import '../../models/prediction_models.dart';

class Fmt {
  Fmt._();

  /// Confidence 0..1 → "87.23%" (backend confidence_percent rounding).
  static String confidencePct(double confidence) {
    final pct = (confidence * 100).toStringAsFixed(
      (confidence * 100) == (confidence * 100).roundToDouble() ? 0 : 2,
    );
    return '$pct%';
  }

  static String pct(double value) => '${value.toStringAsFixed(1)}%';

  /// "2026-12-13T09:30:00.000000Z" → "13 Dec 2026, 09:30".
  static String dateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('d MMM yyyy, HH:mm').format(dt);
  }

  /// Short "13 Dec 2026".
  static String date(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
      final dt = DateTime.tryParse(iso);
      if (dt != null) return DateFormat('d MMM yyyy').format(dt);
    }
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('d MMM yyyy').format(dt);
  }

  /// "Member since March 2026".
  static String monthYear(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('MMMM y').format(dt);
  }

  /// ISO date for input fields (YYYY-MM-DD).
  static String isoDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  /// Distance meters → "1.2 km" / "350 m".
  static String distance(num? meters) {
    if (meters == null) return '';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  /// Bytes → "3.2 MB".
  static String bytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// "2 hours ago"-style relative time for dashboard activity rows.
  static String timeAgo(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return date(iso);
  }
}

/// Absolutize backend media URLs: the API returns `/media/...` in dev and
/// full https Cloudinary URLs in production.
String absolutizeUrl(String url, String base) {
  if (url.isEmpty) return url;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  if (url.startsWith('/')) return '$base$url';
  return '$base/$url';
}

/// Probabilities sorted desc (ties keep canonical class order).
/// Shared by the prediction result screen and the guest PDF report.
const List<String> kClassOrder = [
  'akiec',
  'bcc',
  'bkl',
  'df',
  'mel',
  'nv',
  'vasc',
];

List<MapEntry<String, double>> kOrderedProbabilities(PredictionRecord r) {
  final entries = <MapEntry<String, double>>[];
  for (final c in kClassOrder) {
    entries.add(MapEntry(c, r.probabilities[c] ?? 0));
  }
  entries.sort((a, b) => b.value.compareTo(a.value));
  return entries;
}

/// Password strength validation mirroring Django's AUTH_PASSWORD_VALIDATORS
/// (min 8 chars; the app mirrors the most common client-side checks).
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Password is required.';
  if (value.length < 8) {
    return 'This password is too short. It must contain at least 8 characters.';
  }
  if (RegExp(r'^\d+$').hasMatch(value)) {
    return 'Your password can\'t be entirely numeric.';
  }
  return null;
}

String? validateRequired(String? value, [String field = 'This field']) {
  if (value == null || value.trim().isEmpty) return '$field is required.';
  return null;
}
