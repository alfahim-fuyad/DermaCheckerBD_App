/// Buttons replicating the website's .app-btn-* styles:
/// primary = teal gradient (135°) + white text + colored shadow,
/// secondary = soft blue, outline = 1.5px teal, outline-danger = red.
/// Sizing follows mobile touch guidelines: 48dp height, 12dp radius,
/// 22dp horizontal padding, 15.5sp label — comfortable tap targets on
/// phones without changing the visual language.
library;

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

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
          Icon(icon, size: 19, color: textColor),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            style: DcType.body(
              size: 15.5,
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
          borderRadius: BorderRadius.circular(DcRadii.md),
          child: Opacity(
            opacity: _enabled ? 1 : 0.55,
            child: Ink(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(
                color: bgColor,
                gradient: gradient,
                borderRadius: BorderRadius.circular(DcRadii.md),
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
        borderRadius: BorderRadius.circular(DcRadii.md),
        child: Ink(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(DcRadii.md),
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
              // Flexible so a long localized label shrinks with ellipsis
              // instead of overflowing the fixed-height button.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DcType.body(
                    size: 15,
                    weight: FontWeight.w600,
                    color: DcColors.googleText,
                  ),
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
    // The brand SVG is authored on a 48×48 grid; scale to the widget box.
    canvas.scale(size.width / 48, size.height / 48);
    void paintPath(String d, Color color) {
      canvas.drawPath(
        parseSvgPathData(d),
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    paintPath(_kBlueD, const Color(0xFF4285F4));
    paintPath(_kGreenD, const Color(0xFF34A853));
    paintPath(_kYellowD, const Color(0xFFFBBC05));
    paintPath(_kRedD, const Color(0xFFEA4335));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// The official four-color Google "G" path data (48×48 viewBox, brand
// colors) — renders exactly like google.com's own sign-in button.
const String _kBlueD =
    'M45.16 24.55c0-1.58-.14-3.1-.41-4.57H23.87v8.64h11.52c-.5 2.66-2 '
    '4.9-4.26 6.41v5.32h6.89c4.03-3.71 6.14-9.18 6.14-15.8z';
const String _kGreenD =
    'M23.87 45.5c5.75 0 10.56-1.9 14.08-5.15l-6.89-5.32c-1.9 1.27-4.33 '
    '2.03-7.19 2.03-5.53 0-10.21-3.74-11.88-8.76H4.91v5.49C8.4 41.15 '
    '15.68 45.5 23.87 45.5z';
const String _kYellowD =
    'M11.99 28.3c-.44-1.32-.69-2.72-.69-4.17s.25-2.86.69-4.17v-5.49H4.91'
    'c-1.46 2.94-2.28 6.24-2.28 9.66s.83 6.72 2.28 9.66l7.08-5.49z';
const String _kRedD =
    'M23.87 9.77c3.11 0 5.9 1.07 8.1 3.17l6.07-6.07C34.19 3.28 29.62 '
    '1.5 23.87 1.5 15.68 1.5 8.4 5.85 4.91 12.64l7.08 5.49c1.67-5.02 '
    '6.35-8.36 11.88-8.36z';
