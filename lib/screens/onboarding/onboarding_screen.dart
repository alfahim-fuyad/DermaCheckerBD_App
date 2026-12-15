/// Onboarding — the app's first-launch walkthrough built from the website's
/// How It Works content (upload → AI analysis → tracking), using the site's
/// own step images and copy. No new marketing claims.
library;

import 'package:flutter/material.dart';
import '../../widgets/app_chrome.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/brand.dart';
import '../../widgets/dc_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  /// Slide image + i18n keys (translated at build time so the EN/বাংলা
  /// toggle re-renders the walkthrough instantly).
  static const _slides = [
    (
      'assets/images/hiw_1.jpg',
      'app.onb1.title',
      'app.onb1.body',
    ),
    (
      'assets/images/hiw_3.jpg',
      'app.onb2.title',
      'app.onb2.body',
    ),
    (
      'assets/images/hiw_7.jpg',
      'app.onb3.title',
      'app.onb3.body',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dc_onboarding_seen', true);
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return ExitConfirmScope(child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finish,
                child: Text(t('app.skip', 'Skip')),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (image, titleKey, bodyKey) = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DcBrandRow(),
                        const SizedBox(height: 28),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(DcRadii.xl),
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 300),
                            decoration: BoxDecoration(
                              border: Border.all(color: DcColors.border),
                              borderRadius: BorderRadius.circular(DcRadii.xl),
                            ),
                            child: Image.asset(image, fit: BoxFit.contain),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Text(
                          t(titleKey, ''),
                          style: DcType.h2(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          t(bodyKey, ''),
                          style: DcType.lead(),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          i == _page ? DcColors.primary : DcColors.borderStrong,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  if (_page > 0)
                    DcButton.outline(
                      label: t('common.back', 'Back'),
                      onPressed: () => _controller.previousPage(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                      ),
                    ),
                  const Spacer(),
                  DcButton.primary(
                    label: _page == _slides.length - 1
                        ? t('app.get_started', 'Get started')
                        : t('app.next', 'Next'),
                    icon: _page == _slides.length - 1
                        ? Icons.center_focus_strong_outlined
                        : Icons.arrow_forward_rounded,
                    onPressed: () {
                      if (_page == _slides.length - 1) {
                        _finish();
                      } else {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }
}
