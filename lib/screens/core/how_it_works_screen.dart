/// How It Works — the website's 8-step walkthrough with the site's own
/// figures, pills and notes (templates/core/how_it_works.html).
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return Scaffold(
      drawer: AppDrawer(current: Routes.howItWorks),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('nav.how_it_works', 'How It Works')),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: t('app.hiw.badge', 'Workflow'), icon: Icons.map_outlined),
          const SizedBox(height: 12),
          Text(t('hiw.timeline.title', 'Walk through the full workflow'),
              style: DcType.h1()),
          const SizedBox(height: 8),
          Text(
            t('app.hiw.sub',
                'From photo to tracked follow-up — every step keeps the user in the loop about what the model can and cannot do.'),
            style: DcType.small(),
          ),
          const SizedBox(height: 18),
          _step(
            context,
            num: '01',
            pill: t('nav.features.smart_photo_guide', 'Smart Photo Guide'),
            image: 'assets/images/hiw_1.jpg',
            title: t('app.hiw.s1.title', 'Upload & photo guide'),
            body: t('app.hiw.s1.body',
                'Take or choose a photo. The Smart Photo Guide checks sharpness (Laplacian variance), brightness, exposure, framing and skin plausibility before any prediction runs.'),
            chips: [
              t('app.chip_sharpness', 'Sharpness'),
              t('app.chip_brightness', 'Brightness'),
              t('app.chip_exposure', 'Exposure'),
              t('app.chip_framing', 'Framing'),
              t('app.chip_skin', 'Skin check'),
            ],
          ),
          _step(
            context,
            num: '02',
            pill: t('nav.features.skin_image_prediction', 'Skin Image Prediction'),
            image: 'assets/images/hiw_2.jpg',
            title: t('app.hiw.s2.title', 'Skin / non-skin gate + prediction'),
            body: t('app.hiw.s2.body',
                'A skin/non-skin classifier rejects non-skin uploads first, then the fine-tuned ResNet50 model classifies the lesion into the seven HAM10000 classes with a confidence score.'),
          ),
          _step(
            context,
            num: '03',
            pill: t('app.hiw.s3.pill', 'Result report'),
            image: 'assets/images/hiw_3.jpg',
            title: t('app.hiw.s3.title', 'Review the visual report'),
            body: t('app.hiw.s3.body',
                'See the predicted class, confidence, seven-class probabilities, image-quality checks and clear limitations — plus the research disclaimer on every result.'),
          ),
          _step(
            context,
            num: '04·05',
            pill: t('app.hiw.s4.pill', 'Reliability'),
            image: 'assets/images/hiw_4.jpg',
            title: t('app.hiw.s4.title', 'Prediction stability & comparison'),
            body: t('app.hiw.s4.body',
                'The model re-predicts on mildly transformed versions of your image (brightness ±15%, contrast ±15%, 5° rotation) and reports agreement. Multi-image comparison surfaces disagreement across several photos of the same lesion.'),
            optionalSub: t('app.hiw.s4.opt',
                'Optional: compare 2–6 photos of the same lesion.'),
            image2: 'assets/images/hiw_5.jpg',
          ),
          _step(
            context,
            num: '06',
            pill: t('app.hiw.s5.pill', 'Assistant'),
            image: 'assets/images/hiw_6.jpg',
            title: t('app.hiw.s5.title', 'AI assistant'),
            body: t('app.hiw.s5.body',
                'The AI assistant (Assistant tab) explains terms, confidence and limitations in English or Bangla. It never diagnoses and never receives your image bytes.'),
          ),
          _step(
            context,
            num: '07',
            pill: t('app.follow_up', 'Follow-up'),
            image: 'assets/images/hiw_7.jpg',
            title: t('app.hiw.s6.title', 'Lesion follow-up tracker'),
            body: t('app.hiw.s6.body',
                'Save lesion photos with dates and notes, review the timeline, compare first vs latest photos side by side, and export a PDF summary. Private to your account.'),
          ),
          _step(
            context,
            num: '08',
            pill: t('nav.doctor_panel', 'Doctor Panel'),
            image: 'assets/images/hiw_8.jpg',
            title: t('app.hiw.s7.title', 'Medical priority queue (web)'),
            body: t('app.hiw.s7.body',
                'Authorized doctors and administrators review follow-up cases, update status and generate serial reports on the website. The panel is staff-only.'),
          ),
          const SizedBox(height: 20),
          MedicalDisclaimer(
            boldPrefix: t('common.medical_disclaimer_title', 'Important:'),
            text: t('app.hiw.disclaimer',
                'DermaCheckerBD is experimental, is not medically validated, and is not a medical device. It cannot replace professional dermatology evaluation. Photo comparisons can be affected by lighting, distance, angle, and scale. If a lesion is changing, bleeding, growing, or painful, consult a qualified dermatologist promptly.'),
          ),
          const SizedBox(height: 18),
          Center(
            child: DcButton.primary(
              label: t('app.hiw.cta', 'Try the upload'),
              icon: Icons.center_focus_strong_outlined,
              onPressed: () => context.go(Routes.scan),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _step(
    BuildContext context, {
    required String num,
    required String pill,
    required String image,
    required String title,
    required String body,
    List<String> chips = const [],
    String? optionalSub,
    String? image2,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment(-1, -1),
                    end: Alignment(1, 1),
                    colors: [DcColors.primary, DcColors.primaryDark],
                  ),
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: DcShadows.md,
                ),
                alignment: Alignment.center,
                child: Text(
                  num,
                  style: DcType.heading(
                    num.length > 2 ? 13 : 17,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: DcColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    pill.toUpperCase(),
                    style: DcType.xs(
                        color: DcColors.primaryDark, weight: FontWeight.w700)
                        .copyWith(letterSpacing: 0.5, fontSize: 10.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(DcRadii.lg),
            child: Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                border: Border.all(color: DcColors.border),
                borderRadius: BorderRadius.circular(DcRadii.lg),
                color: const Color(0xFFF1F5F9),
              ),
              width: double.infinity,
              child: Image.asset(image, fit: BoxFit.contain),
            ),
          ),
          if (image2 != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(DcRadii.lg),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 220),
                decoration: BoxDecoration(
                  border: Border.all(color: DcColors.border),
                  borderRadius: BorderRadius.circular(DcRadii.lg),
                  color: const Color(0xFFF1F5F9),
                ),
                width: double.infinity,
                child: Image.asset(image2, fit: BoxFit.contain),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(title, style: DcType.h3()),
          const SizedBox(height: 6),
          Text(body, style: DcType.small()),
          if (optionalSub != null) ...[
            const SizedBox(height: 8),
            Text(optionalSub,
                style: DcType.xs(color: DcColors.secondary,
                    weight: FontWeight.w600)),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: DcColors.bgSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: DcColors.border),
                    ),
                    child: Text(c, style: DcType.xs()),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
