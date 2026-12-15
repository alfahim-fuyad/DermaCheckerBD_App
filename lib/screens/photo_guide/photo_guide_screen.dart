/// Smart Photo Guide — the website's /quality/ page: upload → quality check
/// via the backend extension (reusing ImageQualityService) → report with
/// pass/fail checks, score, optional enhancement. Falls back to a guide-only
/// mode (what we check + disclaimer) when the extension is not deployed.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/prediction_models.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../services/ext_service.dart';
import '../../services/local_quality_service.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/image_picker_bridge.dart';
import '../../widgets/customize_enhance_section.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';

class PhotoGuideScreen extends ConsumerStatefulWidget {
  const PhotoGuideScreen({super.key});

  @override
  ConsumerState<PhotoGuideScreen> createState() => _PhotoGuideScreenState();
}

class _PhotoGuideScreenState extends ConsumerState<PhotoGuideScreen> {
  File? _file;
  bool _running = false;
  String? _error;
  bool _extensionMissing = false;
  QualityReport? _report;

  Future<void> _pick() async {
    final path = await ImagePickerBridge().pickFromGallery(context);
    if (path == null) return;
    _usePath(path);
  }

  Future<void> _pickCamera() async {
    final path = await ImagePickerBridge().pickWithCamera(context);
    if (path == null) return;
    _usePath(path);
  }

  /// Shared entry for both pick paths — resets any previous report and
  /// starts the on-page quality check. Never navigates: the checker is a
  /// standalone page that shows its results here.
  void _usePath(String path) {
    setState(() {
      _file = File(path);
      _error = null;
      _report = null;
      _extensionMissing = false;
    });
    _check();
  }

  /// Clears the selected photo and every result (fresh start).
  void _clear() {
    setState(() {
      _file = null;
      _error = null;
      _report = null;
      _extensionMissing = false;
      _running = false;
    });
  }

  Future<void> _check() async {
    final auth = ref.read(authProvider);
    if (_file == null) return;
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final data = await ref.read(extServiceProvider).qualityCheck(
            filePath: _file!.path,
            token: auth.isAuthed ? auth.token : null,
          );
      final parsed =
          QualityReport.fromJson((data as Map?)?['quality_report']);
      if (parsed.isEmpty) {
        // The endpoint answered but returned no usable quality_report
        // (different payload shape / partial deployment). Falling through
        // to the on-device check beats showing a dead screen with no
        // report at all.
        throw ExtensionUnavailable('empty quality_report payload');
      }
      setState(() {
        _report = parsed;
        _running = false;
      });
    } on ExtensionUnavailable {
      // The backend extension is not deployed — run the same heuristic
      // checks ON-DEVICE so the guide still produces a real report.
      try {
        final report = await LocalQualityService.check(_file!.path);
        if (!mounted) return;
        setState(() {
          _report = report;
          _extensionMissing = true;
          _running = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _extensionMissing = true;
          _error = T.of(context, 'pg.local_failed',
              'Could not analyse this image on the device. Try another photo.');
          _running = false;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _running = false;
      });
    } catch (_) {
      // Any other failure (unreadable file, unexpected payload shape) —
      // never leave the spinner running.
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'pg.check_failed',
            'The quality check could not be completed. Please try again.');
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final report = _report;

    return Scaffold(
      drawer: AppDrawer(current: Routes.photoGuide),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('pg.title', 'Image quality checker')),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(
              label: t('pg.eyebrow', 'Smart Photo Guide'),
              icon: Icons.image_outlined),
          const SizedBox(height: 12),
          Text(
            t('pg.title', 'Image quality checker'),
            style: DcType.h1(),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MedicalDisclaimer(text: _error!),
            ),
          if (_extensionMissing)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('pg.what_we_check', 'What we check'),
                        style: DcType.h5()),
                    const SizedBox(height: 10),
                    for (final line in [
                      t('pg.check_blur', 'Sharpness / blur (Laplacian variance)'),
                      t('pg.check_brightness', 'Brightness (mean luminance)'),
                      t('pg.check_exposure',
                          'Exposure (clipping in shadows / highlights)'),
                      t('pg.check_aspect', 'Aspect ratio & framing'),
                      t('pg.check_skin',
                          'Skin plausibility (skin-tone pixel ratio)'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check_circle_outline_rounded,
                                size: 16, color: DcColors.accent),
                            const SizedBox(width: 8),
                            Expanded(child: Text(line, style: DcType.small())),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      t('app.pg.note',
                          'The backend extension for the live quality check is not deployed yet, so this report was computed on your device with the same heuristics (sharpness, brightness, exposure, framing, skin plausibility). The Scan flow always runs the real backend checks automatically.'),
                      style: DcType.xs(),
                    ),
                    // No "run the full analysis" redirect here — this page
                    // is a standalone quality checker; prediction stays in
                    // the Scan tab and the explicit report action below.
                  ],
                ),
              ),
            ),
          AppCard(
            child: Column(
              children: [
                InkWell(
                  // Re-picking while a check is running would start a
                  // second concurrent check — disable until done.
                  onTap: _running ? null : _pick,
                  borderRadius: BorderRadius.circular(DcRadii.lg),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 26),
                    decoration: BoxDecoration(
                      color: DcColors.bgSoft,
                      borderRadius: BorderRadius.circular(DcRadii.lg),
                      border: Border.all(
                          color: DcColors.borderStrong, width: 2),
                    ),
                    child: _file == null
                        ? Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.add_photo_alternate_outlined,
                                    size: 26, color: DcColors.primary),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                t('pg.drop_text', 'Select an image to check'),
                                style: DcType.body(
                                    size: 15, weight: FontWeight.w700),
                              ),
                              Text(
                                  t('pg.drop_hint', 'JPG, PNG, WEBP · max 10 MB'),
                                  style: DcType.small()),
                            ],
                          )
                        : ClipRRect(
                            borderRadius:
                                BorderRadius.circular(DcRadii.md),
                            child: SizedBox(
                              height: 200,
                              // A corrupt/unsupported file must not crash
                              // the preview — show a friendly message and
                              // let the user pick another photo.
                              child: Image.file(
                                _file!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                        Icons.broken_image_outlined,
                                        size: 34,
                                        color: DcColors.textMuted),
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16),
                                      child: Text(
                                        t('pg.image_error',
                                            'This image could not be displayed. Please choose another photo.'),
                                        textAlign: TextAlign.center,
                                        style: DcType.small(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_file == null)
                  DcButton.outline(
                    label: t('pg.camera', 'Use camera'),
                    icon: Icons.photo_camera_outlined,
                    expanded: true,
                    onPressed: _running ? null : _pickCamera,
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: DcButton.outline(
                          label: t('pg.change_photo', 'Change photo'),
                          icon: Icons.image_outlined,
                          onPressed: _running ? null : _pick,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DcButton.outline(
                          label: t('pg.camera', 'Camera'),
                          icon: Icons.photo_camera_outlined,
                          onPressed: _running ? null : _pickCamera,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: t('pg.remove_photo', 'Remove photo'),
                        onPressed: _running ? null : _clear,
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: DcColors.danger),
                      ),
                    ],
                  ),
                if (_running) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(t('pg.preparing', 'Checking quality…')),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (report != null && !report.isEmpty) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(t('pg.quality_report', 'Quality report'),
                            style: DcType.h5()),
                      ),
                      QualityGauge(
                        score: report.overallScore,
                        pass: report.suitable,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    report.suitable
                        ? t('app.pg.suitable_msg',
                            'Suitable — this image passed the quality checks.')
                        : t('app.pg.notsuitable_msg',
                            'Not suitable — see the failed checks below.'),
                    style: DcType.small(
                        weight: FontWeight.w700,
                        color: report.suitable
                            ? DcColors.accent
                            : DcColors.danger),
                  ),
                  const SizedBox(height: 12),
                  for (final check in report.checks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          QualityCheckIcon(passed: check.passed),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  check.label,
                                  style: DcType.body(
                                      size: 13.5,
                                      weight: FontWeight.w700),
                                ),
                                Text(check.message,
                                    style: DcType.xs()),
                                if (check.suggestion.isNotEmpty)
                                  Text(
                                    check.suggestion,
                                    style: DcType.xs(
                                        color: DcColors.reportWarning),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (report.suitable) ...[
                    const SizedBox(height: 6),
                    DcButton.primary(
                      label: t('pg.run_prediction', 'Continue to prediction'),
                      icon: Icons.arrow_forward_rounded,
                      expanded: true,
                      onPressed: () => context.go(Routes.scan),
                    ),
                  ],
                ],
              ),
            ),
          ],
          // Customize & Enhance — the website's image customizer, available
          // for EVERY checked photo (suitable or not): brightness/contrast
          // sliders with real pixel processing, before/after statistics,
          // then download or run the prediction on the enhanced image.
          if (_file != null && report != null && !report.isEmpty) ...[
            const SizedBox(height: 16),
            CustomizeEnhanceSection(
              originalFile: _file!,
              sourceName: _file!.path.split('/').last,
              report: report,
            ),
          ],
          const SizedBox(height: 14),
          MedicalDisclaimer(
            text: t('pg.disclaimer',
                'The quality score is a heuristic, not a medical suitability certificate.'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
