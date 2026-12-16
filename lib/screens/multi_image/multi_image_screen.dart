/// Multi-Image Disagreement — the website's /multi/ page: select 2–6 photos
/// of the same lesion, compare predictions, show agreement/modal class/
/// disagreeing images. Uses the backend extension endpoint which reuses
/// MultiImageService.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/app_models.dart';
import '../../providers/providers.dart';
import '../../services/ext_service.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/image_picker_bridge.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../navigation/app_router.dart';

class MultiImageScreen extends ConsumerStatefulWidget {
  const MultiImageScreen({super.key});

  @override
  ConsumerState<MultiImageScreen> createState() => _MultiImageScreenState();
}

class _MultiImageScreenState extends ConsumerState<MultiImageScreen> {
  List<String> _paths = [];
  bool _running = false;
  String? _error;
  MultiImageReport? _report;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  Future<void> _pick() async {
    final paths = await ImagePickerBridge().pickMultiple(context, max: 6);
    if (paths.isEmpty) return;
    setState(() {
      _paths = paths;
      _error = null;
      _report = null;
    });
  }

  Future<void> _compare() async {
    if (_paths.length < 2) {
      setState(() =>
          _error = _t('mi.choose_two', 'Please select at least 2 images to compare.'));
      return;
    }
    final auth = ref.read(authProvider);
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final report = await ref.read(extServiceProvider).compare(
            filePaths: _paths,
            token: auth.isAuthed ? auth.token : null,
          );
      setState(() {
        _report = report;
        _running = false;
      });
    } on ExtensionUnavailable {
      // Friendly, non-technical wording — no backend/module details.
      setState(() {
        _error = _t('ext.unavailable',
            'This feature is temporarily unavailable. Please try again in a little while.');
        _running = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _running = false;
      });
    } catch (_) {
      // Never leave the compare button stuck/disabled when something
      // unexpected fails (payload shape, decode, …).
      setState(() {
        _error = _t('app.mi.compare_failed',
            'The comparison could not be completed right now. Please try again.');
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final report = _report;

    return Scaffold(
      drawer: AppDrawer(current: Routes.multiImage),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('mi.title', 'Multi-Image Comparison')),
        actions: const [DcMenuButton()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppBadge(
              label: t('mi.eyebrow', 'Multi-Image Disagreement'),
              icon: Icons.layers_outlined,
            ),
            const SizedBox(height: 12),
            Text(
              t('app.mi.compare_photos', 'Compare predictions across photos'),
              style: DcType.h1(),
            ),
            const SizedBox(height: 8),
            Text(
              t('app.mi.subtitle',
                  'Upload 2-6 photos of the same lesion. The backend predicts each one and surfaces disagreement.'),
              style: DcType.small(),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DcColors.disclaimerBg,
                    borderRadius: BorderRadius.circular(DcRadii.md),
                    border: Border.all(color: DcColors.disclaimerBorder),
                  ),
                  child: Text(_error!,
                      style: DcType.small(color: DcColors.disclaimerText)),
                ),
              ),
            AppCard(
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(DcRadii.lg),
                    onTap: _pick,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 30, horizontal: 14),
                      decoration: BoxDecoration(
                        color: DcColors.bgSoft,
                        borderRadius: BorderRadius.circular(DcRadii.lg),
                        border: Border.all(
                          color: DcColors.borderStrong,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.layers_outlined,
                                size: 26, color: DcColors.primary),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t('mi.select_multiple',
                                'Select multiple images of the same lesion'),
                            style: DcType.body(
                                size: 15, weight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t('app.mi.drop_hint',
                                'JPG, PNG, WEBP · max 10 MB each · 2-6 images'),
                            style: DcType.small(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_paths.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (var i = 0; i < _paths.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: DcColors.primarySoft,
                                borderRadius:
                                    BorderRadius.circular(DcRadii.sm),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${i + 1}',
                                style: DcType.body(
                                    size: 13,
                                    weight: FontWeight.w700,
                                    color: DcColors.primaryDark),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                t('app.mi.image_selected', 'Image {n} selected')
                                    .replaceAll('{n}', '${i + 1}'),
                                style: DcType.small(),
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _paths.removeAt(i)),
                              icon: const Icon(Icons.close_rounded,
                                  size: 18, color: DcColors.danger),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                  DcButton.primary(
                    label: t('mi.compare', 'Compare predictions'),
                    icon: Icons.compare_rounded,
                    expanded: true,
                    onPressed:
                        (_paths.length >= 2 && !_running) ? _compare : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('mi.how_computed', 'How disagreement is computed'),
                      style: DcType.h5()),
                  const SizedBox(height: 8),
                  for (final line in [
                    t('mi.how_1', 'Each image is predicted separately — no averaging.'),
                    t('mi.how_2', 'The modal class is the most frequent top prediction.'),
                    t('mi.how_3', 'Agreement = percentage of images matching the modal class.'),
                    t('mi.how_4', 'Below 66% agreement the comparison is flagged as significant disagreement.'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.only(top: 7),
                            decoration: const BoxDecoration(
                              color: DcColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(line, style: DcType.small())),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (report != null) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  StatBlock(
                    uniform: true,
                    value: '${report.agreementPct.toStringAsFixed(0)}%',
                    label: t('mi.agreement', 'Agreement'),
                  ),
                  const SizedBox(width: 12),
                  StatBlock(
                    uniform: true,
                    value: report.modalClass.toUpperCase(),
                    label: t('mi.modal_class', 'Modal class'),
                    valueColor: DcColors.text,
                  ),
                  const SizedBox(width: 12),
                  StatBlock(
                    uniform: true,
                    value: '${report.disagreeingImages.length}',
                    label: t('mi.disagreeing', 'Disagreeing images'),
                    valueColor: report.disagreeingImages.isEmpty
                        ? DcColors.accent
                        : DcColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (final row in report.rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                row.fileName.isEmpty
                                    ? t('app.mi.image_n', 'Image {n}')
                                        .replaceAll('{n}', '${row.index + 1}')
                                    : row.fileName,
                                style: DcType.body(
                                    size: 14, weight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${row.className.toUpperCase()} · ${row.classNameResolved}',
                                style: DcType.xs(),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${t('mi.confidence', 'conf')} ${(row.confidence * 100).toStringAsFixed(1)}%',
                                style: DcType.xs(),
                              ),
                            ],
                          ),
                        ),
                        if (!row.agrees)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: DcColors.warning.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              t('mi.disagrees', 'disagrees'),
                              style: DcType.xs(
                                  color: const Color(0xFF92400E),
                                  weight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              if (report.recommendation.isNotEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('mi.recommendation', 'Recommendation'),
                          style: DcType.h5()),
                      const SizedBox(height: 6),
                      Text(report.recommendation, style: DcType.small()),
                    ],
                  ),
                ),
              if (report.significantDisagreement)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: MedicalDisclaimer(
                    boldPrefix: t('app.mi.significant_prefix',
                        'Significant disagreement:'),
                    text: t('app.mi.significant_body',
                        'the images produced different top classes. This does NOT auto-average predictions — recheck the photos and consider professional review.'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
