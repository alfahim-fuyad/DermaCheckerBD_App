/// Cards, badges, chips and stat blocks replicating .app-card,
/// .app-card-feature, .app-badge, .stat-block and .class-code-badge.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

/// `.app-card` — white, 1px border, radius 18, padding 24 (mobile 17.6/12).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.borderRadius = DcRadii.lg,
    this.gradient,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double borderRadius;
  final Gradient? gradient;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: Ink(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? DcColors.bgCard : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor ?? DcColors.border),
            boxShadow: DcShadows.sm.map((s) => BoxShadow(
                  color: s.color,
                  offset: s.offset,
                  blurRadius: s.blurRadius,
                )).toList(),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// `.app-card-feature` — gradient surface, hover top bar + feature-icon tile.
class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.onTap,
    this.linkLabel,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;
  final String? linkLabel;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, DcColors.bgSoft],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: DcColors.primarySoft,
              borderRadius: BorderRadius.circular(DcRadii.md),
            ),
            child: Icon(icon, color: DcColors.primary, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: DcType.body(size: 15.5, weight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: DcType.small(),
          ),
          if (linkLabel != null) ...[
            const SizedBox(height: 10),
            // Link affordance row — bolder than a bare caption and paired
            // with a chevron so the tappable destination is obvious on
            // mobile (the whole card is the tap target).
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    linkLabel!,
                    style: DcType.body(
                      size: 14,
                      weight: FontWeight.w700,
                      color: DcColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: DcColors.primary),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// `.app-badge` — primary-soft pill, uppercase 700, ls 0.06em.
class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.label,
    this.icon,
    this.color = DcColors.primaryDark,
    this.background = DcColors.primarySoft,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      // Long eyebrow labels (localised text) must scale down inside the
      // pill instead of overflowing it on narrow screens.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
            ],
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontFamily: DcType.bodyFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.class-code-badge` — mono code with category-scoped colors.
class ClassCodeBadge extends StatelessWidget {
  const ClassCodeBadge({super.key, required this.code, this.category});

  final String code;
  final String? category;

  (Color, Color, Color) get colors {
    switch (category) {
      case 'malignant':
        return (const Color(0xFF991B1B), const Color(0xFFFEE2E2), const Color(0xFFFECACA));
      case 'pre malignant':
        return (const Color(0xFF854D0E), const Color(0xFFFEF3C7), const Color(0xFFFDE68A));
      default:
        return (const Color(0xFF166534), const Color(0xFFDCFCE7), const Color(0xFFBBF7D0));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (text, bg, border) = colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        code.toUpperCase(),
        style: TextStyle(
          fontFamily: DcType.monoFamily,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: text,
        ),
      ),
    );
  }
}

/// Category pill used on history rows / result header.
class CategoryChip extends StatelessWidget {
  const CategoryChip({super.key, required this.category});

  final String category;

  (Color, Color) get colors {
    switch (category) {
      case 'malignant':
        return (const Color(0xFFFDF2F2), const Color(0xFFDC2626));
      case 'pre malignant':
        return (const Color(0xFFFFFBEB), const Color(0xFFB45309));
      case 'benign':
        return (const Color(0xFFF0FDF4), const Color(0xFF16A34A));
      default:
        return (DcColors.bgSoft, DcColors.textMuted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, text) = colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: text.withValues(alpha: 0.25)),
      ),
      child: Text(
        category,
        style: DcType.xs(color: text, weight: FontWeight.w700),
      ),
    );
  }
}

/// `.stat-block` — soft block with big value + uppercase label.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.value,
    required this.label,
    this.valueColor = DcColors.primary,
    this.flex = 1,
    this.uniform = false,
  });

  final String value;
  final String label;
  final Color valueColor;
  final int flex;

  /// Fixed value/label heights so every block on a screen renders at the
  /// SAME size regardless of label wrapping (labels next to each other
  /// otherwise produce 1-line and 2-line cards of different heights).
  /// Default (false) keeps the original content-driven height.
  final bool uniform;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: DcColors.bgSoft,
          borderRadius: BorderRadius.circular(DcRadii.md),
          border: Border.all(color: DcColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Three-across stat rows get ~80px of content width per block
            // on a phone — scale the value down to fit instead of letting
            // the fixed heading size clip ("87/100" at 26px overflows).
            if (uniform)
              SizedBox(
                height: 27,
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: DcType.heading(
                      22,
                      weight: FontWeight.w800,
                      color: valueColor,
                    ),
                  ),
                ),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: DcType.heading(
                    22,
                    weight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ),
            SizedBox(height: uniform ? 4 : 2),
            if (uniform)
              SizedBox(
                height: 34,
                width: double.infinity,
                child: Text(
                  label.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DcType.xs(
                    color: DcColors.textMuted,
                    weight: FontWeight.w700,
                  ).copyWith(letterSpacing: 0.6, fontSize: 10.5),
                ),
              )
            else
              Text(
                label.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DcType.xs(
                  color: DcColors.textMuted,
                  weight: FontWeight.w700,
                ).copyWith(letterSpacing: 0.6, fontSize: 10.5),
              ),
          ],
        ),
      ),
    );
  }
}

/// Section head: eyebrow badge + big title + lead paragraph.
class SectionHead extends StatelessWidget {
  const SectionHead({
    super.key,
    this.eyebrow,
    this.eyebrowIcon,
    required this.title,
    this.lead,
    this.center = false,
  });

  final String? eyebrow;
  final IconData? eyebrowIcon;
  final String title;
  final String? lead;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final align = center ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    return Column(
      crossAxisAlignment: align,
      children: [
        if (eyebrow != null)
          AppBadge(label: eyebrow!, icon: eyebrowIcon),
        if (eyebrow != null) const SizedBox(height: 12),
        Text(
          title,
          textAlign: center ? TextAlign.center : null,
          style: DcType.sectionTitle(),
        ),
        if (lead != null) ...[
          const SizedBox(height: 10),
          Text(
            lead!,
            textAlign: center ? TextAlign.center : null,
            style: DcType.lead(),
          ),
        ],
      ],
    );
  }
}

/// Empty state with the muted inbox/image-off icon the site uses.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: DcColors.bgSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: DcColors.textLight),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: DcType.body(size: 15.5, weight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: DcType.small(),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}
