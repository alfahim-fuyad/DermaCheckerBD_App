/// Settings — app language (EN/বাংলা), server info, privacy links and the
/// research disclaimer. Honest, minimal, website-styled.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/login_gate.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider);
    String t(String k, String v) => T.of(context, k, v);
    return Scaffold(
      drawer: AppDrawer(current: Routes.settings),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('app.settings_title', 'Settings')),
        actions: const [DcMenuButton()],
      ),
      body: LoginGate(
        feature: 'app settings',
        child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: t('app.settings_title', 'Settings'), icon: Icons.settings_outlined),
          const SizedBox(height: 12),
          Text(t('app.settings_h1', 'App settings'), style: DcType.h1()),
          const SizedBox(height: 16),

          // Language.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('nav.language', 'Language / ভাষা'), style: DcType.h5()),
                const SizedBox(height: 4),
                Text(
                  t('app.lang_desc',
                      'Switches the interface between English and Bengali, like the website toggle.'),
                  style: DcType.xs(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _LangPill(
                      label: 'English',
                      selected: lang == AppLanguage.en,
                      onTap: () => ref
                          .read(localeProvider.notifier)
                          .set(AppLanguage.en),
                    ),
                    const SizedBox(width: 10),
                    _LangPill(
                      label: 'বাংলা',
                      selected: lang == AppLanguage.bn,
                      onTap: () => ref
                          .read(localeProvider.notifier)
                          .set(AppLanguage.bn),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Server.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('app.server', 'Server'), style: DcType.h5()),
                const SizedBox(height: 8),
                Text(
                  t('app.server_desc',
                      'The app talks to the existing DermaCheckerBD backend:'),
                  style: DcType.xs(),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  AppConfig.baseUrl,
                  style: DcType.mono(size: 12.5, color: DcColors.secondary),
                ),
                const SizedBox(height: 8),
                Text(
                  t('app.server_security',
                      'Authentication tokens are stored in Android Keystore-backed secure storage. Provider API keys (Gemini / Groq / OpenRouter) stay on the server and are never shipped in the app.'),
                  style: DcType.xs(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Links.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('app.information', 'Information'), style: DcType.h5()),
                const SizedBox(height: 8),
                _linkTile(context, Icons.shield_outlined,
                    t('nav.privacy', 'Privacy & Disclaimer'),
                    () => context.push(Routes.privacy)),
                _linkTile(context, Icons.info_outline_rounded,
                    t('about.title_short', 'About the project'),
                    () => context.push(Routes.about)),
                _linkTile(context, Icons.help_outline_rounded,
                    t('nav.how_it_works', 'How it works'),
                    () => context.push(Routes.howItWorks)),
                _linkTile(
                  context,
                  Icons.open_in_new_rounded,
                  t('app.open_website', 'Open the website'),
                  () => launchUrl(Uri.parse(AppConfig.baseUrl),
                      mode: LaunchMode.externalApplication),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          MedicalDisclaimer(
            boldPrefix: t('app.research_prefix', 'Research use only:'),
            text: t('app.research_body',
                'DermaCheckerBD is an experimental research prototype — not a medical device and not a diagnosis. Predictions are unverified and may be wrong.'),
          ),
        ],
      ),
      ),
    );
  }

  Widget _linkTile(BuildContext context, IconData icon, String label,
      VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: DcColors.primary, size: 22),
      title: Text(label, style: DcType.body(size: 14.5, weight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right_rounded, color: DcColors.textMuted),
      onTap: onTap,
    );
  }
}

class _LangPill extends StatelessWidget {
  const _LangPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DcColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? DcColors.primary : DcColors.borderStrong,
            ),
          ),
          child: Text(
            label,
            style: DcType.body(
              size: 13.5,
              weight: FontWeight.w600,
              color: selected ? Colors.white : DcColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
