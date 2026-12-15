/// Splash screen: brand reveal + session bootstrap, then routes to
/// onboarding (first launch) or the main shell.
library;

import 'package:flutter/material.dart';
import '../../widgets/app_chrome.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/brand.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _bootstrapAndRoute();
  }

  Future<void> _bootstrapAndRoute() async {
    // Restore the persisted UI language FIRST so the first frame already
    // renders in the user's chosen language (EN/বাংলা).
    await ref.read(localeProvider.notifier).restore();
    await ref.read(authProvider.notifier).bootstrap();
    // Small brand beat (also hides token-validation latency).
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted || _navigated) return;
    _navigated = true;
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('dc_onboarding_seen') ?? false;
    if (!seen) {
      if (context.mounted) context.go(Routes.onboarding);
    } else {
      if (context.mounted) context.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return ExitConfirmScope(child: Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, DcColors.bgSoft],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const DcLogo(size: 88),
            const SizedBox(height: 18),
            const DcWordmark(fontSize: 28),
            const SizedBox(height: 10),
            Text(
              t('app.splash_tagline', 'A Smarter Way to Understand Your Skin'),
              style: DcType.body(size: 14.5, color: DcColors.textMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(height: 10),
            Text(
              t('app.splash_sub', 'AI-assisted skin lesion analysis'),
              style: DcType.xs(color: DcColors.textLight),
            ),
          ],
        ),
      ),
    ));
  }
}
