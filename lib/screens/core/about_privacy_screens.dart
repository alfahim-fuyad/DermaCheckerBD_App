/// About + Privacy pages — the website's /about/ and /privacy/ content
/// (research disclaimer, project information card, data-collection and
/// third-party disclosures). Static content from the site templates.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';

// ------------------------------------------------------------------- about

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: AppDrawer(current: Routes.about),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: const Text('About'),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: 'About the project', icon: Icons.info_outline_rounded),
          const SizedBox(height: 12),
          Text('About DermaCheckerBD', style: DcType.h1()),
          const SizedBox(height: 8),
          const Text(
            'An experimental skin-lesion analysis prototype built as a university capstone project.',
            style: TextStyle(color: DcColors.textMuted, height: 1.7),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: DcButton.primary(
                  label: 'Start a scan',
                  onPressed: () => context.go(Routes.scan),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DcButton.outline(
                  label: 'How it works',
                  onPressed: () => context.push(Routes.howItWorks),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: () => context.push(Routes.privacy),
              child: const Text('Privacy policy'),
            ),
          ),
          const Divider(height: 32),
          _section('What the project is for',
              'DermaCheckerBD combines a fine-tuned ResNet50 skin-lesion classifier (HAM10000) with practical transparency features: image-quality checks, prediction-stability analysis, multi-image disagreement detection, a lesion follow-up tracker and educational content. It was built by AL Fahim Fuad and his team as a CSE capstone project at East West University.'),
          _section('What the app offers',
              'Smart Photo Guide · Skin Image Prediction · AI Reliability Check · Reliability Dashboard · Multi-Image Comparison · Lesion Follow-up Tracker · Skin Health Library · Warning Signs Checker · Nearby Doctors Finder · AI Skin Assistant — all reproduced natively in this app from the website.'),
          _section('Responsible use',
              'Every prediction is unverified and may be wrong. The model can be wrong even when it produces a high confidence score. Stability and multi-image agreement describe the model\u2019s behaviour, not whether the prediction is medically correct. If a lesion is changing, bleeding, growing, or otherwise concerning, please consult a qualified dermatologist promptly.'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DcColors.infraNoteBg.withValues(alpha: 0.6),
                gradient: const LinearGradient(
                  colors: [DcColors.infraNoteBg, DcColors.infraNoteBg2],
                ),
                border: const Border(
                  left: BorderSide(color: DcColors.primary, width: 4),
                ),
                borderRadius: BorderRadius.circular(DcRadii.md),
              ),
              child: const Text(
                'Privacy and access: analysis images are stored privately for your account only. Images are processed by the Django backend\u2019s model service and are not sent to the chatbot providers.',
                style: TextStyle(color: DcColors.text, height: 1.6, fontSize: 13.5),
              ),
            ),
          ),
          MedicalDisclaimer(
            boldPrefix: 'Important:',
            text:
                'DermaCheckerBD does not provide medical diagnosis or replace professional care. If you are concerned about a skin lesion, consult a qualified dermatologist.',
          ),
          const SizedBox(height: 20),
          _projectInfoCard(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _section(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: DcType.h4()),
          const SizedBox(height: 6),
          Text(body, style: DcType.small()),
        ],
      ),
    );
  }

  Widget _projectInfoCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Project information', style: DcType.h5())),
              AppBadge(label: '2023-1-60-066'),
            ],
          ),
          const SizedBox(height: 12),
          _tile('Type', 'University Capstone Project'),
          _tile('Institution', 'East West University'),
          _tile('Academic session', '2026–2027'),
          _tile('Maintainer', 'Md Al Fahim Fuad'),
          _tile('Manager', AppConfig.maintainerEmail),
          _tile('Support', AppConfig.supportEmail),
        ],
      ),
    );
  }

  Widget _tile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: DcColors.bgSoft,
          borderRadius: BorderRadius.circular(DcRadii.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: DcType.xs(size: 10, weight: FontWeight.w700,
                  color: DcColors.textMuted),
            ),
            const SizedBox(height: 2),
            SelectableText(
              value,
              style: TextStyle(
                fontFamily: DcType.monoFamily,
                fontSize: 12.5,
                color: DcColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- privacy

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: AppDrawer(current: Routes.privacy),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: const Text('Privacy & Disclaimer'),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: 'Important', icon: Icons.privacy_tip_outlined),
          const SizedBox(height: 12),
          Text('Privacy & Disclaimer', style: DcType.h1()),
          const SizedBox(height: 6),
          Text(
            'Last updated: December 2026. University capstone project, 2026–2027.',
            style: DcType.xs(),
          ),
          const SizedBox(height: 18),

          // At a glance.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('At a glance', style: DcType.h5()),
                const SizedBox(height: 10),
                for (final line in const [
                  (Icons.lock_outline, 'Sign in is optional — analysis works without an account.'),
                  (Icons.image_outlined, 'Uploaded images are stored privately for your account.'),
                  (Icons.chat_bubble_outline, 'The chatbot receives text only, never your images.'),
                  (Icons.dns_outlined, 'AI provider keys stay on the server, never in this app.'),
                  (Icons.delete_outline, 'You can delete predictions and tracked records at any time.'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(line.$1, size: 18, color: DcColors.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(line.$2, style: DcType.small())),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          MedicalDisclaimer(
            boldPrefix:
                'DermaCheckerBD is an experimental research prototype developed as part of a university capstone project. It is NOT a medical device and does NOT provide a professional medical diagnosis.',
            text:
                'All predictions, confidence scores, image quality assessments, stability metrics, and multi-image comparisons generated by this tool are experimental and may be inaccurate. They are intended for educational and research purposes only and must not be used as the sole basis for medical decisions. A prediction or confidence score does not confirm or rule out skin cancer. If you notice a new, changing, bleeding, painful, or otherwise concerning skin lesion, consult a qualified dermatologist or healthcare professional.',
          ),
          const SizedBox(height: 18),
          _section('Signing in',
              'You can browse and run analyses without signing in. With an account, your prediction history, lesion tracker records and chatbot conversation are tied to your username. Sessions use secure, server-issued tokens; logging out revokes them.'),
          _section('What data we collect',
              '• Account data: username, optional e-mail and profile fields (phone, sex, age, location) that you choose to save.\n'
              '• Analysis data: uploaded lesion images and the prediction results attached to them (class, confidence, quality, stability reports).\n'
              '• Tracker data: lesion labels, notes, follow-up photos and dates you enter.\n'
              '• Chatbot data: the messages you send and the replies, to keep your conversation history.\n'
              '• Technical logs: minimal server logs needed to operate the service.'),
          _section('How we use it',
              'Data is used only to provide the app\u2019s features: run predictions, keep your history and tracker, generate PDF reports, answer chatbot questions and show dashboard statistics. Nothing is sold, and nothing is used for advertising.'),
          _section('Retention',
              'Prediction images and records are kept until you delete them (per-item delete or clear-all in History). The server may be configured with an automatic retention window; deleted images are removed from storage.'),
          _section('Third-party services',
              '• ML inference: the Django backend\u2019s model service (skin gate + ResNet50 classifier).\n'
              '• Chatbot AI: OpenRouter → Groq → Gemini cascade, receiving text prompts only — never image bytes.\n'
              '• Doctor finder: Geoapify Places API over OpenStreetMap data; searches are made server-side with the server\u2019s key.\n'
              '• Storage: uploaded images may be stored via the backend\u2019s private media storage (local filesystem or Cloudinary in production).\n'
              '• Fonts and maps: bundled fonts; OpenStreetMap raster tiles for the doctor map.'),
          _section('Security',
              'The production backend enforces HTTPS, secure cookies and server-side API keys. The app stores your auth token in Android Keystore-backed secure storage and sends it only to the configured DermaCheckerBD backend.'),
          _section('Your rights',
              'You can view, export (history JSON on the website) and delete your predictions and tracked records from the app at any time, and contact the team to remove your account data.'),
          _section('Children',
              'This research tool is not directed at children under 13 and should not be used to make medical decisions for anyone.'),
          _section('Changes',
              'This policy may be updated as the research prototype evolves; the latest version is always available on the website.'),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Contact', style: DcType.h5()),
                const SizedBox(height: 8),
                Text('Support: ${AppConfig.supportEmail}',
                    style: DcType.mono(size: 12.5, color: DcColors.secondary)),
                Text('Manager: ${AppConfig.maintainerEmail}',
                    style: DcType.mono(size: 12.5, color: DcColors.secondary)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => launchUrl(
                      Uri.parse('${AppConfig.baseUrl}/privacy/'),
                      mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Read the full policy on the website'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '© 2026–2027 DermaCheckerBD · East West University Capstone Project. All rights reserved.',
              style: DcType.xs(color: DcColors.textLight),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _section(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: DcType.h4()),
          const SizedBox(height: 6),
          Text(body, style: DcType.small()),
        ],
      ),
    );
  }
}
