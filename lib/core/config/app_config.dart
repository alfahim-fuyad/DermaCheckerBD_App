/// Central, configurable app configuration.
///
/// Base URLs are injected at build time — they always default to the
/// production DermaCheckerBD backend so the app talks to the EXISTING backend
/// (never a rebuilt one):
///
/// flutter build apk --dart-define-from-file=.env
/// (or) flutter build apk --dart-define=DC_BASE_URL=https://dermacheckerbd.hostless.app
library;

class AppConfig {
  AppConfig._();

  /// Django backend (auth, predictions, tracker, chatbot, education,
  /// doctors, questionnaire — the documented `/api/` surface).
  static const String baseUrl = String.fromEnvironment(
    'DC_BASE_URL',
    defaultValue: 'https://dermacheckerbd.hostless.app',
  );

  /// Optional backend extension module (apps/mobile_ext) that exposes JSON
  /// endpoints for the website features the mobile API does not cover
  /// (multi-image compare, standalone reliability/quality check, lesion PDF).
  /// Defaults to the same host. See docs/BACKEND_EXTENSIONS.md.
  static const String extApiUrl = String.fromEnvironment(
    'DC_EXT_API_URL',
    defaultValue: '',
  );

  /// Full extension base (falls back to the Django host).
  static String get extBaseUrl =>
      extApiUrl.isEmpty ? baseUrl : extApiUrl;

  static const String appName = 'DermaCheckerBD';
  static const String supportEmail = 'dermacheckerbd.support@gmail.com';
  static const String maintainerEmail = 'md.alfahim.fuyad@gmail.com';

  /// Upload constraints enforced by the backend.
  static const int maxUploadBytes = 10 * 1024 * 1024;
  static const List<String> allowedImageTypes = [
    'image/jpeg',
    'image/png',
    'image/webp',
  ];

  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 120);
  static const Duration uploadTimeout = Duration(seconds: 120);
}
