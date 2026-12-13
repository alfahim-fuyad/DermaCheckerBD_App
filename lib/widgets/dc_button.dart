/// Buttons replicating the website's .app-btn-* styles:
/// primary = teal gradient (135°) + white text + colored shadow,
/// secondary = soft blue, outline = 1.5px teal, outline-danger = red.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class DcButton extends StatelessWidget {
  const DcButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
    this.trailing,
  }) : variant = 'primary';

  const DcButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
    this.trailing,
  }) : variant = 'secondary';

  const DcButton.outline({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
    this.trailing,
  }) : variant = 'outline';

  const DcButton.outlineDanger({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
    this.trailing,
  }) : variant = 'outlineDanger';

  const DcButton({
    super.key,
    required this.label,
    required this.variant,
    this.onPressed,
    this.icon,
    this.expanded = false,
    this.trailing,
  });

  final String label;
  final String variant; // primary | secondary | outline | outlineDanger
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? trailing;
  final bool expanded;

  bool get _enabled => onPressed != null;

  @override
  Widget build(BuildContext context) {
    final Color textColor;
    final Color? bgColor;
    final LinearGradient? gradient;
    final BorderSide side;
    final List<BoxShadow> shadow;

    switch (variant) {
      case 'secondary':
        textColor = DcColors.secondary;
        bgColor = DcColors.secondarySoft;
        gradient = null;
        side = BorderSide.none;
        shadow = const [];
        break;
      case 'outline':
        textColor = DcColors.primary;
        bgColor = Colors.transparent;
        gradient = null;
        side = const BorderSide(color: DcColors.primary, width: 1.5);
        shadow = const [];
        break;
      case 'outlineDanger':
        textColor = DcColors.danger;
        bgColor = Colors.transparent;
        gradient = null;
        side = const BorderSide(color: DcColors.danger, width: 1.5);
        shadow = const [];
        break;
      default: // primary
        textColor = Colors.white;
        bgColor = null;
        gradient = const LinearGradient(
          begin: Alignment(-1, -1), // 135deg
          end: Alignment(1, 1),
          colors: [DcColors.primary, DcColors.primaryDark],
        );
        side = BorderSide.none;
        shadow = DcShadows.primaryBtn;
        break;
    }

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            style: DcType.body(
              size: 15.2,
              weight: FontWeight.w600,
              color: textColor,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          trailing!,
        ],
      ],
    );

    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(DcRadii.sm),
          child: Opacity(
            opacity: _enabled ? 1 : 0.55,
            child: Ink(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: bgColor,
                gradient: gradient,
                borderRadius: BorderRadius.circular(DcRadii.sm),
                border: Border.fromBorderSide(side),
                boxShadow: _enabled ? shadow : null,
              ),
              child: Center(
                widthFactor: expanded ? double.infinity : null,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Google sign-in button (accounts.css): white bg, border, #1F2937 text,
/// four-color G logo drawn with paths — no external asset needed.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed, this.label = 'Continue with Google'});

  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(DcRadii.sm),
        child: Ink(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(DcRadii.sm),
            border: Border.all(color: DcColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F0F172A),
                offset: Offset(0, 1),
                blurRadius: 2,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _GoogleG(size: 18),
              const SizedBox(width: 10),
              Text(
                label,
                style: DcType.body(
                  size: 15,
                  weight: FontWeight.w600,
                  color: DcColors.googleText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleG extends StatelessWidget {
  const _GoogleG({this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48;
    Path path(String d) {
      final p = Path();
      p.moveTo(0, 0);
      // Simplified: draw the four arcs with the official colors.
      return p;
    }

    final blue = Paint()..color = const Color(0xFF4285F4);
    final green = Paint()..color = const Color(0xFF34A853);
    final yellow = Paint()..color = const Color(0xFFFBBC05);
    final red = Paint()..color = const Color(0xFFEA4335);

    void arc(double startAngle, double sweep, Paint paint, double radius,
        {double inner = 0.62}) {
      final rect = Rect.fromCircle(
        center: Offset(size.width / 2, size.height / 2),
        radius: radius * s,
      );
      canvas.drawArc(rect, startAngle, sweep, true, paint);
    }

    // Draw the classic "G": four colored segments around a white core,
    // plus the horizontal bar.
    arc(-0.52, 1.05, blue, 24); // right/top arc (blue)
    arc(0.55, 1.0, green, 24); // bottom-right (green)
    arc(1.6, 0.55, yellow, 24); // bottom-left (yellow)
    arc(-2.62, 0.52, red, 24); // left/top (red)
    // White core
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      14.9 * s,
      white,
    );
    // Blue bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width / 2 - 1 * s, size.height / 2 - 1.8 * s,
            12 * s, 3.6 * s),
        Radius.circular(1.8 * s),
      ),
      blue,
    );
    path('ignored');
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
