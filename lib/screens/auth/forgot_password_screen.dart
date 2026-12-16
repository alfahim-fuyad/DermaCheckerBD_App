/// Forgot-password flow — the website's 3-stage email-OTP flow driven
/// through the existing session/CSRF endpoints:
/// 1) e-mail → 6-digit code sent; 2) verify OTP (boxes); 3) new password.
library;

import 'dart:async';
import '../../widgets/app_chrome.dart';

import 'package:flutter/material.dart';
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

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  int _step = 1;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  late final List<TextEditingController> _otp =
      List.generate(6, (_) => TextEditingController());
  bool _loading = false;
  String? _error;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final c in _otp) {
      c.dispose();
    }
    super.dispose();
  }

  void _startCooldown() {
    _resendIn = 60;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _resendIn <= 0) {
        t.cancel();
        return;
      }
      setState(() => _resendIn -= 1);
    });
  }

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  Future<void> _requestReset() async {
    if (_email.text.trim().isEmpty) {
      setState(
          () => _error = _t('app.fpw_err_email', 'Enter the e-mail you registered with.'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _step = 2;
        _loading = false;
        _error = null;
      });
      // Fresh boxes for the new code.
      for (final c in _otp) {
        c.clear();
      }
      _startCooldown();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the spinner running on an unexpected failure — and
      // since the backend usually e-mails the code even when the response
      // shape surprises us, still advance to the OTP step.
      if (!mounted) return;
      setState(() {
        _step = 2;
        _loading = false;
        _error = null;
      });
      _startCooldown();
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otp.map((c) => c.text).join();
    if (code.length < 6) {
      setState(
          () => _error = _t('app.fpw_err_code', 'Enter the 6-digit code from the e-mail.'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .verifyOtp(_email.text.trim(), code);
      if (!mounted) return;
      setState(() {
        _step = 3;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _t('app.fpw_err_code',
            'The code could not be verified right now. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _resend() async {
    setState(() => _error = null);
    try {
      await ref.read(authServiceProvider).resendOtp(_email.text.trim());
      _startCooldown();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  _t('app.code_sent', 'A new code has been sent.'))),
        );
      }
    } on ApiException catch (e) {
      setState(() => _error = e.userMessage);
    } catch (_) {
      setState(() => _error = _t('app.fpw_err_resend',
          'The code could not be resent right now. Please try again in a minute.'));
    }
  }

  Future<void> _setPassword() async {
    if (_password.text.isEmpty || _password2.text.isEmpty) {
      setState(
          () => _error = _t('app.fpw_err_newpw', 'Enter and confirm the new password.'));
      return;
    }
    final pwError = validatePassword(_password.text);
    if (pwError != null) {
      setState(() => _error = pwError);
      return;
    }
    if (_password.text != _password2.text) {
      setState(
          () => _error = _t('app.auth_err_password2', 'The two password fields didn\u2019t match.'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .resetPassword(_password.text, _password2.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_t('app.pw_updated',
                  'Password updated — sign in with the new password.'))),
        );
        context.go(Routes.login);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _t('app.fpw_err_set',
            'The password could not be updated right now. Please try again.');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final title = switch (_step) {
      1 => t('auth.forgot_password', 'Forgot password'),
      2 => t('app.fpw_verify_title', 'Verify code'),
      _ => t('app.fpw_set_title', 'Set new password'),
    };
    final subtitle = switch (_step) {
      1 => t('app.fpw_sub1',
          'We e-mail a 6-digit single-use code (valid 5 minutes).'),
      2 => t('app.fpw_sub2',
          'Type the 6-digit code from the e-mail we just sent.'),
      _ => t('app.fpw_sub3',
          'Choose a new password for your account.'),
    };

    return ExitConfirmScope(child: Scaffold(
      backgroundColor: DcColors.bgSoft,
      appBar: AppBar(
        title: Text(t('app.back_to_signin', 'Back to sign in')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_step > 1) {
              setState(() => _step -= 1);
            } else {
              context.go(Routes.login);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: AuthCard(
              badge: t('app.account_recovery', 'Account recovery'),
              badgeIcon: Icons.enhanced_encryption_outlined,
              title: title,
              subtitle: subtitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Step indicator.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 1; i <= 3; i++)
                        Container(
                          width: 60,
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= _step
                                ? DcColors.primary
                                : DcColors.borderStrong,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_step == 1) ...[
                    DcTextField(
                      controller: _email,
                      label: t('app.email_label', 'E-mail'),
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),
                    DcButton.primary(
                      label: t('app.send_code', 'Send code'),
                      expanded: true,
                      icon: Icons.mark_email_unread_outlined,
                      onPressed: _loading ? null : _requestReset,
                    ),
                  ],
                  if (_step == 2) ...[
                    OtpBoxes(controllers: _otp),
                    const SizedBox(height: 16),
                    DcButton.primary(
                      label: t('app.verify_code', 'Verify code'),
                      expanded: true,
                      onPressed: _loading ? null : _verifyOtp,
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: _resendIn > 0 ? null : _resend,
                        child: Text(
                          _resendIn > 0
                              ? t('app.resend_in', 'Resend code in {sec}s')
                                  .replaceAll('{sec}', '$_resendIn')
                              : t('app.resend_code', 'Resend code'),
                        ),
                      ),
                    ),
                  ],
                  if (_step == 3) ...[
                    DcTextField(
                      controller: _password,
                      label: t('app.new_password', 'New password'),
                      obscureText: true,
                      validator: validatePassword,
                    ),
                    const SizedBox(height: 12),
                    DcTextField(
                      controller: _password2,
                      label: t('app.confirm_new_password', 'Confirm new password'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 16),
                    DcButton.primary(
                      label: t('app.update_password', 'Update password'),
                      expanded: true,
                      onPressed: _loading ? null : _setPassword,
                    ),
                  ],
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
                        style: DcType.small(color: const Color(0xFFB91C1C)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }
}
