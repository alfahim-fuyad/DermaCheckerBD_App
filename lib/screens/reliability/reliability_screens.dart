/// AI Reliability Check + Reliability Dashboard.
///
/// The standalone check runs through the backend extension endpoint
/// (POST /api/ext/reliability/check/) which reuses the site's exact
/// ReliabilityService (skin gate + transforms). Every upload response also
/// embeds the same reliability_report, so the result page needs no extra
/// call. The dashboard computes the user's own stability stats from their
/// real saved prediction records (agreement across checks, like the web
/// dashboard) and shows the model's documented metrics.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/constants/app_constants.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/prediction_models.dart';
import '../../providers/providers.dart';
import '../../services/ext_service.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_page.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/upload_widgets.dart';
import '../../widgets/image_picker_bridge.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../navigation/app_router.dart';

class ReliabilityCheckScreen extends ConsumerStatefulWidget {
  const ReliabilityCheckScreen({super.key});

  @override
  ConsumerState<ReliabilityCheckScreen> createState() =>
      _ReliabilityCheckScreenState();
}

class _ReliabilityCheckScreenState
    extends ConsumerState<ReliabilityCheckScreen> {
  File? _file;
  bool _running = false;
  String? _error;
  Map<String, dynamic>? _report;

  Future<void> _pick() async {
    final picker = ImagePickerBridge();
    final path = await picker.pickFromGallery(context);
    if (path == null) return;
    setState(() {
      _file = File(path);
      _error = null;
      _report = null;
    });
  }

  Future<void> _run() async {
    final auth = ref.read(authProvider);
    if (_file == null) return;
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final data = await ref.read(extServiceProvider).reliabilityCheck(
            filePath: _file!.path,
            token: auth.isAuthed ? auth.token : null,
          );
      setState(() {
        _report = (data as Map).cast<String, dynamic>();
        _running = false;
      });
    } on ExtensionUnavailable {
      if (!mounted) return;
      setState(() {
        // Friendly, non-technical wording — no backend/module details.
        _error = T.of(context, 'ext.unavailable',
            'This feature is temporarily unavailable. Please try again in a little while.');
        _running = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _running = false;
      });
    } catch (_) {
      // Never leave the run button stuck when something unexpected fails
      // (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'app.rel.check_failed',
            'The reliability check could not be completed right now. Please try again.');
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final report = _report;

    return Scaffold(
      drawer: AppDrawer(current: Routes.reliability),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('rel.eyebrow', 'AI Reliability Check')),
        actions: const [DcMenuButton()],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppBadge(
                    label: t('rel.eyebrow', 'AI Reliability Check'),
                    icon: Icons.show_chart),
                const SizedBox(height: 12),
                Text(
                    t('app.rel.compare_title',
                        'Compare predictions across modified versions of your image'),
                    style: DcType.h1()),
                const SizedBox(height: 8),
                Text(
                  t('rd.stability_not_correctness',
                      'Stability describes the model, not medical correctness.'),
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
                      UploadArea(
                        icon: Icons.show_chart,
                        title: _file == null
                            ? t('rel.drop_text', 'Select an image to check')
                            : t('app.rel.image_ready', 'Image ready'),
                        subtitle: t('sc.upload_hint', 'JPG, PNG, WEBP · max 10 MB'),
                        hasFile: _file != null,
                        preview: _file != null
                            ? Image.file(_file!, fit: BoxFit.cover)
                            : null,
                        onTap: _pick,
                      ),
                      const SizedBox(height: 14),
                      DcButton.primary(
                        label: t('rel.run_check', 'Run reliability check'),
                        expanded: true,
                        onPressed:
                            (_file != null && !_running) ? _run : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('rel.what_checks', 'What is checked'),
                          style: DcType.h5()),
                      const SizedBox(height: 8),
                      Text(
                        '${t('app.rel.transforms', 'brightness ±15%, contrast ±15%, 5° rotation')}${kReliabilityTransforms.contains('mirror') ? ', mirror' : ''}',
                        style: DcType.small(),
                      ),
                      const SizedBox(height: 8),
                      MedicalDisclaimer(
                        text: t('rel.disclaimer',
                            'Agreement measures prediction stability across transforms. It does not tell you whether the prediction is medically correct.'),
                      ),
                    ],
                  ),
                ),
                if (report != null) ...[
                  const SizedBox(height: 20),
                  _ReliabilityReportView(report: report),
                ],
              ],
            ),
          ),
          if (_running && _file != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(DcRadii.xl),
                      boxShadow: DcShadows.xl,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(t('app.rel.running',
                            'Running the reliability check…')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders the reliability report JSON from the extension endpoint
/// (same shape as ReliabilityReport.as_dict()).
class _ReliabilityReportView extends StatelessWidget {
  const _ReliabilityReportView({required this.report});

  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final agreement = (report['agreement_pct'] as num?)?.toDouble() ?? 0;
    final stable = report['stable'] == true;
    final original = report['original'] as Map? ?? {};
    final originalConfidence =
        (((original['confidence'] as num?)?.toDouble() ?? 0) * 100)
            .toStringAsFixed(0);
    final variants = report['variants'] as List? ?? [];
    final flips = report['flipped_classes'] as List? ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            StatBlock(
              uniform: true,
              value: '${agreement.toStringAsFixed(0)}%',
              label: t('rel.stability', 'Stability'),
            ),
            const SizedBox(width: 12),
            StatBlock(
              uniform: true,
              value: '$originalConfidence%',
              label: t('rel.original_confidence', 'Original confidence'),
              valueColor: DcColors.text,
            ),
            const SizedBox(width: 12),
            StatBlock(
              uniform: true,
              value: '${flips.length}',
              label: t('rel.flipped_variants', 'Flipped variants'),
              valueColor: flips.isEmpty ? DcColors.accent : DcColors.warning,
            ),
          ],
        ),
        const SizedBox(height: 16),
        ResultBanner(
          category: (original['category'] ?? '').toString(),
          title:
              '${t('rel.original_prediction', 'Original prediction')}: ${(original['predicted_class'] ?? '').toString().toUpperCase()}',
          subtitle:
              '${t('rel.confidence', 'Confidence')} ${(((original['confidence'] as num?)?.toDouble() ?? 0) * 100).toStringAsFixed(1)}%',
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('rel.transform_results', 'Transform results'),
                  style: DcType.h5()),
              const SizedBox(height: 10),
              // Table header.
              Row(
                children: [
                  const Expanded(flex: 3, child: SizedBox()),
                  Expanded(
                      flex: 2,
                      child: Text(t('rel.matches', 'Same class?'),
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: DcColors.textMuted))),
                ],
              ),
              for (final v in variants)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          '${(v as Map)['description']}',
                          style: DcType.small(),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: v['prediction'] is Map &&
                                        v['prediction']['predicted_class'] ==
                                            original['predicted_class']
                                    ? const Color(0xFFDCFCE7)
                                    : DcColors.dangerSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                v['prediction'] is Map &&
                                        v['prediction']['predicted_class'] ==
                                            original['predicted_class']
                                    ? t('common.yes', 'Yes')
                                    : t('common.no', 'No'),
                                style: DcType.xs(
                                  color: v['prediction'] is Map &&
                                          v['prediction']['predicted_class'] ==
                                              original['predicted_class']
                                      ? DcColors.accent
                                      : DcColors.danger,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (v['prediction'] is Map)
                              Text(
                                '  ${(((v['prediction']['confidence'] as num?)?.toDouble() ?? 0) * 100).toStringAsFixed(0)}%',
                                style: DcType.xs(color: DcColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (!stable) ...[
                const SizedBox(height: 10),
                MedicalDisclaimer(
                  boldPrefix: t('app.rel.unstable_prefix',
                      'Unstable prediction:'),
                  text: t('app.rel.unstable_body',
                      'the top class changed under mild transforms. Treat this result with extra caution.'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Reliability dashboard — documented model metrics (from the backend's
/// CalibrationService constants) + the user's own saved-check stats
/// computed from real prediction records.
class ReliabilityDashboardScreen extends ConsumerStatefulWidget {
  const ReliabilityDashboardScreen({super.key});

  @override
  ConsumerState<ReliabilityDashboardScreen> createState() =>
      _ReliabilityDashboardScreenState();
}

class _ReliabilityDashboardScreenState
    extends ConsumerState<ReliabilityDashboardScreen> {
  List<PredictionRecord> _records = [];
  bool _loading = true;
  String? _error;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) {
      setState(() {
        _loading = false;
        _error = _t('app.rd.signin_required',
            'Sign in to see your saved stability checks.');
      });
      return;
    }
    try {
      final hist =
          await ref.read(predictionServiceProvider).history(token: auth.token!);
      setState(() {
        _records = hist.records;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the dashboard hanging on its spinner when something
      // unexpected fails (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = _t('app.rd.load_failed',
            'The reliability dashboard could not be loaded right now. Please try again.');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        // Drawer attached so the right-side menu button works on this
        // state too (same app bar as the loaded state below).
        drawer: AppDrawer(current: Routes.reliabilityDashboard),
        appBar: AppBar(
          leading: const DcBackLeading(),
          title: Text(t('rd.title', 'Reliability dashboard')),
          actions: const [DcMenuButton()],
        ),
        body: DcError(message: _error!, onRetry: _load),
      );
    }
    final withReliability =
        _records.where((r) => !r.reliabilityReport.isEmpty).toList();
    final avgAgreement = withReliability.isEmpty
        ? 0.0
        : withReliability
                .map((r) => r.reliabilityReport.agreementPct)
                .reduce((a, b) => a + b) /
            withReliability.length;
    final stableCount =
        withReliability.where((r) => r.reliabilityReport.stable).length;
    final series = withReliability
        .take(20)
        .toList()
        .reversed
        .map((r) => r.reliabilityReport.agreementPct)
        .toList();

    return Scaffold(
      drawer: AppDrawer(current: Routes.reliabilityDashboard),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('rd.title', 'Reliability dashboard')),
        actions: const [DcMenuButton()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Documented metrics.
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(
                              t('rd.documented_metrics',
                                  'Documented model metrics'),
                              style: DcType.h5())),
                      AppBadge(label: 'ResNet50 / HAM10000'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      StatBlock(
                          uniform: true,
                          value: '73.49%',
                          label: t('rd.test_accuracy', 'Test accuracy')),
                      const SizedBox(width: 12),
                      StatBlock(
                          uniform: true,
                          value: '61.67%',
                          label: t('rd.macro_f1', 'Macro F1'),
                          valueColor: DcColors.secondary),
                      const SizedBox(width: 12),
                      StatBlock(
                          uniform: true,
                          value: '95.77%',
                          label: t('rd.macro_auc', 'Macro AUC'),
                          valueColor: DcColors.accent),
                    ],
                  ),
                  const SizedBox(height: 14),
                  MedicalDisclaimer(
                    text: t('app.rd.metrics_note',
                        'These numbers come from the model\u2019s training pipeline as documented in the project README. They are not independently verified and do not establish clinical validity. ECE / Brier score require a labelled validation set and are not available yet.'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Own stability.
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('rd.saved_stability',
                      'Your saved prediction stability'),
                      style: DcType.h5()),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      StatBlock(
                          uniform: true,
                          value: '${withReliability.length}',
                          label: t('rd.saved_checks', 'Saved checks')),
                      const SizedBox(width: 12),
                      StatBlock(
                          uniform: true,
                          value: '${avgAgreement.toStringAsFixed(0)}%',
                          label: t('rd.average_agreement', 'Average agreement'),
                          valueColor: DcColors.secondary),
                      const SizedBox(width: 12),
                      StatBlock(
                          uniform: true,
                          value: '$stableCount',
                          label: t('rd.stable_predictions', 'Stable predictions'),
                          valueColor: DcColors.accent),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 180,
                    child: series.isEmpty
                        ? Center(
                            child: Text(
                                t('app.rd.no_chart_data',
                                    'No reliability data yet — run a scan or reliability check first.'),
                                style: const TextStyle(
                                    color: DcColors.textMuted)))
                        : LineChart(
                            LineChartData(
                              minY: 0,
                              maxY: 100,
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (v) => const FlLine(
                                  color: DcColors.border,
                                  strokeWidth: 1,
                                ),
                              ),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 30,
                                    getTitlesWidget: (v, meta) => Text(
                                      '${v.toInt()}%',
                                      style: DcType.xs(size: 10,
                                          color: DcColors.textMuted),
                                    ),
                                  ),
                                ),
                                bottomTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: [
                                    for (var i = 0; i < series.length; i++)
                                      FlSpot(i.toDouble(), series[i]),
                                  ],
                                  isCurved: true,
                                  barWidth: 2.5,
                                  color: DcColors.primary,
                                  dotData: const FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: DcColors.primary
                                        .withValues(alpha: 0.12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('app.rd.chart_note',
                        'Chart shows up to 20 checks. Agreement describes model stability, not correctness.'),
                    style: DcType.xs(color: DcColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Explainers (web dashboard cards).
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('rd.confidence_not_accuracy', 'Confidence ≠ accuracy'),
                      style: DcType.h5()),
                  const SizedBox(height: 6),
                  Text(
                    t('rd.confidence_body',
                        'The confidence score is the model\u2019s softmax probability for its top guess. A high number means internal certainty, not medical correctness.'),
                    style: DcType.small(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('rd.stability_not_correctness', 'Stability ≠ correctness'),
                      style: DcType.h5()),
                  const SizedBox(height: 6),
                  Text(
                    t('rd.stability_body',
                        'Agreement across mild transforms shows how consistent the model is on this image. A stable wrong answer is still wrong.'),
                    style: DcType.small(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
