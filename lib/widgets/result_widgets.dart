/// Disclaimer boxes, result banners, confidence bars, quality gauge and the
/// medical-disclaimer component — all colored from the website CSS.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

/// `.medical-disclaimer` — red/amber gradient box with the research notice.
class MedicalDisclaimer extends StatelessWidget {
  const MedicalDisclaimer({
    super.key,
    required this.text,
    this.variant = MedicalDisclaimerVariant.defaultDanger,
    this.boldPrefix,
  });

  final String text;
  final String? boldPrefix;
  final MedicalDisclaimerVariant variant;

  @override
  Widget build(BuildContext context) {
    final (bg1, bg2, border, textColor, strongColor) = switch (variant) {
      MedicalDisclaimerVariant.confidence => (
          DcColors.confWarnBg,
          DcColors.confWarnBg2,
          DcColors.confWarnBorder,
          DcColors.confWarnText,
          const Color(0xFF92400E),
        ),
      _ => (
          DcColors.disclaimerBg,
          DcColors.disclaimerBg2,
          DcColors.disclaimerBorder,
          DcColors.disclaimerText,
          DcColors.disclaimerStrong,
        ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-1, -1),
          end: Alignment(1, 1),
          colors: [bg1, bg2],
        ),
        borderRadius: BorderRadius.circular(DcRadii.md),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: strongColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: DcType.body(size: 13.5, color: textColor, height: 1.55),
                children: [
                  if (boldPrefix != null)
                    TextSpan(
                      text: '$boldPrefix ',
                      style: TextStyle(
                        color: strongColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  TextSpan(text: text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum MedicalDisclaimerVariant { defaultDanger, confidence }

/// `.result-banner` — benign (green) / malignant (red) / pre-malignant
/// (amber) / unknown gradient banner with icon circle.
class ResultBanner extends StatelessWidget {
  const ResultBanner({super.key, required this.category, this.title, this.subtitle});

  final String category;
  final String? title;
  final String? subtitle;

  (List<Color>, Color, Color, IconData) get palette {
    switch (category) {
      case 'malignant':
        return (
          [DcColors.bannerMalignantBg, DcColors.bannerMalignantBg2],
          DcColors.bannerMalignantBorder,
          DcColors.bannerMalignantText,
          Icons.warning_amber_rounded,
        );
      case 'pre malignant':
        return (
          [DcColors.bannerPremalignBg, DcColors.bannerPremalignBg2],
          DcColors.bannerPremalignBorder,
          DcColors.bannerPremalignText,
          Icons.error_outline_rounded,
        );
      case 'benign':
        return (
          [DcColors.bannerBenignBg, DcColors.bannerBenignBg2],
          DcColors.bannerBenignBorder,
          DcColors.bannerBenignText,
          Icons.check_circle_outline_rounded,
        );
      default:
        return (
          [DcColors.bgSoft, DcColors.bgSoft],
          DcColors.border,
          DcColors.text,
          Icons.help_outline_rounded,
        );
    }
  }

  String get defaultTitle {
    switch (category) {
      case 'malignant':
        return 'Malignant category';
      case 'pre malignant':
        return 'Pre-malignant category';
      case 'benign':
        return 'Benign category';
      default:
        return 'Uncertain category';
    }
  }

  @override
  Widget build(BuildContext context) {
    final (colors, border, text, icon) = palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-1, -1),
          end: Alignment(1, 1),
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(DcRadii.md),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: text),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? defaultTitle,
                  style: DcType.body(
                    size: 15,
                    weight: FontWeight.w800,
                    color: text,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: DcType.small(color: text),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.conf-bar` — 8px track with teal→blue gradient fill (600ms ease).
class ConfidenceBar extends StatelessWidget {
  const ConfidenceBar({
    super.key,
    required this.value,
    this.height = 8,
    this.trackColor = DcColors.bgSoft,
    this.solidFirst = false,
  });

  /// 0..1 or 0..100.
  final double value;
  final double height;
  final Color trackColor;
  final bool solidFirst;

  @override
  Widget build(BuildContext context) {
    // clamp() returns `num` statically — FractionallySizedBox.widthFactor
    // needs a double (Dart 3 has no implicit num→double downcast).
    final pct =
        (value <= 1.0 ? value : value / 100).clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(color: trackColor),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: pct,
              child: Container(
                decoration: BoxDecoration(
                  gradient: solidFirst
                      ? null
                      : const LinearGradient(
                          colors: [DcColors.primary, DcColors.secondary],
                        ),
                  color: solidFirst ? DcColors.reportTeal : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Probability row: mono code + name + % + gradient track.
class ProbabilityRow extends StatelessWidget {
  const ProbabilityRow({
    super.key,
    required this.code,
    required this.name,
    required this.value,
    this.isTop = false,
  });

  final String code;
  final String name;
  final double value;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                code.toUpperCase(),
                style: TextStyle(
                  fontFamily: DcType.monoFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: DcColors.reportTealDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: DcType.xs(color: DcColors.reportInkSoft),
                ),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  fontFamily: DcType.monoFamily,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: DcColors.reportInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ConfidenceBar(
            value: value,
            height: 7,
            trackColor: DcColors.reportTrack,
            solidFirst: isTop,
          ),
        ],
      ),
    );
  }
}

/// Quality gauge — 60px conic ring with the score inside (result page).
class QualityGauge extends StatelessWidget {
  const QualityGauge({super.key, required this.score, required this.pass});

  final double score;
  final bool pass;

  @override
  Widget build(BuildContext context) {
    final color = pass ? const Color(0xFF31947A) : const Color(0xFFC08355);
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          startAngle: -1.5708,
          endAngle: 2 * 3.141592653589793 - 1.5708,
          transform: const GradientRotation(0),
          colors: [
            color,
            color,
            DcColors.reportTrack,
            DcColors.reportTrack,
          ],
          stops: [
            0,
            // clamp() yields `num` — LinearGradient.stops is List<double>.
            (score / 100).clamp(0.0, 1.0).toDouble(),
            (score / 100).clamp(0.0, 1.0).toDouble(),
            1,
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 47,
        height: 47,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: score.round().toString(),
                style: TextStyle(
                  fontFamily: DcType.monoFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: DcColors.reportTealDark,
                ),
              ),
              TextSpan(
                text: '/100',
                style: DcType.xs(color: DcColors.reportMuted, size: 9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quality check icon (pass/fail circles) used in photo-guide lists.
class QualityCheckIcon extends StatelessWidget {
  const QualityCheckIcon({super.key, required this.passed});

  final bool passed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: passed ? const Color(0xFFDCFCE7) : DcColors.dangerSoft,
        shape: BoxShape.circle,
      ),
      child: Icon(
        passed ? Icons.check : Icons.close,
        size: 14,
        color: passed ? DcColors.accent : DcColors.danger,
      ),
    );
  }
}
