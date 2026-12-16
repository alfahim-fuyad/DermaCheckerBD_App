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
import 'package:meta/meta.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/network/session_store.dart';
import '../models/user_models.dart';

class AuthService {
  AuthService(this._client);

  final ApiClient _client;

  String get _base => _client.dio.options.baseUrl;

  /// Test hook: swaps the underlying flow HTTP adapter so tests can
  /// simulate the website's HTML endpoints without a real server.
  @visibleForTesting
  void debugSetFlowAdapter(HttpClientAdapter adapter) {
    _flow().httpClientAdapter = adapter;
  }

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
  // drives it with a dedicated cookie-jar client — the e-mail itself is
  // sent by the Django backend (exactly the flow the website uses), so
  // the app never holds any SMTP credentials.
  //
  // Protocol verified live against the backend:
  //  - step 1 POST redirects to /accounts/verify-otp/ — the verify page
  //    NEVER contains the literal string "verify-otp", so success is
  //    detected from the post-redirect URL (resp.realUri) plus the
  //    otp-form markup,
  //  - verify-otp renders TWO forms: the OTP form (a single `code` field
  //    — the server knows the e-mail from the session) and the resend
  //    form (posts to /accounts/resend-otp/ with the CSRF token only),
  //  - a wrong/expired code re-renders the verify page with status 200
  //    and a Django flash message,
  //  - a correct code redirects to /accounts/reset-password/ (standard
  //    Django SetPasswordForm: new_password1 + new_password2) and a
  //    successful reset lands anywhere but the reset/verify stages.

  Dio? _flowDio;

  Dio _flow() {
    if (_flowDio != null) return _flowDio!;
    final dio = Dio(BaseOptions(
      baseUrl: _base,
      followRedirects: true,
      // Accept every status: each step inspects the code itself and maps
      // it to an honest ApiException instead of an uncaught DioException.
      validateStatus: (_) => true,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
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

  /// The verify-OTP stage page (post-redirect URL and/or its markup).
  static bool _isVerifyPage(String html, Uri url) =>
      url.path.contains('verify-otp') ||
      html.contains('id="otp-form"') ||
      html.contains('name="code"');

  /// The reset-password stage page.
  static bool _isResetPage(String html, Uri url) =>
      url.path.contains('reset-password') || html.contains('new_password');

  /// The step-1 e-mail request form (present = the server is still asking
  /// for the address, i.e. it did NOT accept the request).
  static final RegExp _emailField =
      RegExp('name=["\']email["\']', multiLine: true);

  /// The verify-OTP code input (present on the verify stage page).
  static final RegExp _codeField =
      RegExp('id=["\']otp-form["\']|name=["\']code["\']', multiLine: true);

  /// Extracts the site's Django flash/error message for honest UX.
  static String? _siteMessage(String html) {
    final m = RegExp(
      r'class="[^"]*(?:alert|message|error)[^"]*"[^>]*>\s*([^<]{4,240})<',
      caseSensitive: false,
    ).firstMatch(html);
    final text = m?.group(1)?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  ApiException _flowError(int status, String fallback, [String? html]) =>
      ApiException(
        statusCode: status <= 0 ? 502 : status,
        message: _siteMessage(html ?? '') ?? fallback,
      );

  /// Network-level failure (DNS, timeout, TLS) → typed ApiException; the
  /// screens only catch ApiException, so this must never be skipped.
  ApiException _networkError() => ApiException(
        statusCode: 0,
        code: 'network',
        message: 'No internet connection. Check your network and try again.',
      );

  /// Step 1: request the OTP e-mail. Throws [ApiException] with the message
  /// returned by the flow on failure.
  Future<void> requestPasswordReset(String email) async {
    final dio = _flow();
    try {
      final page = await dio.get('/accounts/forgot-password/');
      final csrf = await _csrfFrom(page, dio);
      if (csrf == null) {
        throw ApiException(
            statusCode: 503,
            message:
                'Could not start the password reset flow (CSRF token missing).');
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
      // Success = the e-mail request stage is BEHIND us: the redirect chain
      // landed on the verify-OTP / reset stage, OR the response page simply
      // no longer asks for the e-mail address. Only an HTTP error, or the
      // e-mail form being rendered again, counts as failure — the backend
      // e-mails the code the moment it accepts the POST, so whenever the
      // form is gone the OTP step must be shown.
      final status = resp.statusCode ?? 500;
      final verifyOrReset =
          _isVerifyPage(html, resp.realUri) || _isResetPage(html, resp.realUri);
      final stillAsksEmail = _emailField.hasMatch(html) && !verifyOrReset;
      if (status < 400 && (verifyOrReset || !stillAsksEmail)) {
        return;
      }
      throw _flowError(status < 400 ? 400 : status,
          'Could not send the reset e-mail. Check the address and try again.',
          html);
    } on DioException {
      throw _networkError();
    }
  }

  /// Step 2: verify the 6-digit code (single-use, 5-minute TTL, 5 attempts).
  /// The server binds the e-mail to the session — only `code` is posted,
  /// exactly like the website's own form.
  Future<void> verifyOtp(String email, String code) async {
    final dio = _flow();
    try {
      final page = await dio.get('/accounts/verify-otp/');
      final csrf = await _csrfFrom(page, dio);
      if (csrf == null) {
        throw ApiException(
            statusCode: 503, message: 'Reset session expired. Start again.');
      }
      final resp = await dio.post(
        '/accounts/verify-otp/',
        data: _form(csrf, {'code': code}),
        options: Options(headers: {
          'X-CSRFToken': csrf,
          'Referer': '$_base/accounts/verify-otp/',
          'Content-Type': 'application/x-www-form-urlencoded',
        }),
      );
      final html = resp.data?.toString() ?? '';
      // Success = the code entry stage is BEHIND us: the redirect chain
      // landed on the reset-password stage, OR the response page no longer
      // shows the 6-digit code input. Only an HTTP error, or the code form
      // being rendered again (wrong/expired code), counts as failure.
      final status = resp.statusCode ?? 500;
      final stillAsksCode =
          !_isResetPage(html, resp.realUri) && _codeField.hasMatch(html);
      if (status < 400 && !stillAsksCode) {
        return;
      }
      // A wrong/expired code re-renders the verify page with the server's
      // message (attempts left, expiry) — surface it honestly.
      throw _flowError(status == 200 ? 400 : status,
          'Invalid or expired code. Check the 6-digit e-mail code and try again.',
          html);
    } on DioException {
      throw _networkError();
    }
  }

  /// Resend cooldown is 60s server-side (hourly caps apply). The site's
  /// resend form posts the CSRF token only — the e-mail lives in the
  /// session. The [email] argument is kept for API stability.
  Future<void> resendOtp(String email) async {
    final dio = _flow();
    try {
      final page = await dio.get('/accounts/verify-otp/');
      final csrf = await _csrfFrom(page, dio);
      if (csrf == null) {
        throw ApiException(
            statusCode: 503, message: 'Reset session expired. Start again.');
      }
      final resp = await dio.post(
        '/accounts/resend-otp/',
        data: _form(csrf, {}),
        options: Options(headers: {
          'X-CSRFToken': csrf,
          'Referer': '$_base/accounts/verify-otp/',
          'Content-Type': 'application/x-www-form-urlencoded',
        }),
      );
      if ((resp.statusCode ?? 500) < 400) return;
      throw _flowError(resp.statusCode ?? 400,
          'Could not resend the code. Wait a minute and try again.',
          resp.data?.toString());
    } on DioException {
      throw _networkError();
    }
  }

  /// Step 3: set the new password (Django SetPasswordForm fields).
  Future<void> resetPassword(String newPassword, String confirmPassword) async {
    final dio = _flow();
    try {
      final page = await dio.get('/accounts/reset-password/');
      final pageHtml = page.data?.toString() ?? '';
      final csrf = await _csrfFrom(page, dio);
      // The reset page redirects back to forgot-password when the OTP was
      // never verified in this session.
      if (csrf == null || _isVerifyPage(pageHtml, page.realUri)) {
        throw ApiException(
            statusCode: 503, message: 'Reset session expired. Start again.');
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
      // Success = the reset stage is BEHIND us: the redirect chain left the
      // reset/verify stages (login page, home, …), or the page no longer
      // asks for the two password fields. A validation failure re-renders
      // the Django SetPasswordForm (new_password1/2) — that form, or an
      // HTTP error, is the only failure case.
      final status = resp.statusCode ?? 500;
      final stillAsksPasswords =
          html.contains('name="new_password1"');
      if (status < 400 && !stillAsksPasswords) {
        return;
      }
      throw _flowError(status == 200 ? 400 : status,
          'Could not set the new password. The password may be too short or too common.',
          html);
    } on DioException {
      throw _networkError();
    }
  }

  /// Native Google sign-in — exchanges the Google-issued ID token for the
  /// app's usual DRF token, entirely in-app (no browser hand-off).
  ///
  /// The endpoint lives in the optional backend extension module
  /// (`mobile_ext`, POST /api/ext/auth/google/): it verifies the ID token
  /// against Google, finds-or-creates the SAME account the website's
  /// Google OAuth uses (identity = e-mail) and returns a DRF token.
  Future<DCUser?> googleNativeSignIn(String idToken, {String? token}) async {
    try {
      final data = await _client.post(
        '/api/ext/auth/google/',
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
          // Friendly wording — no endpoint/module details for the user.
          message:
              'Google sign-in is not available right now. Please use e-mail sign-in, or continue on the website — Google sign-in works there.',
        );
      }
      rethrow;
    }
  }
}
