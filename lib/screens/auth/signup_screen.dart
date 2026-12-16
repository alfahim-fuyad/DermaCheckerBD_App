/// Signup — same auth card; username + password + confirm (Django's
/// AUTH_PASSWORD_VALIDATORS run server-side). Profile can be completed on
/// the Profile screen afterwards (incl. e-mail, needed for password reset).
library;

import 'package:flutter/material.dart';
import '../../widgets/app_chrome.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_inputs.dart';
import 'auth_card.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key, this.returnTo});

  /// Where to navigate after a successful sign-up — set by the router's
  /// auth guard (`/signup?from=/scan` …). Empty/null → Home.
  final String? returnTo;

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String? _error;
  Map<String, List<String>>? _fieldErrors;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _fieldErrors = null;
    });
    try {
      await ref.read(authProvider.notifier).signup(
            username: _username.text.trim(),
            password: _password.text,
          );
      if (mounted) _goAfterAuth();
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _fieldErrors = e.fieldErrors;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _error = _t('app.signup_unexpected',
            'Sign-up failed unexpectedly. Please try again.');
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

  /// Back-to-login link that keeps the "return to feature" context.
  String get _loginLink {
    final from = widget.returnTo;
    if (from == null || from.isEmpty) return Routes.login;
    return '${Routes.login}?from=${Uri.encodeComponent(from)}';
  }

  @override
  Widget build(BuildContext context) {
    return ExitConfirmScope(child: Scaffold(
      backgroundColor: DcColors.bgSoft,
      body: SafeArea(
        child: Column(
          children: [
            // Same back affordance as the login card (see AuthBackButton).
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
                    badge: T.of(context, 'auth.new_account', 'New account'),
                    badgeIcon: Icons.person_add_alt_1_rounded,
                    title: T.of(context, 'auth.create_account', 'Create account'),
                    subtitle: T.of(context, 'auth.signup_sub',
                        'Sign up to save your prediction history and use the Lesion Follow-up Tracker.'),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DcTextField(
                            controller: _username,
                            label: T.of(context, 'app.username', 'Username'),
                            hint: 'e.g. fahim_2026',
                            validator: (v) => (v == null || v.trim().length < 3)
                                ? T.of(context, 'app.auth_err_username',
                                    'Enter a username (3+ characters).')
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DcTextField(
                            controller: _password,
                            label: T.of(context, 'auth.password_label', 'Password'),
                            obscureText: true,
                            validator: validatePassword,
                          ),
                          const SizedBox(height: 12),
                          DcTextField(
                            controller: _password2,
                            label: T.of(context, 'app.confirm_password',
                                'Confirm password'),
                            obscureText: true,
                            validator: (v) => v != _password.text
                                ? T.of(context, 'app.auth_err_password2',
                                    'The two password fields didn\u2019t match.')
                                : null,
                          ),
                          if (_fieldErrors != null && _fieldErrors!.isNotEmpty)
                            ..._fieldErrors!.entries.map(
                              (e) => Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${_prettyField(context, e.key)}: ${e.value.join(' ')}',
                                  style: DcType.small(color: DcColors.danger),
                                ),
                              ),
                            ),
                          if (_error != null && _fieldErrors == null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: DcColors.dangerSoft,
                                borderRadius:
                                    BorderRadius.circular(DcRadii.sm),
                              ),
                              child: Text(
                                _error!,
                                style: DcType.small(
                                    color: const Color(0xFFB91C1C)),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          DcButton.primary(
                            label: T.of(context, 'auth.create_account',
                                'Create account'),
                            expanded: true,
                            onPressed: _loading ? null : _submit,
                          ),
                          const Divider(),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                T.of(context, 'auth.have_account',
                                    'Already have an account?'),
                                style: DcType.small(color: DcColors.textMuted),
                              ),
                              TextButton(
                                onPressed: () => context.go(_loginLink),
                                child: Text(
                                    T.of(context, 'auth.sign_in', 'Sign in')),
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
    ));
  }

  String _prettyField(BuildContext context, String key) => switch (key) {
        'username' =>
          T.of(context, 'app.username', 'Username'),
        'password' =>
          T.of(context, 'auth.password_label', 'Password'),
        _ => key,
      };
}
