/// Brand widgets: logo + "DermaCheckerBD" wordmark.
/// The "B" is green and the "D" red, exactly like the website's brand.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class DcLogo extends StatelessWidget {
  const DcLogo({super.key, this.size = 42});

  /// Brand-mark circle diameter (website: 42px white circle, logo scaled
  /// 1.18 inside, shadow rgba(13,148,136,.16)).
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0x290D9488),
            offset: const Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.09),
      child: ClipOval(
        child: Image.asset(
          'assets/images/dermacheckerbd-logo.png',
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class DcWordmark extends StatelessWidget {
  const DcWordmark({super.key, this.fontSize = 20});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = DcType.heading(
      fontSize,
      weight: FontWeight.w800,
      color: DcColors.text,
      letterSpacing: -0.02,
    );
    return RichText(
      text: TextSpan(
        style: base,
        children: [
          const TextSpan(text: 'DermaChecker'),
          TextSpan(text: 'B', style: base.copyWith(color: DcColors.brandB)),
          TextSpan(text: 'D', style: base.copyWith(color: DcColors.brandD)),
        ],
      ),
    );
  }
}

/// Logo + wordmark row used in the app bar, splash and auth cards.
class DcBrandRow extends StatelessWidget {
  const DcBrandRow({super.key, this.logoSize = 42, this.fontSize = 20});

  final double logoSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    // Scale down as a whole when the slot is too narrow (e.g. the app-bar
    // title area next to a back arrow + menu button on small phones) —
    // the plain Row overflowed the title box by ~90px in narrow layouts.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DcLogo(size: logoSize),
          const SizedBox(width: 10),
          DcWordmark(fontSize: fontSize),
        ],
      ),
    );
  }
}
