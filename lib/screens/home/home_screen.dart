/// Home — the website's home page reproduced 1:1 on mobile:
/// hero (badge, gradient-accent title, lead, CTAs, privacy note) →
/// five-slide animated feature carousel → capabilities → how-it-works →
/// feature showcase → interactive preview → responsible AI → FAQ.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/home_carousel.dart';
import '../../widgets/result_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _hero(context, t),
          _section(context, children: [
            SectionHead(
              eyebrow: t('home.capabilities.eyebrow', 'Capabilities'),
              eyebrowIcon: Icons.verified_user_outlined,
              title: t('home.capabilities.title', 'Built for responsible, transparent AI'),
              lead: t('home.capabilities.subtitle',
                  'We surface limitations on every prediction. No fabricated accuracy numbers, no medical endorsements, no fake confidence.'),
            ),
            const SizedBox(height: 18),
            _twoByTwo(
              FeatureCard(
                icon: Icons.image_outlined,
                title: t('home.cap.image.title', 'Image quality assessment'),
                description: t('home.cap.image.desc',
                    'Detects blur, exposure, framing, and skin-plausibility before prediction runs.'),
              ),
              FeatureCard(
                icon: Icons.show_chart,
                title: t('home.cap.stability.title', 'Prediction stability'),
                description: t('home.cap.stability.desc',
                    'Compares predictions across mild transforms. Stability ≠ correctness.'),
              ),
              FeatureCard(
                icon: Icons.layers_outlined,
                title: t('home.cap.multi.title', 'Multi-image comparison'),
                description: t('home.cap.multi.desc',
                    'Upload multiple photos of the same lesion and surface disagreement alerts.'),
              ),
              FeatureCard(
                icon: Icons.lock_outline,
                title: t('home.cap.privacy.title', 'Privacy-conscious design'),
                description: t('home.cap.privacy.desc',
                    'Image bytes never touch the chatbot API unless you explicitly share them.'),
              ),
            ),
          ]),
          _bgSoft(
            child: _section(context, children: [
              SectionHead(
                eyebrow: t('home.how.eyebrow', 'Workflow'),
                eyebrowIcon: Icons.map_outlined,
                title: t('home.how.title', 'How it works'),
                lead: t('home.how.subtitle',
                    'Three short steps. Every step keeps the user in the loop about what the model can and cannot do.'),
              ),
              const SizedBox(height: 18),
              _howStep(
                '1',
                t('home.how.step1.title', 'Upload a skin lesion image'),
                t('home.how.step1.desc',
                    'Drag-and-drop or pick a clear JPG/PNG/WEBP photo. Camera capture is supported on mobile.'),
              ),
              const SizedBox(height: 14),
              _howStep(
                '2',
                t('home.how.step2.title', 'Quality + stability analysis'),
                t('home.how.step2.desc',
                    'We check image quality and run the prediction across mild transforms to surface instability.'),
              ),
              const SizedBox(height: 14),
              _howStep(
                '3',
                t('home.how.step3.title', 'Review the experimental result'),
                t('home.how.step3.desc',
                    'See the predicted class, confidence, stability flag, and clear limitations of the result.'),
              ),
              const SizedBox(height: 20),
              Center(
                child: DcButton.primary(
                  label: t('home.how.cta', 'Try the upload'),
                  onPressed: () => context.go(Routes.scan),
                ),
              ),
            ]),
          ),
          _section(context, children: [
            SectionHead(
              eyebrow: t('home.features.eyebrow', 'Features'),
              eyebrowIcon: Icons.grid_view_outlined,
              title: t('home.features.title', 'A complete, practical toolkit'),
              lead: t('home.features.subtitle',
                  'Six concrete features that go beyond basic image upload and prediction.'),
            ),
            const SizedBox(height: 18),
            _twoByTwo(
              FeatureCard(
                icon: Icons.image_outlined,
                title: t('home.feature.photo.title', 'Smart Photo Guide'),
                description: t('home.feature.photo.desc',
                    'Detects blurry, dark, or overexposed images and gives clear retake suggestions before prediction runs.'),
                linkLabel: t('home.feature.photo.link', 'Open Photo Guide'),
                onTap: () => context.push(Routes.photoGuide),
              ),
              FeatureCard(
                icon: Icons.show_chart,
                title: t('home.feature.reliability.title', 'AI Reliability Check'),
                description: t('home.feature.reliability.desc',
                    'Runs predictions on mild image transforms and reports agreement — a stability signal, not a correctness score.'),
                linkLabel: t('home.feature.reliability.link', 'Open Reliability'),
                onTap: () => context.push(Routes.reliability),
              ),
              FeatureCard(
                icon: Icons.layers_outlined,
                title: t('home.feature.multi.title', 'Multi-Image Disagreement'),
                description: t('home.feature.multi.desc',
                    'Compare predictions across several photos of the same lesion and surface significant disagreement.'),
                linkLabel: t('home.feature.multi.link', 'Compare images'),
                onTap: () => context.push(Routes.multiImage),
              ),
              FeatureCard(
                icon: Icons.calendar_month_outlined,
                title: t('home.feature.tracker.title', 'Lesion Follow-up Tracker'),
                description: t('home.feature.tracker.desc',
                    'Save lesion photos with dates, view a timeline, compare two photos side by side. Private to your account.'),
                linkLabel: t('home.feature.tracker.link', 'Open Tracker'),
                onTap: () => context.push(Routes.tracker),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FeatureCard(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: t('home.feature.chatbot.title', 'Gemini AI Assistant'),
                    description: t('home.feature.chatbot.desc',
                        'A floating chatbot explains terms, confidence, and limitations in plain English or Bangla. Never diagnoses.'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FeatureCard(
                    icon: Icons.playlist_add_check_rounded,
                    title: t('home.feature.doctor_panel.title', 'Doctor Panel'),
                    description: t('home.feature.doctor_panel.desc',
                        'Authorized doctors and administrators can review follow-up cases, update case status, and generate serial reports.'),
                    linkLabel: t('home.feature.doctor_panel.link', 'Open Doctor Panel'),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'Doctor Panel is a staff-only workspace available on the DermaCheckerBD website.'),
                      ));
                    },
                  ),
                ),
              ],
            ),
          ]),
          _bgSoft(
            child: _section(context, children: [
              SectionHead(
                eyebrow: t('home.demo.eyebrow', 'Interactive preview'),
                eyebrowIcon: Icons.tune_rounded,
                title: t('home.demo.title', 'What the result looks like'),
                lead: t('home.demo.subtitle', 'Demonstration values only. Not a real analysis.'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const StatBlock(value: '87/100', label: 'Image quality score'),
                  const SizedBox(width: 12),
                  StatBlock(
                    value: '83%',
                    label: t('home.demo.stability', 'Stability (agreement)'),
                    valueColor: DcColors.text,
                  ),
                  const SizedBox(width: 12),
                  StatBlock(
                    value: 'nv',
                    label: t('home.demo.top_class', 'Top class (mock)'),
                    valueColor: DcColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 14, color: DcColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t('home.demo.note', 'Demonstration values. Not a real medical analysis.'),
                      style: DcType.small(),
                    ),
                  ),
                ],
              ),
            ]),
          ),
          _section(context, children: [
            SectionHead(
              eyebrow: t('home.responsible.eyebrow', 'Responsible AI'),
              eyebrowIcon: Icons.warning_amber_outlined,
              title: t("home.responsible.title", "What this prototype is — and isn't"),
            ),
            const SizedBox(height: 16),
            MedicalDisclaimer(
              boldPrefix: null,
              text: t('home.responsible.p1',
                  'DermaCheckerBD is an experimental research prototype. It is not a medical device, not clinically validated, and not a substitute for professional dermatology evaluation.'),
            ),
            const SizedBox(height: 10),
            MedicalDisclaimer(
              text: t('home.responsible.p2',
                  "The model can be wrong even when it produces a high confidence score. Stability and multi-image agreement describe the model's behaviour, not whether the prediction is medically correct. If a lesion is changing, bleeding, growing, or otherwise concerning, please consult a qualified dermatologist promptly."),
            ),
          ]),
          _bgSoft(
            child: _section(context, children: [
              SectionHead(
                eyebrow: t('home.faq.eyebrow', 'FAQ'),
                eyebrowIcon: Icons.help_outline_rounded,
                title: t('home.faq.title', 'Common questions'),
              ),
              const SizedBox(height: 16),
              _faq(
                q: t('home.faq.q1', 'What image formats can I upload?'),
                a: t('home.faq.a1',
                    'JPG, PNG, and WEBP up to 10 MB. We recommend a well-lit close-up with the lesion centered. The Smart Photo Guide will warn you if the image looks blurry, dark, or off-angle before the prediction runs.'),
                initiallyOpen: true,
              ),
              _faq(
                q: t('home.faq.q2', 'What does the confidence score mean?'),
                a: t('home.faq.a2',
                    "The confidence is the model's max softmax probability for the top predicted class. A high number means the model is internally confident in its guess — it does NOT mean the guess is medically correct. Treat every prediction as unverified information."),
              ),
              _faq(
                q: t('home.faq.q3', 'Is my image sent to the chatbot?'),
                a: t('home.faq.a3',
                    "No. The floating chatbot only receives text. Image bytes are processed by the Django backend's model service and are not forwarded to the Gemini API unless you explicitly share a prediction summary in chat — and even then, only the text summary is sent, not the image."),
              ),
              _faq(
                q: t('home.faq.q4', 'Can DermaCheckerBD Diagnose Skin Cancer?'),
                a: t('home.faq.a4_intro',
                    'No. DermaCheckerBD is an AI-powered skin lesion analysis prototype designed to provide preliminary predictions and support medical review prioritization. It helps users understand AI-generated skin lesion predictions and organize cases that may require earlier medical attention. These predictions can assist in identifying cases for priority review, but they are not confirmed diagnoses and cannot determine a patient\u2019s actual medical urgency or treatment needs. Important: DermaCheckerBD does not replace a qualified dermatologist, professional medical advice, or clinical evaluation. If a skin lesion is changing, bleeding, or concerning, seek medical attention promptly, regardless of the AI prediction.'),
              ),
              const SizedBox(height: 24),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context, String Function(String, String) t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, DcColors.bgSoft],
          stops: [0.55, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: AppBadge(
              label: t('home.hero_badge', 'AI-ASSISTED SKIN LESION ANALYSIS'),
              icon: Icons.auto_awesome_outlined,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t('home.hero_title', 'A Smarter Way to'),
            style: DcType.heroTitle(),
          ),
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment(-1, -1),
              end: Alignment(1, 1),
              colors: [DcColors.primary, DcColors.secondary],
            ).createShader(bounds),
            child: Text(
              t('home.hero_title_accent', 'Understand Your Skin'),
              style: DcType.heroTitle(color: Colors.white),
            ),
          ),
          const SizedBox(height: 14),
          RichText(
            text: TextSpan(
              style: DcType.body(size: 15.5, color: DcColors.textMuted, height: 1.7),
              children: [
                TextSpan(text: t('home.hero_lead_prefix',
                    'DermaCheckerBD is an experimental research prototype that combines image-quality checks, prediction-stability analysis, and multi-image disagreement detection. It is ')),
                TextSpan(
                  text: t('home.hero_lead_bold', 'not a medical diagnosis'),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: DcColors.text),
                ),
                TextSpan(text: t('home.hero_lead_suffix',
                    ' and does not replace a dermatologist.')),
              ],
            ),
          ),
          const SizedBox(height: 18),
          DcButton.primary(
            label: t('home.hero_cta_scan', 'Start Skin Scan'),
            icon: Icons.center_focus_strong_outlined,
            expanded: true,
            onPressed: () => context.go(Routes.scan),
          ),
          const SizedBox(height: 12),
          DcButton.outline(
            label: t('home.hero_cta_how', 'Explore How It Works'),
            expanded: true,
            trailing: const Icon(Icons.chevron_right_rounded,
                size: 18, color: DcColors.primary),
            onPressed: () => context.push(Routes.howItWorks),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.shield_outlined,
                  size: 20, color: DcColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('home.hero_privacy',
                      'Privacy-respecting • Images are not sent to third-party LLMs by default'),
                  style: DcType.small(color: DcColors.textLight, weight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Five-slide animated feature carousel (replaces the single
          // scan-demo card): scan beam, quality check, analysis,
          // multi-image comparison, tracking.
          const HomeCarousel(),
        ],
      ),
    );
  }

  Widget _section(BuildContext context,
      {required List<Widget> children, EdgeInsets padding = const EdgeInsets.symmetric(vertical: 26)}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ).withPadding(padding),
    );
  }

  Widget _bgSoft({required Widget child}) {
    return Container(color: DcColors.bgSoft, width: double.infinity, child: child);
  }

  Widget _twoByTwo(Widget a, Widget b, Widget c, Widget d) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: c),
            const SizedBox(width: 12),
            Expanded(child: d),
          ],
        ),
      ],
    );
  }

  Widget _howStep(String num, String title, String desc) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DcRadii.lg),
        border: Border.all(color: DcColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment(-1, -1),
                end: Alignment(1, 1),
                colors: [DcColors.primary, DcColors.primaryDark],
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              num,
              style: DcType.heading(18,
                  weight: FontWeight.w800, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(title, style: DcType.h4()),
          const SizedBox(height: 6),
          Text(desc, style: DcType.small()),
        ],
      ),
    );
  }

  Widget _faq({required String q, required String a, bool initiallyOpen = false}) {
    return Builder(
      builder: (context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(DcRadii.md),
          border: Border.all(color: DcColors.border),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: initiallyOpen,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            title: Text(
              q,
              style: DcType.body(size: 15, weight: FontWeight.w600),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(a, style: DcType.small()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on Widget {
  Widget withPadding(EdgeInsets padding) => Padding(padding: padding, child: this);
}
