/// The home hero scan-demo card: 5-image carousel, corner brackets, glowing
/// scan line (scanline-cycle 6s), "DEMO · no live scan" chip and status
/// pills — reproduces core.css's scan-panel exactly.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class ScanDemoCard extends StatefulWidget {
  const ScanDemoCard({super.key});

  @override
  State<ScanDemoCard> createState() => _ScanDemoCardState();
}

class _ScanDemoCardState extends State<ScanDemoCard>
    with SingleTickerProviderStateMixin {
  static const _images = [
    'assets/images/scan_demo_1.jpg',
    'assets/images/scan_demo_2.jpg',
    'assets/images/scan_demo_3.jpg',
    'assets/images/scan_demo_4.jpg',
    'assets/images/scan_demo_5.jpg',
  ];

  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
    // scanline-cycle: 6s cubic-bezier(0.45, 0, 0.55, 1) infinite.
  )..repeat();

  int _current = 0;
  Timer? _carouselTimer;

  @override
  void initState() {
    super.initState();
    // The website advances the carousel on each scanline iteration (6s).
    _carouselTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted) return;
      setState(() => _current = (_current + 1) % _images.length);
    });
  }

  @override
  void dispose() {
    _line.dispose();
    _carouselTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DcColors.bgCard,
        borderRadius: BorderRadius.circular(DcRadii.xl),
        border: Border.all(color: DcColors.border),
        boxShadow: DcShadows.lg.map((s) => BoxShadow(
              color: s.color,
              offset: s.offset,
              blurRadius: s.blurRadius,
            )).toList(),
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Demo images (crossfade on advance).
            for (var i = 0; i < _images.length; i++)
              AnimatedOpacity(
                opacity: i == _current ? 1 : 0,
                duration: const Duration(milliseconds: 600),
                child: Image.asset(
                  _images[i],
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            // Corner brackets — 28px, 3px teal, inset 8.
            ..._brackets(),
            // Glowing scan line (teal→blue gradient + glow trail).
            AnimatedBuilder(
              animation: _line,
              builder: (context, _) {
                final v = CurvedAnimation(
                  parent: _line,
                  curve: Curves.easeInOutCubicEmphasized,
                ).value;
                return LayoutBuilder(builder: (context, box) {
                  final y = 12 + v * (box.maxHeight - 24);
                  return Stack(
                    children: [
                      Positioned(
                        top: y - 10,
                        left: 12,
                        right: 12,
                        height: 20,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                DcColors.primary.withValues(alpha: 0.14),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: y - 1.5,
                        left: 12,
                        right: 12,
                        height: 3,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Colors.transparent,
                                Color(0xFF0D9488),
                                Color(0xFF2563EB),
                                Color(0xFF0D9488),
                                Colors.transparent,
                              ],
                              stops: [0, 0.3, 0.5, 0.7, 1],
                            ),
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x8013B5A6),
                                blurRadius: 12,
                              ),
                              BoxShadow(
                                color: Color(0x3313B5A6),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                });
              },
            ),
            // "DEMO · no live scan" chip (top-right).
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x990F172A),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'DEMO · no live scan',
                  style: DcType.xs(color: Colors.white, weight: FontWeight.w700)
                      .copyWith(fontSize: 10),
                ),
              ),
            ),
            // Status pills (bottom-left) — decorative like the site.
            Positioned(
              bottom: 10,
              left: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: DcColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: DcColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'AI analysis ready',
                      style: DcType.xs(
                        weight: FontWeight.w600,
                        color: DcColors.text,
                      ).copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _brackets() {
    Widget bracket(_Corner c) {
      return Positioned(
        top: c == _Corner.topLeft || c == _Corner.topRight ? 8 : null,
        bottom: c == _Corner.bottomLeft || c == _Corner.bottomRight ? 8 : null,
        left: c == _Corner.topLeft || c == _Corner.bottomLeft ? 8 : null,
        right: c == _Corner.topRight || c == _Corner.bottomRight ? 8 : null,
        child: SizedBox(
          width: 24,
          height: 24,
          child: CustomPaint(painter: _BracketPainter(corner: c)),
        ),
      );
    }

    return [
      bracket(_Corner.topLeft),
      bracket(_Corner.topRight),
      bracket(_Corner.bottomLeft),
      bracket(_Corner.bottomRight),
    ];
  }
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

class _BracketPainter extends CustomPainter {
  _BracketPainter({required this.corner});

  final _Corner corner;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = DcColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final r = 4.0;
    final path = Path();
    switch (corner) {
      case _Corner.topLeft:
        path.moveTo(0, size.height - r);
        path.lineTo(0, r);
        path.quadraticBezierTo(0, 0, r, 0);
        path.lineTo(size.width - r, 0);
        break;
      case _Corner.topRight:
        path.moveTo(r, 0);
        path.lineTo(size.width - r, 0);
        path.quadraticBezierTo(size.width, 0, size.width, r);
        path.lineTo(size.width, size.height - r);
        break;
      case _Corner.bottomLeft:
        path.moveTo(0, r);
        path.lineTo(0, size.height - r);
        path.quadraticBezierTo(0, size.height, r, size.height);
        path.lineTo(size.width - r, size.height);
        break;
      case _Corner.bottomRight:
        path.moveTo(size.width, r);
        path.lineTo(size.width, size.height - r);
        path.quadraticBezierTo(
            size.width, size.height, size.width - r, size.height);
        path.lineTo(r, size.height);
        break;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
