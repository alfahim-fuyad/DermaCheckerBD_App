/// Shared auth card shell — .auth-card: max 460px, radius-xl, shadow-lg,
/// padding 2.5rem→1.25rem mobile, badge + title + subtitle + slot.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/brand.dart';
import '../../widgets/dc_cards.dart';

class AuthCard extends StatelessWidget {
  const AuthCard({
    super.key,
    required this.badge,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String badge;
  final IconData badgeIcon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DcRadii.xl),
        border: Border.all(color: DcColors.border),
        boxShadow: DcShadows.lg.map((s) => BoxShadow(
              color: s.color,
              offset: s.offset,
              blurRadius: s.blurRadius,
            )).toList(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: const DcLogo(size: 56)),
          const SizedBox(height: 14),
          Center(child: AppBadge(label: badge, icon: badgeIcon)),
          const SizedBox(height: 12),
          Text(title, style: DcType.h2(), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: DcType.small(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}
