/// Unified "Login Required" gate — ONE professional popup + gate panel for
/// every feature, page or action that needs an account.
///
/// Guests never see raw technical errors, blank pages, or unexpected
/// redirects when they touch an account-only feature: the router lets them
/// navigate, the screen wraps its real content in [LoginGate], and the
/// [showLoginRequired] popup is raised once on entry. Account-only screens
/// (history, tracker, dashboard, profile, settings) and any account-only
/// action inside a public screen use this single source of truth.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../navigation/app_router.dart';
import '../providers/providers.dart';
import 'dc_button.dart';
import 'dc_cards.dart';

/// The exact copy required for the popup (shared by dialog + panel).
const String kLoginRequiredTitle = 'Login Required 🔐';
const String kLoginRequiredMessage =
    'Sign in to your DermaCheckerBD account to access this feature. '
    'Create a free account if you don\'t have one yet!';

/// The professional, consistent "Login Required" popup.
///
/// [feature] optionally names the blocked feature ("your dashboard",
/// "the lesion tracker") for a friendlier lead-in line.
Future<void> showLoginRequired(
  BuildContext context, {
  String? feature,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.lg),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: DcColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_outline_rounded,
                color: DcColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(kLoginRequiredTitle, style: DcType.h5())),
        ],
      ),
      // Fixed-width content: the dialog's actions area measures with
      // IntrinsicWidth, which cannot host stretched full-width buttons.
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (feature != null && feature.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'This area — $feature — needs an account.',
                  style: DcType.small(weight: FontWeight.w700),
                ),
              ),
            Text(kLoginRequiredMessage, style: DcType.small()),
            const SizedBox(height: 16),
            DcButton.primary(
              label: 'Sign In',
              icon: Icons.login_rounded,
              expanded: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(Routes.login);
              },
            ),
            const SizedBox(height: 8),
            DcButton.outline(
              label: 'Create Free Account',
              icon: Icons.person_add_alt_1_rounded,
              expanded: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(Routes.signup);
              },
            ),
            const SizedBox(height: 2),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Not now'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// In-page gate for account-only screens. While the user is signed out it
/// renders the professional panel (so dismissing the popup never leaves a
/// blank page) and raises the popup once when a guest first lands here.
/// The moment the user is authenticated, [child] renders and
/// [onAuthenticated] fires once — screens use it to (re)load their data.
class LoginGate extends ConsumerStatefulWidget {
  const LoginGate({
    super.key,
    this.feature,
    this.autoPopup = true,
    this.onAuthenticated,
    required this.child,
  });

  /// Friendly feature name shown inside the popup ("your prediction
  /// history").
  final String? feature;

  /// Whether the popup is raised automatically when a guest lands here.
  final bool autoPopup;

  /// Called once right after the gate hands over to [child] (the user has
  /// signed in). Screens kick their initial load here.
  final VoidCallback? onAuthenticated;

  /// The real screen content.
  final Widget child;

  @override
  ConsumerState<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends ConsumerState<LoginGate> {
  bool _popupShown = false;
  bool _wasAuthed = false;

  @override
  Widget build(BuildContext context) {
    final authed = ref.watch(authProvider).isAuthed;

    if (authed) {
      if (!_wasAuthed && widget.onAuthenticated != null) {
        _wasAuthed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onAuthenticated!();
        });
      }
      return widget.child;
    }
    _wasAuthed = false;

    if (widget.autoPopup && !_popupShown) {
      _popupShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showLoginRequired(context, feature: widget.feature);
      });
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(height: 32),
          AppCard(
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: DcColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_outline_rounded,
                      color: DcColors.primary, size: 32),
                ),
                const SizedBox(height: 14),
                Text(kLoginRequiredTitle, style: DcType.h4()),
                const SizedBox(height: 10),
                const Text(
                  kLoginRequiredMessage,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                DcButton.primary(
                  label: 'Sign In',
                  icon: Icons.login_rounded,
                  expanded: true,
                  onPressed: () => context.push(Routes.login),
                ),
                const SizedBox(height: 10),
                DcButton.outline(
                  label: 'Create Free Account',
                  icon: Icons.person_add_alt_1_rounded,
                  expanded: true,
                  onPressed: () => context.push(Routes.signup),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(Routes.home),
                  child: const Text('Not now — continue as guest'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Guest Mode still lets you browse the library, photo guide, nearby doctors and the warning-sign checker — sign in to analyze images and keep your history.',
            textAlign: TextAlign.center,
            style: DcType.xs(color: DcColors.textMuted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
