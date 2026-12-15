/// End-to-end tests of the in-app forgot-password flow (AuthService
/// `requestPasswordReset` → `verifyOtp` → `resetPassword`) against a
/// mock HTTP adapter serving the SAME markup the live backend renders
/// (verified live: otp-form posts a single `code` field, a wrong code
/// re-renders the verify page with a Django message, the reset page uses
/// Django's new_password1/new_password2 SetPasswordForm fields).
///   flutter test test/forgot_password_flow_test.dart
import 'dart:typed_data';

import 'package:derma_checker_bd/core/network/api_client.dart';
import 'package:derma_checker_bd/core/network/api_exception.dart';
import 'package:derma_checker_bd/services/auth_service.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _pageStart = '<!doctype html><html><head><title>DermaCheckerBD</title></head><body>';

String _pageWithCsrf(String token, String formInner) =>
    '$_pageStart<form method="post">'
    '<input type="hidden" name="csrfmiddlewaretoken" value="$token">'
    '$formInner</form></body></html>';

String _verifyPage(String token, {String? siteMessage}) =>
    _pageWithCsrf(token,
        '<form method="post" autocomplete="off" id="otp-form">'
        '<input name="code" inputmode="numeric" maxlength="6"></form>'
        '<form method="post" action="/accounts/resend-otp/" id="resend-form"></form>'
        '${siteMessage == null ? '' : '<div class="messages"><div class="alert alert-error" role="alert">$siteMessage</div></div>'}');

String _resetPage(String token) => _pageWithCsrf(
    token,
    '<form method="post" id="reset-form">'
    '<input name="new_password1" type="password">'
    '<input name="new_password2" type="password"></form>');

String _loginPage() =>
    '$_pageStart<form method="post" id="login-form">'
    '<input name="username"><input name="password"></form></body></html>';

/// Serves the flow pages. [failVerify] simulates a wrong OTP code (the
/// server re-renders the verify page with its error message);
/// [noCsrf] simulates a lost reset session; [throwNetwork] simulates
/// a connection failure.
class _FlowAdapter implements HttpClientAdapter {
  _FlowAdapter({this.failVerify = false, this.noCsrf = false});

  final bool failVerify;
  final bool noCsrf;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
      RequestOptions options,
      Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture,
    ) async {
    Future<ResponseBody> html(String body, {int status = 200}) async =>
        ResponseBody.fromString(
          body,
          status,
          headers: {
            Headers.contentTypeHeader: ['text/html; charset=utf-8'],
          },
        );

    final path = options.uri.path;
    switch (path) {
      case '/accounts/forgot-password/':
        if (options.method == 'GET') {
          return html(_pageWithCsrf(
              'tok-forgot', '<input name="email" type="email">'));
        }
        // POST → success redirect lands on the verify stage.
        return html(_verifyPage('tok-verify'));
      case '/accounts/verify-otp/':
        if (options.method == 'GET') {
          if (noCsrf) return html('$_pageStart<p>start over</p>');
          return html(_verifyPage('tok-verify'));
        }
        final code = (options.data as Map)['code']?.toString();
        if (failVerify || code != '123456') {
          // Server re-renders the verify page with its message (200).
          return html(_verifyPage('tok-verify',
              siteMessage: 'Invalid or expired code. 4 attempts left.'));
        }
        // Correct code → redirect lands on the reset stage.
        return html(_resetPage('tok-reset'));
      case '/accounts/resend-otp/':
        return html(_verifyPage('tok-verify'));
      case '/accounts/reset-password/':
        if (options.method == 'GET') {
          return html(_resetPage('tok-reset'));
        }
        return html(_loginPage());
      default:
        return html('$_pageStart<p>not found</p>', status: 404);
    }
  }
}

AuthService _service(_FlowAdapter adapter) {
  final svc = AuthService(ApiClient());
  svc.debugSetFlowAdapter(adapter);
  return svc;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('full 3-step flow: request → verify → reset succeeds', () async {
    final svc = _service(_FlowAdapter());

    await svc.requestPasswordReset('user@example.com');
    await svc.verifyOtp('user@example.com', '123456');
    await svc.resetPassword('NewPass123!', 'NewPass123!');
  });

  test('wrong OTP code surfaces the server message honestly', () async {
    final svc = _service(_FlowAdapter(failVerify: true));

    await svc.requestPasswordReset('user@example.com');
    await expectLater(
      svc.verifyOtp('user@example.com', '000000'),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 400)
          .having((e) => e.userMessage, 'userMessage',
              'Invalid or expired code. 4 attempts left.')),
    );
  });

  test('lost reset session (no CSRF) → clear start-again error', () async {
    final svc = _service(_FlowAdapter(noCsrf: true));

    await expectLater(
      svc.verifyOtp('user@example.com', '123456'),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 503)
          .having((e) => e.userMessage, 'userMessage',
              'Reset session expired. Start again.')),
    );
  });

  test('connection failure maps to a network ApiException (no crash)',
      () async {
    final svc = AuthService(ApiClient());
    svc.debugSetFlowAdapter(_ThrowingAdapter());

    await expectLater(
      svc.requestPasswordReset('user@example.com'),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 0)
          .having((e) => e.userMessage, 'userMessage',
              'No internet connection. Check your network and try again.')),
    );
  });
}

class _ThrowingAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
      RequestOptions options,
      Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture,
    ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'connection refused (simulated)',
    );
  }
}
