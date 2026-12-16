/// Customize & Enhance Image — the app's twin of the website's /quality/
/// customizer: brightness & contrast sliders (real pixel processing, not
/// visual filters), side-by-side Original vs Enhanced preview, before/after
/// statistics, honest unfixable-issue notes, plus "Download Enhanced Image"
/// and "Run Prediction on This Image" (the ENHANCED image is what gets
/// submitted to the Django prediction API).
///
/// Shown below the Image Quality Report on the Smart Photo Guide screen —
/// including when the report says "Not suitable": brightness/contrast can
/// genuinely improve exposure, and the user decides what to do next with
/// honest information (the real backend checks re-run on submission).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../core/i18n/app_i18n.dart';
import '../core/network/api_exception.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../models/prediction_models.dart';
import '../navigation/app_router.dart';
import '../providers/providers.dart';
import '../services/ext_service.dart';
import '../services/image_enhancer_service.dart';
import 'dc_button.dart';
import 'dc_cards.dart';

class CustomizeEnhanceSection extends ConsumerStatefulWidget {
  const CustomizeEnhanceSection({
    super.key,
    required this.originalFile,
    required this.sourceName,
    this.report,
  });

  final File originalFile;

  /// Basename (without extension) used for the downloaded / submitted
  /// file — the website appends "-customized.jpg" the same way.
  final String sourceName;

  /// The quality report shown above this section (kept untouched); used
  /// for the honest "what enhancement can and cannot fix" notes.
  final QualityReport? report;

  @override
  ConsumerState<CustomizeEnhanceSection> createState() =>
      _CustomizeEnhanceSectionState();
}

class _CustomizeEnhanceSectionState
    extends ConsumerState<CustomizeEnhanceSection> {
  static const int _previewMaxSize = 1024;

  double _brightness = 100;
  double _contrast = 100;
  bool _processing = false;
  bool _exporting = false;
  ImageStats? _statsBefore;
  EnhancedImage? _enhanced;
  Timer? _debounce;
  String? _error;

  String _t(String k, String v) => T.of(context, k, v);

  String get _fileNameStem {
    final base = widget.sourceName
        .replaceAll(RegExp(r'[\\/]'), '_')
        .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$', multiLine: true), '');
    return base.isEmpty ? 'skin-image' : base;
  }

  @override
  void initState() {
    super.initState();
    _computeInitialStats();
  }

  @override
  void didUpdateWidget(covariant CustomizeEnhanceSection old) {
    super.didUpdateWidget(old);
    // A new photo was selected upstream — reset adjustments and stats.
    if (old.originalFile.path != widget.originalFile.path) {
      _brightness = 100;
      _contrast = 100;
      _enhanced = null;
      _error = null;
      _computeInitialStats();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _computeInitialStats() async {
    try {
      final bytes = await widget.originalFile.readAsBytes();
      final stats = await ImageEnhancerService.stats(bytes);
      if (!mounted) return;
      setState(() => _statsBefore = stats);
    } catch (_) {
      // Stats are informational; the section still works without them.
    }
  }

  void _onSliderChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), _processPreview);
  }

  /// Real pixel processing at preview scale — instant visual updates.
  Future<void> _processPreview() async {
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final bytes = await widget.originalFile.readAsBytes();
      final enhanced = await ImageEnhancerService.process(
        bytes: bytes,
        brightnessPercent: _brightness,
        contrastPercent: _contrast,
        fileNameStem: _fileNameStem,
        maxWidth: _previewMaxSize,
      );
      if (!mounted) return;
      setState(() {
        _enhanced = enhanced;
        _processing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _t('pg.enhance.process_failed',
            'The adjustments could not be applied to this image. Try milder values or another photo.');
        _processing = false;
      });
    }
  }

  void _reset() {
    setState(() {
      _brightness = 100;
      _contrast = 100;
    });
    _onSliderChanged();
  }

  /// Full-resolution processing of the CURRENT slider values — used for
  /// both download and prediction (the enhanced image is what gets used).
  Future<File?> _exportFullRes() async {
    setState(() => _exporting = true);
    try {
      final bytes = await widget.originalFile.readAsBytes();
      final enhanced = await ImageEnhancerService.process(
        bytes: bytes,
        brightnessPercent: _brightness,
        contrastPercent: _contrast,
        fileNameStem: _fileNameStem,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${enhanced.fileName}');
      await file.writeAsBytes(enhanced.jpegBytes);
      return file;
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _t('pg.enhance.export_failed',
              'The enhanced image could not be prepared. Try again.');
        });
      }
      return null;
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _download() async {
    final file = await _exportFullRes();
    if (file == null || !mounted) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final saved = File('${docs.path}/${_fileNameStem}-customized.jpg');
      await file.copy(saved.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: DcColors.primaryDark,
        content: Text(
          _t('pg.enhance.saved', 'Enhanced image saved as {name}.')
              .replaceAll('{name}', saved.path.split('/').last),
          style: DcType.small(color: Colors.white),
        ),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          file.path,
          style: DcType.small(color: Colors.white),
        ),
      ));
    }
  }

  /// Runs the prediction pipeline on the ENHANCED image — the same flow
  /// as the Scan tab (logged-in: saved via /api/predictions/upload/;
  /// Guest Mode: temporary via the backend extension), but with the
  /// customized JPEG instead of the original file.
  Future<void> _runPrediction() async {
    final auth = ref.read(authProvider);
    final file = await _exportFullRes();
    if (file == null || !mounted) return;

    setState(() {
      _error = null;
      _exporting = true;
    });
    try {
      final PredictionRecord record;
      if (auth.isAuthed) {
        record = await ref.read(predictionServiceProvider).upload(
              token: auth.token!,
              filePath: file.path,
              imageName: _fileNameStem,
            );
      } else {
        var guest = await ref.read(extServiceProvider).guestPredict(
              filePath: file.path,
              imageName: _fileNameStem,
            );
        guest = guest.copyWith(localImagePath: file.path);
        ref.read(guestSessionProvider.notifier).add(guest);
        record = guest;
      }
      if (!mounted) return;
      setState(() => _exporting = false);
      context.push('/result/${record.referenceId}', extra: record);
    } on ExtensionUnavailable {
      if (!mounted) return;
      setState(() => _exporting = false);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_t('guest.unavailable_title',
              'Guest Mode isn’t available right now')),
          content: Text(_t(
              'guest.unavailable_body',
              'Temporary (guest) analysis could not be started at the moment. '
              'Sign in to run the full analysis — results are saved to your account.')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(_t('common.cancel', 'Cancel')),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(Routes.login);
              },
              child: Text(_t('nav.sign_in', 'Sign In')),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _error = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _error = _t('pg.enhance.predict_failed',
            'The prediction could not be started on the enhanced image. Please try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final enhanced = _enhanced;
    final before = _statsBefore;
    final customized = _brightness != 100 || _contrast != 100;
    final report = widget.report;
    final hasUnfixable = report?.checks
            .any((c) => !c.passed && (c.name == 'resolution' || c.name == 'blur')) ??
        false;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: DcColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.tune_rounded,
                    color: DcColors.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('pg.enhance.title', 'Customize & Enhance Image'),
                  style: DcType.h5(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t('pg.enhance.instructions',
                'Adjust brightness and contrast with the sliders — the enhanced preview updates instantly with real pixel processing. The original image is always preserved, and the enhanced version is what gets downloaded and analyzed.'),
            style: DcType.xs(color: DcColors.textMuted),
          ),
          const SizedBox(height: 14),

          // Side-by-side Original | Enhanced preview (stacks stay side by
          // side even on narrow phones; each keeps a square box).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _previewTile(
                label: t('pg.enhance.original', 'Original Image'),
                child: Image.file(
                  widget.originalFile,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(Icons.broken_image_outlined,
                        size: 28, color: DcColors.textMuted),
                  ),
                ),
              )),
              const SizedBox(width: 10),
              Expanded(child: _previewTile(
                label: t('pg.enhance.enhanced', 'Enhanced Preview'),
                child: enhanced != null
                    ? Image.memory(
                        enhanced.jpegBytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.auto_fix_high_rounded,
                              size: 26, color: DcColors.textMuted),
                          const SizedBox(height: 6),
                          Text(
                            customized
                                ? t('pg.enhance.working', 'Processing…')
                                : t('pg.enhance.no_change',
                                    'At 100% the enhanced preview matches the original.'),
                            textAlign: TextAlign.center,
                            style: DcType.xs(color: DcColors.textMuted),
                          ),
                        ],
                      ),
              )),
            ],
          ),
          if (_processing) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  t('pg.enhance.processing',
                      'Applying real pixel adjustments…'),
                  style: DcType.xs(),
                ),
              ],
            ),
          ],

          const SizedBox(height: 6),
          _slider(
            label: t('pg.enhance.brightness', 'Brightness'),
            icon: Icons.brightness_6_outlined,
            value: _brightness,
            onChanged: (v) {
              setState(() => _brightness = v);
              _onSliderChanged();
            },
          ),
          _slider(
            label: t('pg.enhance.contrast', 'Contrast'),
            icon: Icons.contrast_rounded,
            value: _contrast,
            onChanged: (v) {
              setState(() => _contrast = v);
              _onSliderChanged();
            },
          ),
          const SizedBox(height: 8),
          DcButton.outline(
            label: t('pg.enhance.reset', 'Reset Adjustments'),
            icon: Icons.restart_alt_rounded,
            expanded: true,
            onPressed: customized ? _reset : null,
          ),

          if (before != null && enhanced != null) ...[
            const SizedBox(height: 16),
            Text(
              t('pg.enhance.stats_title',
                  'Image statistics (preview scale)'),
              style: DcType.body(size: 13.5, weight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _statsTable(before, enhanced.stats),
          ],

          const SizedBox(height: 14),
          Text(
            t('pg.enhance.ops_title', 'Applicable preprocessing operations'),
            style: DcType.body(size: 13.5, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, note, fixable)
                  in ImageEnhancerService.operations)
                _opChip(name, note, fixable),
            ],
          ),

          // Honest handling of low-quality images: enhancement helps
          // exposure, never resolution/sharpness — and the backend re-runs
          // its real checks when the enhanced image is submitted.
          if (hasUnfixable) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DcColors.disclaimerBg,
                borderRadius: BorderRadius.circular(DcRadii.md),
                border: Border.all(color: DcColors.disclaimerBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: DcColors.reportWarning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t('pg.enhance.unfixable',
                          'This photo has resolution or sharpness problems that brightness and contrast cannot fix. You can still improve the exposure below — for a better result, re-shoot the photo steady and close up. The full quality checks re-run automatically on the enhanced image when you run the prediction.'),
                      style: DcType.xs(color: DcColors.disclaimerText),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (report != null && !report.suitable) ...[
            const SizedBox(height: 10),
            Text(
              t('pg.enhance.still_not_suitable',
                  'Note: enhancing does not automatically make a poor-quality image “suitable” — judge the result from the re-run checks and your own eyes.'),
              style: DcType.xs(color: DcColors.textMuted),
            ),
          ],

          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: DcType.small(color: DcColors.danger)),
          ],
          const SizedBox(height: 16),
          DcButton.primary(
            label: t('pg.enhance.run_prediction',
                'Run Prediction on This Image'),
            icon: Icons.play_arrow_rounded,
            expanded: true,
            onPressed: _exporting ? null : _runPrediction,
          ),
          const SizedBox(height: 8),
          DcButton.outline(
            label: t('pg.enhance.download', 'Download Enhanced Image'),
            icon: Icons.download_rounded,
            expanded: true,
            onPressed: _exporting ? null : _download,
          ),
          if (_exporting) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  t('pg.enhance.exporting',
                      'Preparing the full-resolution enhanced image…'),
                  style: DcType.xs(),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewTile({required String label, required Widget child}) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(DcRadii.md),
          child: Container(
            width: double.infinity,
            height: 150,
            color: DcColors.bgSoft,
            child: child,
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: DcType.xs(weight: FontWeight.w700),
            textAlign: TextAlign.center),
      ],
    );
  }

  Widget _slider({
    required String label,
    required IconData icon,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: DcColors.primary),
        const SizedBox(width: 8),
        SizedBox(
          width: 78,
          child: Text(label, style: DcType.small(weight: FontWeight.w700)),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: 0,
            max: 200,
            divisions: 200,
            activeColor: DcColors.primary,
            label: '${value.round()}%',
            onChanged: onChanged,
          ),
        ),
        Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: DcColors.primarySoft,
            borderRadius: BorderRadius.circular(DcRadii.sm),
          ),
          child: Text(
            '${value.round()}%',
            style: DcType.xs(
                weight: FontWeight.w700, color: DcColors.primaryDark),
          ),
        ),
      ],
    );
  }

  Widget _statsTable(ImageStats before, ImageStats after) {
    String t(String k, String v) => T.of(context, k, v);
    Widget row(String label, String a, String b) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(label, style: DcType.xs()),
              ),
              Expanded(
                flex: 2,
                child: Text(a,
                    style: DcType.xs(weight: FontWeight.w600),
                    textAlign: TextAlign.right),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  b,
                  style: DcType.xs(
                      weight: FontWeight.w700, color: DcColors.primaryDark),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DcColors.bgSoft,
        borderRadius: BorderRadius.circular(DcRadii.md),
        border: Border.all(color: DcColors.border),
      ),
      child: Column(
        children: [
          row(
            t('pg.enhance.stat_brightness', 'Mean brightness'),
            before.brightnessLabel,
            after.brightnessLabel,
          ),
          row(
            t('pg.enhance.stat_contrast', 'Contrast (std dev)'),
            before.contrastLabel,
            after.contrastLabel,
          ),
          row(
            t('pg.enhance.stat_clipping', 'Clipped pixels'),
            before.clippingLabel,
            after.clippingLabel,
          ),
          row(
            t('pg.enhance.stat_resolution', 'Resolution'),
            before.resolutionLabel,
            after.resolutionLabel,
          ),
          row(
            t('pg.enhance.stat_size', 'File size'),
            before.sizeLabel,
            after.sizeLabel,
          ),
        ],
      ),
    );
  }

  Widget _opChip(String name, String note, bool fixable) {
    // Bounded width: inside a Wrap children get unbounded constraints, so a
    // long "name — note" text would run off the right edge of the screen.
    // The cap (screen minus page + card + chip padding) lets the text wrap
    // inside the pill instead of being clipped.
    final maxChipWidth = MediaQuery.sizeOf(context).width - 72;
    return Container(
      constraints: BoxConstraints(maxWidth: maxChipWidth),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fixable ? DcColors.primarySoft : DcColors.disclaimerBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: fixable ? DcColors.primary : DcColors.disclaimerBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            fixable
                ? Icons.check_circle_outline_rounded
                : Icons.do_not_disturb_on_outlined,
            size: 14,
            color: fixable ? DcColors.primaryDark : DcColors.reportWarning,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text('$name — $note', style: DcType.xs()),
          ),
        ],
      ),
    );
  }
}
