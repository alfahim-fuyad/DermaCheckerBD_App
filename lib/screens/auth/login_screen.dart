/// Login — the .auth-card from the website: badge, title, Google button,
/// divider, username-or-email + password (eye toggle), primary sign in,
/// forgot link, create-account link. Real /api/auth/token/ integration.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_inputs.dart';
import '../home/home_shell.dart';
import 'auth_card.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String? _error;

  /// Shared GoogleSignIn instance. The server (web) client ID is injected
  /// at build time (`--dart-define=DC_GOOGLE_WEB_CLIENT_ID=…`); the Android
  /// SDK only returns an idToken the backend can verify when it is set.
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: const String.fromEnvironment('DC_GOOGLE_WEB_CLIENT_ID'),
  );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .login(_username.text.trim(), _password.text);
      if (mounted) context.go(Routes.home);
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _google() async {
    setState(() => _error = null);
    try {
      // Clear any stale account selection first — a cancelled previous
      // attempt otherwise surfaces as sign_in_failed on the next try.
      await _googleSignIn.signOut();
      // Native Google sign-in → backend token exchange (extension endpoint).
      final google = await _googleSignIn.signIn();
      if (google == null) return; // user closed the account chooser
      final auth = await google.authentication;
      final idToken = auth.idToken;
      if (idToken == null) {
        // No server client ID configured for this build → the Android SDK
        // does not return an idToken; explain the website fallback instead.
        _showGoogleFallback(
          'Google sign-in is not configured in this build (missing web client ID).',
        );
        return;
      }
      await ref.read(authProvider.notifier).signInWithGoogleIdToken(idToken);
      if (mounted) context.go(Routes.home);
    } on ApiException catch (e) {
      if (mounted) {
        // Honest fallback: the website's Google OAuth works in the browser.
        _showGoogleFallback(e.userMessage);
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'sign_in_cancelled') return; // user backed out — silent
      if (e.code == 'network_error') {
        setState(() => _error =
            'No network connection. Check your internet and try again.');
        return;
      }
      // e.g. sign_in_failed / DEVELOPER_ERROR (code 10) → OAuth client
      // missing or mismatched SHA-1 for this build.
      _showGoogleFallback(
        'Google sign-in could not start (${e.code}). This build may be '
        'missing the Google OAuth client configuration.',
      );
    } catch (_) {
      if (mounted) {
        _showGoogleFallback('Google sign-in failed unexpectedly.');
      }
    }
  }

  void _showGoogleFallback(String reason) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: DcColors.secondarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.travel_explore_rounded,
                      color: DcColors.secondary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text('Google sign-in', style: DcType.h4())),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$reason\n\nYou can still use Google sign-in on the website — '
              'it opens in your browser and completes there. E-mail sign-in '
              'also works in the app.',
              style: DcType.small(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DcButton.primary(
                    label: 'Open website',
                    icon: Icons.open_in_new_rounded,
                    onPressed: () async {
                      final url = Uri.parse(
                          '${AppConfig.baseUrl}/oauth/google/login/');
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DcButton.outline(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DcColors.bgSoft,
      body: SafeArea(
        child: Column(
          children: [
            // Explicit back affordance (auth screens are entered with `go`,
            // so there is no gesture-back stack) — leaves to Home, where
            // Guest Mode browsing stays available.
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: AuthBackButton(),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  child: AuthCard(
                    badge: 'Welcome back',
                    badgeIcon: Icons.login_rounded,
                    title: 'Sign in',
                    subtitle:
                        'Access your saved prediction history and lesion tracker.',
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GoogleButton(onPressed: _loading ? null : _google),
                          const SizedBox(height: 14),
                          const OrDivider(),
                          const SizedBox(height: 14),
                          DcTextField(
                            controller: _username,
                            label: 'Username or email',
                            hint: 'you@example.com',
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your username or email.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DcTextField(
                            controller: _password,
                            label: 'Password',
                            obscureText: true,
                            validator: (v) =>
                                (v == null || v.isEmpty) ? 'Enter your password.' : null,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: DcColors.dangerSoft,
                                borderRadius: BorderRadius.circular(DcRadii.sm),
                              ),
                              child: Text(
                                _error!,
                                style:
                                    DcType.small(color: const Color(0xFFB91C1C)),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          DcButton.primary(
                            label: 'Sign in',
                            expanded: true,
                            onPressed: _loading ? null : _submit,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => context.go(Routes.forgotPassword),
                              child: const Text('Forgot password?'),
                            ),
                          ),
                          const Divider(),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'No account?',
                                style: DcType.small(color: DcColors.textMuted),
                              ),
                              TextButton(
                                onPressed: () => context.go(Routes.signup),
                                child: const Text('Create one'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
