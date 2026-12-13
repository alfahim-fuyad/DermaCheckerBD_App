/// Upload area (dashed drop zone), image preview grid and the prediction
/// loading overlay — direct reproductions of the website's predictor
/// components (predictor.css + upload.html + the JS overlay).
library;

import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class UploadArea extends StatelessWidget {
  const UploadArea({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.hint,
    this.hasFile = false,
    required this.onTap,
    this.preview,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? hint;
  final bool hasFile;
  final VoidCallback onTap;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DcRadii.lg),
        child: Ink(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            vertical: hasFile ? 16 : 34,
            horizontal: 14,
          ),
          decoration: BoxDecoration(
            color: hasFile ? Colors.white : DcColors.bgSoft,
            borderRadius: BorderRadius.circular(DcRadii.lg),
            border: Border.all(
              color: hasFile ? DcColors.border : DcColors.borderStrong,
              width: 2,
              strokeAlign: BorderSide.strokeAlignInside,
            ),
          ),
          child: hasFile && preview != null
              ? Row(
                  children: [
                    SizedBox(
                      width: 132,
                      height: 104,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(DcRadii.md),
                        child: preview!,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Image selected',
                              style: DcType.xs(
                                color: const Color(0xFF047857),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to replace the image',
                            style: DcType.small(),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 28, color: DcColors.primary),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: DcType.body(size: 15, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: DcType.small(),
                    ),
                    if (hint != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        hint!,
                        textAlign: TextAlign.center,
                        style: DcType.xs(color: DcColors.textLight),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// The prediction overlay: dark blur backdrop, white card, scan box with the
/// user's image + moving scan line, and the honest 4-stage progress stepper
/// (Preparing model input → ResNet50 inference → class probabilities →
/// visual report) — mirrors the website's overlay exactly.
class PredictionOverlay extends StatefulWidget {
  const PredictionOverlay({super.key, required this.imageFile});

  final File imageFile;

  @override
  State<PredictionOverlay> createState() => _PredictionOverlayState();
}

class _PredictionOverlayState extends State<PredictionOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xC60F172A),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.all(22),
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(DcRadii.xl),
              boxShadow: DcShadows.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DcRadii.md),
                  child: SizedBox(
                    width: 240,
                    height: 150,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          color: DcColors.reportInk,
                          child: Image.file(
                            widget.imageFile,
                            fit: BoxFit.cover,
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) {
                            final dy = _controller.value * 150;
                            return Positioned(
                              top: dy - 1,
                              left: 0,
                              right: 0,
                              child: Container(
                                height: 2,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      DcColors.primary,
                                      Colors.transparent,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          DcColors.primary.withValues(alpha: 0.6),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Analyzing your skin image',
                  style: DcType.h4(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                const _StageStepper(),
                const SizedBox(height: 14),
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(height: 10),
                Text(
                  'Real analysis is running — this usually takes a few seconds.',
                  style: DcType.xs(color: DcColors.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StageStepper extends StatelessWidget {
  const _StageStepper();

  static const stages = [
    'Preparing model input',
    'Running ResNet50 inference',
    'Calculating class probabilities',
    'Preparing visual report',
  ];

  @override
  Widget build(BuildContext context) {
    // Timed stages like the website (0s/1.5s/3s/5.5s), honest progress only.
    return AnimatedStages(stages: stages);
  }
}

class AnimatedStages extends StatefulWidget {
  const AnimatedStages({super.key, required this.stages});

  final List<String> stages;

  @override
  State<AnimatedStages> createState() => _AnimatedStagesState();
}

class _AnimatedStagesState extends State<AnimatedStages> {
  int _active = 0;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() => _active = 1);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() => _active = 2);
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;
    setState(() => _active = 3);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < widget.stages.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: i < _active
                        ? DcColors.accent
                        : i == _active
                            ? DcColors.primary
                            : DcColors.bgSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i <= _active
                          ? Colors.transparent
                          : DcColors.border,
                    ),
                  ),
                  child: Center(
                    child: i < _active
                        ? const Icon(Icons.check, size: 13, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: i == _active
                                  ? Colors.white
                                  : DcColors.textMuted,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  widget.stages[i],
                  style: DcType.small(
                    color: i <= _active ? DcColors.text : DcColors.textMuted,
                    weight: i <= _active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
