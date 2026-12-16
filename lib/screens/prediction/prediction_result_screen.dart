/// Prediction result — the website's report page (predictor-result.css
/// theme): eyebrow + reference meta, image card, summary card (category
/// chip, class code, confidence, probabilities, doughnut), quality card
/// (gauge + checks), reliability card, limitations, action row.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/prediction_models.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../services/guest_pdf_service.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';

class PredictionResultScreen extends ConsumerStatefulWidget {
  const PredictionResultScreen({super.key, required this.referenceId});

  final String referenceId;

  @override
  ConsumerState<PredictionResultScreen> createState() =>
      _PredictionResultScreenState();
}

class _PredictionResultScreenState extends ConsumerState<PredictionResultScreen> {
  PredictionRecord? _record;
  bool _loading = true;
  bool _deleting = false;
  bool _downloading = false;
  bool _guest = false;
  String? _error;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  @override
  void initState() {
    super.initState();
    // Post-frame: the guest branch translates the expired-state message via
    // AppI18n, and inherited-widget lookups are not allowed in initState.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) {
      // Guest Mode — the temporary record lives ONLY in the in-memory
      // guest session (nothing was saved on the server, so /api/predictions/
      // cannot serve it). If the app restarted, the result is gone.
      final guest = ref.read(guestSessionProvider);
      final record = guest.getById(widget.referenceId);
      if (record != null) {
        setState(() {
          _record = record;
          _guest = true;
          _loading = false;
          _error = null;
        });
      } else {
        setState(() {
          _loading = false;
          _error = T.of(context, 'guest.expired',
              'This temporary result is no longer available. Guest Mode keeps results only while the app is open — analyze the image again, or sign in so results are saved to your account.');
        });
      }
      return;
    }
    try {
      final record = await ref
          .read(predictionServiceProvider)
          .detail(token: auth.token!, referenceId: widget.referenceId);
      if (!mounted) return;
      setState(() {
        _record = record;
        _guest = false;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the spinner running on an unexpected failure.
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'app.result.not_found',
            'Prediction not found.');
        _loading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    final auth = ref.read(authProvider);
    setState(() => _downloading = true);
    try {
      final String path;
      if (_guest) {
        // Guest Mode — temporary download: the PDF is generated on the
        // device from the in-memory record and saved to the OS temp dir.
        // Nothing is uploaded, synced or stored beyond the temp file.
        path = await GuestPdfService.generate(
          _record!,
          imagePath: _record!.localImagePath,
        );
      } else {
        path = await ref.read(pdfServiceProvider).download(
              token: auth.token!,
              path: '/api/predictions/${widget.referenceId}/pdf/',
              fileName: 'dermacheckerbd_${widget.referenceId}.pdf',
            );
      }
      if (mounted) {
        setState(() => _downloading = false);
        context.openPdf(
          path,
          _t('app.result.appbar_ref', 'Prediction {id}')
              .replaceAll('{id}', widget.referenceId),
        );
      }
    } on ApiException catch (e) {
      setState(() => _downloading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    } catch (_) {
      setState(() => _downloading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(T.of(context, 'result.pdf_unexpected',
                'The PDF could not be prepared right now. Please try again.')),
          ),
        );
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('app.history.delete_title', 'Delete this prediction?')),
        content: Text(_t('app.result.delete_body',
            'The saved image and record will be permanently removed from your history.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: Text(_t('result.delete', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final auth = ref.read(authProvider);
    setState(() => _deleting = true);
    try {
      await ref.read(predictionServiceProvider).delete(
            token: auth.token!,
            referenceId: widget.referenceId,
          );
      if (mounted) context.go(Routes.history);
    } on ApiException catch (e) {
      setState(() => _deleting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(leading: const DcBackLeading()),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || _record == null) {
      final isGuestExpired = _guest || !ref.read(authProvider).isAuthed;
      return Scaffold(
        appBar: AppBar(leading: const DcBackLeading()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? t('app.result.not_found', 'Prediction not found.'),
                    style: DcType.small(color: DcColors.danger),
                    textAlign: TextAlign.center),
                if (isGuestExpired) ...[
                  const SizedBox(height: 16),
                  DcButton.primary(
                    label: T.of(context, 'nav.sign_in', 'Sign In'),
                    onPressed: () => context.go(Routes.login),
                  ),
                  const SizedBox(height: 10),
                  DcButton.outline(
                    label: T.of(context, 'guest.new_scan', 'New scan'),
                    onPressed: () => context.go(Routes.scan),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    final r = _record!;

    return Scaffold(
      backgroundColor: DcColors.reportCanvas,
      appBar: AppBar(
        backgroundColor: DcColors.reportCanvas,
        // Explicit back arrow: pops the pushed result route, or goes Home
        // when the result was opened as the only stack entry.
        leading: const DcBackLeading(),
        iconTheme: const IconThemeData(color: DcColors.reportInk),
        title: Text(
            t('app.result.appbar_ref', 'Prediction {id}')
                .replaceAll('{id}', r.referenceId),
            style: DcType.h5(color: DcColors.reportInk)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Eyebrow + meta + toolbar.
            Text(
                _guest
                    ? T.of(context, 'guest.result_eyebrow',
                        'TEMPORARY ANALYSIS · GUEST MODE · NOT SAVED')
                    : '${t('result.eyebrow', 'SAVED ANALYSIS')} · ${t('result.single_image', 'SINGLE IMAGE')}',
                style: DcType.eyebrow(
                    color: _guest ? const Color(0xFFB45309) : DcColors.reportTeal,
                    size: 11)),
            const SizedBox(height: 6),
            Text(t('result.title', 'Prediction result'),
                style: DcType.h1(color: DcColors.reportInk)),
            const SizedBox(height: 4),
            Text(
              '${t('result.reference', 'Reference')} ${r.referenceId} · ${Fmt.dateTime(r.createdAt)}',
              style: DcType.xs(color: DcColors.reportMuted),
            ),
            const SizedBox(height: 14),
            // Guest Mode: temporary-result notice + sign-in CTA.
            if (_guest)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bolt_outlined,
                              size: 18, color: Color(0xFFB45309)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              T.of(context, 'guest.result_banner_title',
                                  'Temporary result — Guest Mode'),
                              style: DcType.small(
                                weight: FontWeight.w700,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        T.of(context, 'guest.result_banner_body',
                            'This result is NOT saved to any history. It disappears when you close the app. Sign in to save results, use the tracker and keep reports.'),
                        style: DcType.xs(color: const Color(0xFF92400E)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DcButton.primary(
                              label: T.of(
                                  context, 'guest.sign_in_save', 'Sign in to save'),
                              onPressed: () => context.push(Routes.login),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: DcButton.primary(
                    label: _downloading
                        ? T.of(context, 'guest.pdf_preparing', 'Preparing…')
                        : (_guest
                            ? T.of(context, 'guest.pdf_temp',
                                'Download PDF (temporary)')
                            : t('result.download_pdf', 'Download PDF')),
                    icon: Icons.picture_as_pdf_outlined,
                    onPressed: _downloading ? null : _downloadPdf,
                  ),
                ),
                // The Delete action belongs to saved records only — guest
                // results have nothing to delete on any server.
                if (!_guest) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: DcButton(
                      variant: 'outlineDanger',
                      label: _deleting
                          ? t('app.result.deleting', 'Deleting…')
                          : t('result.delete', 'Delete'),
                      icon: Icons.delete_outline_rounded,
                      onPressed: _deleting ? null : _delete,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),

            // Hero grid: image card + summary card.
            _ReportCard(
              heading: t('app.result.analysis_image', 'Analysis image'),
              chip: _qualityChip(r),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    height: 280,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0EF),
                      borderRadius: BorderRadius.circular(DcRadii.md),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _recordImage(r),
                  ),
                  const SizedBox(height: 8),
                  Text(t('result.private_image', 'Private analysis image'),
                      style: DcType.xs(color: DcColors.reportMuted)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _SummaryCard(record: r),
            const SizedBox(height: 14),

            // Wrong-input warning (amber) if present.
            if (r.wrongInputReport.warning.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8ED),
                    border: Border.all(color: const Color(0xFFF0D9BD)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    r.wrongInputReport.warning,
                    style: DcType.small(color: const Color(0xFF82572F)),
                  ),
                ),
              ),

            // Quality + reliability evidence — stacked (each card needs the
            // full report width to stay readable on a phone).
            _QualityCard(record: r),
            const SizedBox(height: 14),
            _ReliabilityCard(record: r),
            const SizedBox(height: 14),

            // Important limitations.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3F1),
                border: Border.all(color: const Color(0xFFF0C8C3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('result.important_limitations',
                          'Important limitations'),
                      style: DcType.h5(color: const Color(0xFF7F302D))),
                  const SizedBox(height: 6),
                  Text(
                    t('result.limitations_p1',
                        'This experimental research prototype is not a medical diagnostic tool. The model can be wrong even when confidence and stability are high.'),
                    style: DcType.small(color: const Color(0xFF76413E)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t('result.limitations_p2',
                        'Consult a qualified dermatologist for assessment. If a lesion is changing, bleeding, growing, or painful, do not delay professional care based on this result.'),
                    style: DcType.small(color: const Color(0xFF76413E)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Bottom actions.
            Text(t('result.next_steps_aria', 'Next steps'),
                style: DcType.h5(color: DcColors.reportInk)),
            const SizedBox(height: 10),
            DcButton.primary(
              label: t('result.analyze_another', 'Analyze another image'),
              icon: Icons.center_focus_strong_outlined,
              expanded: true,
              onPressed: () => context.go(Routes.scan),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DcButton.outline(
                    label: t('result.disease_details', 'Disease details'),
                    icon: Icons.menu_book_outlined,
                    onPressed: () =>
                        context.push('/library/${r.predictedClass}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DcButton.outline(
                    label: t('result.reliability_check', 'Reliability'),
                    icon: Icons.show_chart,
                    onPressed: () => context.push(Routes.reliability),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DcButton.outline(
              label: t('result.compare_images', 'Compare images'),
              icon: Icons.layers_outlined,
              expanded: true,
              onPressed: () => context.push(Routes.multiImage),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordImage(PredictionRecord r) {
    final auth = ref.read(authProvider);
    // Guest Mode: the analyzed photo was never uploaded to storage — render
    // the local picked file instead of a server image URL.
    final localPath = r.localImagePath;
    if (localPath != null && localPath.isNotEmpty) {
      final f = File(localPath);
      if (f.existsSync()) {
        return Image.file(f, fit: BoxFit.cover);
      }
    }
    if (r.imageUrl.isEmpty) return const SizedBox.shrink();
    final url = absolutizeUrl(r.imageUrl, ref.read(apiClientProvider).dio.options.baseUrl);
    if (url.startsWith('http')) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        headers: {'Authorization': 'Token ${auth.token}'},
        errorBuilder: (_, __, ___) => Container(
          color: DcColors.reportInk,
          alignment: Alignment.center,
          child: const Icon(Icons.image_not_supported_outlined,
              color: Colors.white38, size: 36),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget? _qualityChip(PredictionRecord r) {
    if (r.qualityReport.isEmpty) return null;
    final q = r.qualityReport;
    return _ReportChip(
      label: q.suitable
          ? _t('app.result.chip_quality_suitable', 'QUALITY {n} · SUITABLE')
              .replaceAll('{n}', '${q.overallScore.round()}')
          : _t('app.result.chip_quality_check', 'QUALITY {n} · CHECK')
              .replaceAll('{n}', '${q.overallScore.round()}'),
      color: q.suitable ? DcColors.reportChipPass : DcColors.reportChipCaution,
      bg: q.suitable ? DcColors.reportChipPassBg : DcColors.reportWarningSoft,
    );
  }
}

// ------------------------------------------------------------- report cards

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.heading, required this.child, this.chip});

  final String heading;
  final Widget child;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DcRadii.md),
        border: Border.all(color: DcColors.reportLine),
        boxShadow: const [
          BoxShadow(color: Color(0x0B173447), offset: Offset(0, 5), blurRadius: 20),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  style: DcType.h5(color: DcColors.reportInk),
                ),
              ),
              if (chip != null) chip!,
            ],
          ),
          const SizedBox(height: 4),
          Container(height: 1, color: DcColors.reportLine, margin: const EdgeInsets.only(bottom: 12)),
          child,
        ],
      ),
    );
  }
}

class _ReportChip extends StatelessWidget {
  const _ReportChip({required this.label, required this.color, required this.bg});

  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: DcType.bodyFamily,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.record});

  final PredictionRecord record;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final r = record;
    final isLowConfidence = r.confidence < 0.5;
    final isMalignant = r.category == 'malignant' || r.category == 'pre malignant';
    final probs = kOrderedProbabilities(r);

    return _ReportCard(
      heading: t('app.result.prediction_heading', 'Prediction'),
      chip: CategoryChip(category: r.category),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r.predictedClass.toUpperCase(),
            style: DcType.heading(30,
                weight: FontWeight.w700,
                color: DcColors.reportInk,
                letterSpacing: -0.06),
          ),
          Text(
            r.predictedName,
            style: DcType.h4(color: DcColors.reportInk),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.confidencePct(r.confidence),
                style: TextStyle(
                  fontFamily: DcType.monoFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: DcColors.reportTealDark,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  t('result.model_confidence', 'MODEL CONFIDENCE'),
                  style: DcType.xs(
                    color: DcColors.reportMuted,
                    weight: FontWeight.w800,
                  ).copyWith(fontSize: 9.5, letterSpacing: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F8F7),
              border: const Border(
                left: BorderSide(color: Color(0xFF87B9B2), width: 3),
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              t('result.confidence_note',
                  'Confidence is the model\u2019s softmax probability — a stability signal, not a correctness score.'),
              style: DcType.xs(color: const Color(0xFF536D78), size: 11.5),
            ),
          ),
          if (isLowConfidence) ...[
            const SizedBox(height: 10),
            MedicalDisclaimer(
              variant: MedicalDisclaimerVariant.confidence,
              boldPrefix:
                  t('result.low_confidence_title', 'Low confidence:'),
              text: t('result.low_confidence_recommendation',
                  'this prediction is uncertain. Consider a clearer photo or professional review.'),
            ),
          ],
          if (isMalignant) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3F1),
                border: Border.all(color: const Color(0xFFF0C8C3)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                t('app.result.malignant_review',
                    'Professional review recommended — this class is in the malignant / pre-malignant group.'),
                style: DcType.small(color: const Color(0xFF7F302D),
                    weight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(t('result.seven_class_probs', 'Seven-class probabilities'),
              style: DcType.body(size: 14, weight: FontWeight.w700,
                  color: DcColors.reportInk)),
          const SizedBox(height: 6),
          for (var i = 0; i < probs.length; i++)
            ProbabilityRow(
              code: probs[i].key,
              name: kHamClassNames[probs[i].key] ?? probs[i].key,
              value: probs[i].value,
              isTop: i == 0,
            ),
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            width: double.infinity,
            // Doughnut with the top class summarised in the empty center.
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 55,
                    sections: probs
                        .map(
                          (e) => PieChartSectionData(
                            value: e.value <= 0 ? 0.005 : e.value,
                            color:
                                kClassChartColors[e.key] ?? DcColors.primary,
                            radius: 34,
                            showTitle: false,
                          ),
                        )
                        .toList(),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      probs.first.key.toUpperCase(),
                      style: DcType.heading(
                        18,
                        weight: FontWeight.w800,
                        color: DcColors.reportInk,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      (probs.first.value * 100).toStringAsFixed(1),
                      style: TextStyle(
                        fontFamily: DcType.monoFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DcColors.reportTealDark,
                      ),
                    ),
                    Text(
                      t('result.model_confidence', 'MODEL CONFIDENCE'),
                      style: DcType.xs(
                        color: DcColors.reportMuted,
                        weight: FontWeight.w800,
                        size: 7.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              for (final p in probs)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: kClassChartColors[p.key] ?? DcColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${p.key.toUpperCase()} ${(p.value * 100).toStringAsFixed(1)}%',
                      style: DcType.xs(color: DcColors.reportInk, size: 10.5),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Analysis engine line — friendly label, no raw technical value.
          if (record.backend.isNotEmpty)
            Text(
              '${t('result.inference_backend', 'AI model')}: '
              '${record.backend.replaceAll('_', ' ').replaceAll('-', ' ')}',
              style: DcType.xs(color: const Color(0xFF829198), size: 11),
            ),
        ],
      ),
    );
  }
}

class _QualityCard extends StatelessWidget {
  const _QualityCard({required this.record});

  final PredictionRecord record;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final q = record.qualityReport;
    if (q.isEmpty) {
      return _ReportCard(
        heading: t('result.image_quality', 'Image quality'),
        child: Text(t('app.result.no_quality',
            'No quality report was produced for this image.'),
            style: DcType.xs(color: DcColors.reportMuted)),
      );
    }
    return _ReportCard(
      heading: t('result.image_quality', 'Image quality'),
      chip: _ReportChip(
        label: q.suitable
            ? t('pg.suitable', 'SUITABLE')
            : t('pg.not_suitable', 'CAUTION'),
        color: q.suitable ? DcColors.reportChipPass : DcColors.reportChipCaution,
        bg: q.suitable ? DcColors.reportChipPassBg : DcColors.reportWarningSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              QualityGauge(score: q.overallScore, pass: q.suitable),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  q.suitable
                      ? t('result.quality_passed_status',
                          'The image passed the quality checks.')
                      : t('result.quality_attention_status',
                          'Some checks failed — see the suggestions below.'),
                  style: DcType.small(color: DcColors.reportInkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final check in q.checks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  QualityCheckIcon(passed: check.passed),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(check.label,
                            style: DcType.xs(
                                color: DcColors.reportInk,
                                weight: FontWeight.w700,
                                size: 11.5)),
                        Text(check.message,
                            style: DcType.xs(
                                color: DcColors.reportMuted, size: 10.5)),
                        if (check.suggestion.isNotEmpty)
                          Text(check.suggestion,
                              style: DcType.xs(
                                  color: DcColors.reportWarning, size: 10.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            t('result.quality_footnote',
                'This score is a heuristic, not a medical suitability certificate.'),
            style: DcType.xs(color: DcColors.reportMuted, size: 10.5),
          ),
        ],
      ),
    );
  }
}

class _ReliabilityCard extends StatelessWidget {
  const _ReliabilityCard({required this.record});

  final PredictionRecord record;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final rel = record.reliabilityReport;
    if (rel.isEmpty) {
      return _ReportCard(
        heading: t('result.prediction_stability', 'Prediction stability'),
        child: Text(t('app.result.no_stability',
            'No stability report was produced for this image.'),
            style: DcType.xs(color: DcColors.reportMuted)),
      );
    }
    return _ReportCard(
      heading: t('result.prediction_stability', 'Prediction stability'),
      chip: _ReportChip(
        label: rel.stable
            ? t('result.stable', 'STABLE')
            : t('result.unstable', 'UNSTABLE'),
        color: rel.stable ? DcColors.reportChipPass : DcColors.reportChipCaution,
        bg: rel.stable ? DcColors.reportChipPassBg : DcColors.reportWarningSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${rel.agreementPct.toStringAsFixed(0)}%',
            style: TextStyle(
              fontFamily: DcType.monoFamily,
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: DcColors.reportTealDark,
            ),
          ),
          const SizedBox(height: 6),
          ConfidenceBar(
            value: rel.agreementPct,
            height: 6,
            trackColor: DcColors.reportTrack,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                    label: t('result.original_confidence', 'Original confidence'),
                    value: Fmt.confidencePct(rel.original.confidence)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                    label: t('result.variants_tested', 'Variants tested'),
                    value: '${rel.variants.length}'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                    label: t('result.class_changes', 'Class changes'),
                    value: '${rel.flippedClasses.length}'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (rel.flippedClasses.isEmpty)
            Text(
              t('result.consistent_note',
                  'The top class stayed consistent across all mild transforms.'),
              style: DcType.xs(color: DcColors.reportMuted, size: 11),
            )
          else
            for (final flip in rel.flippedClasses)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '${flip.transform} → ${flip.className.toUpperCase()}',
                  style: DcType.xs(color: DcColors.reportWarning, size: 11),
                ),
              ),
          const SizedBox(height: 6),
          Text(
            t('result.stability_footnote',
                'Agreement describes model stability, not accuracy or medical correctness.'),
            style: DcType.xs(color: DcColors.reportMuted, size: 10.5),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF9),
        border: Border.all(color: DcColors.reportLine),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: DcType.monoFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DcColors.reportInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: DcType.xs(color: DcColors.reportMuted, size: 9.5),
          ),
        ],
      ),
    );
  }
}

// kOrderedProbabilities + kClassOrder moved to core/utils/formatters.dart
// (shared with the Guest Mode PDF report generator).
