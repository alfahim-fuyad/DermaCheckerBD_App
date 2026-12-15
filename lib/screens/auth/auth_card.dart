/// Shared auth card shell — .auth-card: max 460px, radius-xl, shadow-lg,
/// padding 2.5rem→1.25rem mobile, badge + title + subtitle + slot.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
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

/// Back affordance for the full-screen auth pages (login / signup have no
/// app bar): outlined 44×44 arrow chip, same style as the app bar's menu
/// button. Goes BACK to the previous screen when a back stack exists
/// (e.g. login pushed from the drawer), otherwise lands on Home — these
/// screens are entered with `go` (nothing to pop) and Home keeps Guest
/// Mode browsing available.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton.outlined(
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(Routes.home);
          }
        },
        icon: const Icon(Icons.arrow_back_rounded, size: 22),
        tooltip: 'Back',
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: DcColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
