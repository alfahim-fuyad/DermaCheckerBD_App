/// Login — the .auth-card from the website: badge, title, Google button,
/// divider, username-or-email + password (eye toggle), primary sign in,
/// forgot link, create-account link. Real /api/auth/token/ integration.
library;

import 'package:flutter/material.dart';
import '../../widgets/app_chrome.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_inputs.dart';
import '../../widgets/or_divider.dart';
import 'auth_card.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.returnTo});

  /// Where to navigate after a successful sign-in — set by the router's
  /// auth guard (`/login?from=/scan` …) so the user lands on the feature
  /// they originally tapped. Empty/null → Home.
  final String? returnTo;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String? _error;

  /// GoogleSignIn wrapper. The web client ID is the SAME OAuth client the
  /// website uses for Google sign-in (verified live at
  /// dermacheckerbd.hostless.app — /oauth/google/login/ redirects to
  /// accounts.google.com with this client_id). The Android SDK mints an
  /// ID token with aud == this client; the backend extension verifies it
  /// against the same value. `--dart-define=DC_GOOGLE_WEB_CLIENT_ID=…`
  /// can still override it for a different project.
  ///
  /// NOTE on the dart-define trap: building with
  /// `--dart-define-from-file=.env` where the key exists but is EMPTY
  /// (`DC_GOOGLE_WEB_CLIENT_ID=`) overrides the defaultValue with '' — an
  /// empty serverClientId makes every native sign-in fail (sign_in_failed /
  /// no idToken). The fallback below keeps the website's client ID in that
  /// case, so native Google sign-in survives any build configuration.
  ///
  /// NOTE: in addition to this web client, the Google Cloud project must
  /// ALSO register an **Android** OAuth client with
  /// package com.dermacheckerbd.derma_checker_bd and the SHA-1 of the
  /// signing keystore (printed by scripts/android_signing_info.sh) —
  /// otherwise the native sign-in fails with sign_in_failed /
  /// DEVELOPER_ERROR. See GOOGLE_SIGNIN_ANDROID_FIX.md.
  ///
  /// Instance-level (not static) so each screen owns its wrapper state —
  /// a static instance would leak signed-in state across screen teardowns.
  static const String kDefaultGoogleWebClientId =
      '935707637226-jpnnp2afomsfa2urg6r7150dh9gk3nha.apps.googleusercontent.com';
  static const String _googleWebClientId = String.fromEnvironment(
    'DC_GOOGLE_WEB_CLIENT_ID',
    defaultValue: kDefaultGoogleWebClientId,
  );

  late final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: _googleWebClientId.isEmpty
        ? kDefaultGoogleWebClientId
        : _googleWebClientId,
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
      if (mounted) _goAfterAuth();
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = _t(
          'app.auth_unexpected',
          'Sign-in failed unexpectedly. Please try again.',
        );
        _loading = false;
      });
    }
  }

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  /// Post-auth navigation: return to the feature the user originally
  /// tapped (router guard's `from`), or Home.
  void _goAfterAuth() {
    final target = widget.returnTo;
    if (target != null && target.isNotEmpty) {
      context.go(target);
    } else {
      context.go(Routes.home);
    }
  }

  /// Sign-up link that keeps the "return to feature" context.
  String get _signupLink {
    final from = widget.returnTo;
    if (from == null || from.isEmpty) return Routes.signup;
    return '${Routes.signup}?from=${Uri.encodeComponent(from)}';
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
        // does not return an idToken; explain the website fallback instead
        // (friendly wording — no configuration details).
        _showGoogleFallback(
          _t(
            'app.google_no_config',
            'Google sign-in is not available at the moment. Please use e-mail sign-in, or use Google sign-in on the website.',
          ),
        );
        return;
      }
      await ref.read(authProvider.notifier).signInWithGoogleIdToken(idToken);
      if (mounted) _goAfterAuth();
    } on ApiException catch (e) {
      if (mounted) {
        // Honest fallback: the website's Google OAuth works in the browser.
        _showGoogleFallback(e.userMessage);
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'sign_in_cancelled') return; // user backed out — silent
      if (e.code == 'network_error') {
        setState(
          () => _error = _t(
            'app.no_network',
            'No network connection. Check your internet and try again.',
          ),
        );
        return;
      }
      // e.g. sign_in_failed / DEVELOPER_ERROR (code 10) → OAuth client
      // missing or mismatched SHA-1 for this build. The user-facing text
      // stays friendly — no technical codes or configuration details.
      _showGoogleFallback(
        _t(
          'app.google_start_failed',
          'Google sign-in could not start. It is not available at the moment — please use e-mail sign-in, or use Google sign-in on the website.',
        ),
      );
    } catch (_) {
      if (mounted) {
        _showGoogleFallback(
          _t('app.google_unexpected', 'Google sign-in failed unexpectedly.'),
        );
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
                  child: const Icon(
                    Icons.travel_explore_rounded,
                    color: DcColors.secondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    T.of(context, 'app.google_signin', 'Google sign-in'),
                    style: DcType.h4(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '$reason\n\n'
              '${T.of(context, 'app.google_fallback_body', 'You can still use Google sign-in on the website — it opens in your browser and completes there. E-mail sign-in also works in the app.')}',
              style: DcType.small(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DcButton.primary(
                    label: T.of(context, 'app.open_website', 'Open website'),
                    icon: Icons.open_in_new_rounded,
                    onPressed: () async {
                      final url = Uri.parse(
                        '${AppConfig.baseUrl}/oauth/google/login/',
                      );
                      await launchUrl(
                        url,
                        mode: LaunchMode.externalApplication,
                      );
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DcButton.outline(
                    label: T.of(context, 'common.cancel', 'Cancel'),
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
    return ExitConfirmScope(
      child: Scaffold(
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    child: AuthCard(
                      badge: T.of(context, 'auth.welcome_back', 'Welcome back'),
                      badgeIcon: Icons.login_rounded,
                      title: T.of(context, 'auth.sign_in', 'Sign in'),
                      subtitle: T.of(
                        context,
                        'auth.sign_in_sub',
                        'Access your saved prediction history and lesion tracker.',
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GoogleButton(onPressed: _loading ? null : _google),
                            const SizedBox(height: 14),
                            OrDivider(
                              label: T.of(
                                context,
                                'auth.or_email',
                                'or continue with email',
                              ),
                            ),
                            const SizedBox(height: 14),
                            DcTextField(
                              controller: _username,
                              label: T.of(
                                context,
                                'auth.identifier_label',
                                'Username or email',
                              ),
                              hint: T.of(
                                context,
                                'auth.identifier_ph',
                                'you@example.com',
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? T.of(
                                      context,
                                      'app.auth_err_identifier',
                                      'Enter your username or email.',
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            DcTextField(
                              controller: _password,
                              label: T.of(
                                context,
                                'auth.password_label',
                                'Password',
                              ),
                              obscureText: true,
                              validator: (v) => (v == null || v.isEmpty)
                                  ? T.of(
                                      context,
                                      'app.auth_err_password',
                                      'Enter your password.',
                                    )
                                  : null,
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: DcColors.dangerSoft,
                                  borderRadius: BorderRadius.circular(
                                    DcRadii.sm,
                                  ),
                                ),
                                child: Text(
                                  _error!,
                                  style: DcType.small(
                                    color: const Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            DcButton.primary(
                              label: T.of(context, 'auth.sign_in', 'Sign in'),
                              expanded: true,
                              onPressed: _loading ? null : _submit,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () =>
                                    context.go(Routes.forgotPassword),
                                child: Text(
                                  T.of(
                                    context,
                                    'auth.forgot_password',
                                    'Forgot password?',
                                  ),
                                ),
                              ),
                            ),
                            const Divider(),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  T.of(
                                    context,
                                    'auth.no_account',
                                    'No account?',
                                  ),
                                  style: DcType.small(
                                    color: DcColors.textMuted,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go(_signupLink),
                                  child: Text(
                                    T.of(
                                      context,
                                      'auth.create_account',
                                      'Create one',
                                    ),
                                  ),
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
      ),
    );
  }
}
