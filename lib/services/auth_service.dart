/// Authentication service — the documented mobile API surface:
/// POST /api/auth/token/ (username OR email — the backend's
/// EmailOrUsernameModelBackend is tried first), POST /api/auth/signup/,
/// GET|PUT /api/auth/me/, POST /api/auth/logout/.
///
/// Plus the forgot-password (email OTP) flow driven through the existing
/// session-based HTML endpoints with a cookie jar — no backend change
/// required (see docs/BACKEND_EXTENSIONS.md for the JSON alternative).
library;

import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/network/session_store.dart';
import '../models/user_models.dart';

class AuthService {
  AuthService(this._client);

  final ApiClient _client;

  String get _base => _client.dio.options.baseUrl;

  /// Login with username OR email → DRF token.
  Future<String> login(String usernameOrEmail, String password) async {
    final data = await _client.post(
      '/api/auth/token/',
      data: {'username': usernameOrEmail, 'password': password},
    );
    final token = (data as Map)['token'] as String?;
    if (token == null || token.isEmpty) {
      throw ApiException(statusCode: 400, message: 'No token returned.');
    }
    await SessionStore.saveToken(token);
    await SessionStore.saveUsername(usernameOrEmail);
    _client.setAuthHeader(token);
    return token;
  }

  /// Sign up. Password is validated server-side (min 8, not all numeric…).
  /// NOTE: the backend signup has no email field — email can be added later
  /// via updateProfile (needed before the forgot-password flow works).
  Future<DCUser> signup({
    required String username,
    required String password,
    Map<String, dynamic>? profile,
  }) async {
    final data = await _client.post('/api/auth/signup/', data: {
      'username': username,
      'password': password,
      if (profile != null && profile.isNotEmpty) 'profile': profile,
    });
    final map = data as Map;
    final token = (map['token'] as String?) ?? '';
    if (token.isNotEmpty) {
      await SessionStore.saveToken(token);
      await SessionStore.saveUsername(username);
      _client.setAuthHeader(token);
    }
    return DCUser.fromJson(map['user']);
  }

  /// GET /api/auth/me/ → current user (validates a stored token).
  Future<DCUser> me({String? token}) async {
    final data = await _client.get('/api/auth/me/', token: token);
    return DCUser.fromJson(data);
  }

  /// PUT /api/auth/me/ — partial profile update
  /// (flat `email` / `name` / `profile` fields).
  Future<DCUser> updateProfile({
    String? email,
    String? name,
    Map<String, dynamic>? profile,
    required String token,
  }) async {
    final data = await _client.put(
      '/api/auth/me/',
      token: token,
      data: {
        if (email != null) 'email': email,
        if (name != null) 'name': name,
        if (profile != null) 'profile': profile,
      },
    );
    return DCUser.fromJson(data);
  }

  /// POST /api/auth/logout/ — revokes the DRF token server-side.
  Future<void> logout({required String token}) async {
    try {
      await _client.post('/api/auth/logout/', token: token);
    } finally {
      _client.setAuthHeader(null);
      await SessionStore.clear();
    }
  }

  // -------------------------------------------------- forgot-password (HTML)
  //
  // The 6-digit e-mail OTP flow is session + CSRF based on the website
  // (/accounts/forgot-password/ → verify-otp → reset-password). The app
  // drives it with a dedicated cookie-jar client. Responses are identical
  // for unknown emails (no account enumeration), like the website.

  Dio? _flowDio;

  Dio _flow() {
    if (_flowDio != null) return _flowDio!;
    final dio = Dio(BaseOptions(
      baseUrl: _base,
      followRedirects: true,
      validateStatus: (s) => s != null && s < 400,
      headers: {'Accept': 'text/html'},
    ));
    final jar = CookieJar();
    dio.interceptors.add(CookieManager(jar));
    _flowDio = dio;
    return dio;
  }

  static final RegExp _csrfInput = RegExp(
    'name=["\']csrfmiddlewaretoken["\'] value=["\']([^"\']+)["\']',
    multiLine: true,
  );
  static final RegExp _csrfCookie = RegExp(r'csrftoken=([^;]+)');

  Future<String?> _csrfFrom(Response<dynamic> resp, Dio dio) async {
    // Prefer the hidden input (fresh token bound to the form)…
    final html = resp.data?.toString() ?? '';
    final m = _csrfInput.firstMatch(html);
    if (m != null) return m.group(1);
    // …fall back to the csrftoken cookie.
    final setCookies = dio.options.headers['set-cookie'];
    final cookieHeader =
        (resp.headers.value('set-cookie') ?? setCookies?.toString() ?? '');
    final cm = _csrfCookie.firstMatch(cookieHeader);
    return cm?.group(1);
  }

  Map<String, String> _form(String csrf, Map<String, String> fields) => {
        'csrfmiddlewaretoken': csrf,
        ...fields,
      };

  /// Step 1: request the OTP e-mail. Throws [ApiException] with the message
  /// returned by the flow on failure.
  Future<void> requestPasswordReset(String email) async {
    final dio = _flow();
    final page = await dio.get('/accounts/forgot-password/');
    final csrf = await _csrfFrom(page, dio);
    if (csrf == null) {
      throw ApiException(statusCode: 503, message: 'Could not start the password reset flow (CSRF token missing).');
    }
    final resp = await dio.post(
      '/accounts/forgot-password/',
      data: _form(csrf, {'email': email}),
      options: Options(headers: {
        'X-CSRFToken': csrf,
        'Referer': '$_base/accounts/forgot-password/',
        'Content-Type': 'application/x-www-form-urlencoded',
      }),
    );
    final html = resp.data?.toString() ?? '';
    if (html.contains('verify-otp')) {
      return; // redirected to the verify stage
    }
    throw ApiException(statusCode: 400, message: 'Could not send the reset e-mail. Check the address and try again.');
  }

  /// Step 2: verify the 6-digit code (single-use, 5-minute TTL, 5 attempts).
  Future<void> verifyOtp(String email, String code) async {
    final dio = _flow();
    final page = await dio.get('/accounts/verify-otp/');
    final csrf = await _csrfFrom(page, dio);
    if (csrf == null) {
      throw ApiException(statusCode: 503, message: 'Reset session expired. Start again.');
    }
    final resp = await dio.post(
      '/accounts/verify-otp/',
      data: _form(csrf, {'code': code, 'email': email}),
      options: Options(headers: {
        'X-CSRFToken': csrf,
        'Referer': '$_base/accounts/verify-otp/',
        'Content-Type': 'application/x-www-form-urlencoded',
      }),
    );
    final html = resp.data?.toString() ?? '';
    if (html.contains('reset-password')) return;
    throw ApiException(statusCode: 400, message: 'Invalid or expired code. Check the 6-digit e-mail code and try again.');
  }

  /// Resend cooldown is 60s server-side (hourly caps apply).
  Future<void> resendOtp(String email) async {
    final dio = _flow();
    final page = await dio.get('/accounts/verify-otp/');
    final csrf = await _csrfFrom(page, dio);
    if (csrf == null) {
      throw ApiException(statusCode: 503, message: 'Reset session expired. Start again.');
    }
    final resp = await dio.post(
      '/accounts/resend-otp/',
      data: _form(csrf, {'email': email}),
      options: Options(headers: {
        'X-CSRFToken': csrf,
        'Referer': '$_base/accounts/verify-otp/',
        'Content-Type': 'application/x-www-form-urlencoded',
      }),
    );
    if (resp.statusCode != null && resp.statusCode! < 400) return;
    throw ApiException(statusCode: 400, message: 'Could not resend the code. Wait a minute and try again.');
  }

  /// Step 3: set the new password.
  Future<void> resetPassword(String newPassword, String confirmPassword) async {
    final dio = _flow();
    final page = await dio.get('/accounts/reset-password/');
    final csrf = await _csrfFrom(page, dio);
    if (csrf == null) {
      throw ApiException(statusCode: 503, message: 'Reset session expired. Start again.');
    }
    final resp = await dio.post(
      '/accounts/reset-password/',
      data: _form(csrf, {
        'new_password1': newPassword,
        'new_password2': confirmPassword,
      }),
      options: Options(headers: {
        'X-CSRFToken': csrf,
        'Referer': '$_base/accounts/reset-password/',
        'Content-Type': 'application/x-www-form-urlencoded',
      }),
    );
    final html = resp.data?.toString() ?? '';
    if (html.contains('login') || html.contains('sign in') || html.contains('Sign in')) {
      return;
    }
    throw ApiException(statusCode: 400, message: 'Could not set the new password. The password may be too short or too common.');
  }

  /// Opens the website's Google OAuth flow in the external browser.
  /// (django-allauth's Google sign-in is redirect/session based; the app
  /// hands off to the browser. A native token flow is available once the
  /// backend extension POST /api/auth/google/ is deployed.)
  Future<DCUser?> googleNativeSignIn(String idToken, {String? token}) async {
    try {
      final data = await _client.post(
        '/api/auth/google/',
        data: {'id_token': idToken},
        token: token,
        overrideBase: AppConfig.extBaseUrl,
      );
      final map = data as Map;
      final newToken = (map['token'] as String?) ?? '';
      if (newToken.isNotEmpty) {
        await SessionStore.saveToken(newToken);
        _client.setAuthHeader(newToken);
        if (map['user'] != null) return DCUser.fromJson(map['user']);
        return await me(token: newToken);
      }
      return null;
    } on ApiException catch (e) {
      if (e.isNotFound) {
        throw ApiException(
          statusCode: 501,
          code: 'google_not_enabled',
          message:
              'Native Google sign-in needs the backend token endpoint (POST /api/auth/google/) from the extension module. Use e-mail sign-in, or continue on the website.',
        );
      }
      rethrow;
    }
  }
}
