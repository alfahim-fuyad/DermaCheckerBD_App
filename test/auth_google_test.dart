/// End-to-end test of the in-app Google sign-in flow:
/// Google button → native platform sign-in (fake GoogleSignInPlatform
/// returning a mock ID token) → auth controller → AuthService exchange
/// (fake backend capturing the id_token) → navigation to Home.
/// Also verifies the honest in-app fallback when the native sign-in
/// fails (sign_in_failed path) — no browser hand-off, no crash.
///   flutter test test/auth_google_test.dart
import 'package:derma_checker_bd/core/network/api_client.dart';
import 'package:derma_checker_bd/models/user_models.dart';
import 'package:derma_checker_bd/providers/providers.dart';
import 'package:derma_checker_bd/screens/auth/login_screen.dart';
import 'package:derma_checker_bd/services/auth_service.dart';
import 'package:derma_checker_bd/widgets/dc_button.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// Fake native Google layer — behaves like a real device with a working
/// OAuth client: signIn returns a user with an ID token.
class _FakeGooglePlatform extends GoogleSignInPlatform {
  bool failSignIn = false;
  bool platformException = false;
  int signInCalls = 0;

  @override
  Future<void> initWithParams(SignInInitParameters params) async {}

  @override
  Future<GoogleSignInUserData?> signIn() async {
    signInCalls++;
    if (failSignIn) return null; // user closed the chooser
    if (platformException) {
      throw PlatformException(
          code: 'sign_in_failed',
          message: 'com.google.android.gms.common.api.ApiException: 10');
    }
    return GoogleSignInUserData(
      email: 'user@google-test.bd',
      id: 'google-id-1',
      displayName: 'Test User',
      idToken: 'mock-id-token',
    );
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<GoogleSignInTokenData> getTokens(
      {required String email, bool? shouldRecoverAuth}) async {
    // A real device returns the ID token minted for serverClientId here.
    return GoogleSignInTokenData(idToken: 'mock-id-token');
  }
}

/// Captures the ID token the app posts to the backend extension.
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(ApiClient());

  String? capturedIdToken;
  int calls = 0;

  @override
  Future<DCUser?> googleNativeSignIn(String idToken, {String? token}) async {
    calls++;
    capturedIdToken = idToken;
    return const DCUser(id: 7, username: 'googleuser');
  }
}

class _HomeProbe extends StatelessWidget {
  const _HomeProbe();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('HOME-REACHED')));
}

void main() {
  testWidgets(
      'google sign-in: button → native ID token → backend exchange → home',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final platform = _FakeGooglePlatform();
    GoogleSignInPlatform.instance = platform;
    addTearDown(() => GoogleSignInPlatform.instance =
        MethodChannelGoogleSignIn());

    final auth = _FakeAuthService();

    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/home', builder: (_, __) => const _HomeProbe()),
    ]);

    await tester.pumpWidget(ProviderScope(
      overrides: [authServiceProvider.overrideWithValue(auth)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(GoogleButton), findsOneWidget);
    await tester.tap(find.byType(GoogleButton));
    await tester.pumpAndSettle();

    // The complete native flow: ID token reached the auth service and the
    // app navigated home — all inside the app, no browser.
    expect(platform.signInCalls, 1);
    expect(auth.calls, 1);
    expect(auth.capturedIdToken, 'mock-id-token');
    expect(find.text('HOME-REACHED'), findsOneWidget);
  });

  testWidgets('google sign-in failure (sign_in_failed) shows honest in-app '
      'fallback and stays on the login screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final platform = _FakeGooglePlatform()..platformException = true;
    GoogleSignInPlatform.instance = platform;
    addTearDown(() => GoogleSignInPlatform.instance =
        MethodChannelGoogleSignIn());

    final auth = _FakeAuthService();

    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/home', builder: (_, __) => const _HomeProbe()),
    ]);

    await tester.pumpWidget(ProviderScope(
      overrides: [authServiceProvider.overrideWithValue(auth)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(GoogleButton));
    await tester.pumpAndSettle();

    // sign_in_failed must be explained in-app — never a silent redirect.
    expect(find.text('Google sign-in'), findsOneWidget);
    expect(find.textContaining('sign_in_failed'), findsOneWidget);
    expect(auth.calls, 0, reason: 'no token exchange when sign-in failed');
    expect(find.byType(LoginScreen), findsOneWidget,
        reason: 'user stays in the app');
    expect(find.text('HOME-REACHED'), findsNothing);
  });
}
