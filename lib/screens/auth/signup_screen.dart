/// Signup — same auth card; username + password + confirm (Django's
/// AUTH_PASSWORD_VALIDATORS run server-side). Profile can be completed on
/// the Profile screen afterwards (incl. e-mail, needed for password reset).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  const SignupScreen({super.key});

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
      if (mounted) context.go(Routes.home);
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _fieldErrors = e.fieldErrors;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                    badge: 'New account',
                    badgeIcon: Icons.person_add_alt_1_rounded,
                    title: 'Create account',
                    subtitle:
                        'Sign up to save your prediction history and use the Lesion Follow-up Tracker.',
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DcTextField(
                            controller: _username,
                            label: 'Username',
                            hint: 'e.g. fahim_2026',
                            validator: (v) => (v == null || v.trim().length < 3)
                                ? 'Enter a username (3+ characters).'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DcTextField(
                            controller: _password,
                            label: 'Password',
                            obscureText: true,
                            validator: validatePassword,
                          ),
                          const SizedBox(height: 12),
                          DcTextField(
                            controller: _password2,
                            label: 'Confirm password',
                            obscureText: true,
                            validator: (v) => v != _password.text
                                ? 'The two password fields didn\u2019t match.'
                                : null,
                          ),
                          if (_fieldErrors != null && _fieldErrors!.isNotEmpty)
                            ..._fieldErrors!.entries.map(
                              (e) => Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${_prettyField(e.key)}: ${e.value.join(' ')}',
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
                            label: 'Create account',
                            expanded: true,
                            onPressed: _loading ? null : _submit,
                          ),
                          const Divider(),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Already have an account?',
                                style:
                                    DcType.small(color: DcColors.textMuted),
                              ),
                              TextButton(
                                onPressed: () => context.go(Routes.login),
                                child: const Text('Sign in'),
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

  String _prettyField(String key) => switch (key) {
        'username' => 'Username',
        'password' => 'Password',
        _ => key,
      };
}
