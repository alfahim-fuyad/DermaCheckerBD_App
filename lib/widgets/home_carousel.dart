/// Home hero carousel: five animated feature slides in a PageView.
///
/// Slide 1 replicates the website's scan panel (real demo photo, corner
/// brackets, sweeping cyan/green scanning beam, "DEMO • no live scan" chip).
/// Slides 2-5 are lightweight animated mocks of quality check, analysis,
/// multi-image comparison and tracking. Autoplays every 5 s, pauses during
/// manual swipes, five dots with a green active pill. Pages are built
/// lazily by PageView and animations only run on mounted slides (each
/// controller disposes with its state).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class HomeCarousel extends StatefulWidget {
  const HomeCarousel({super.key});

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  final PageController _page = PageController();
  Timer? _timer;
  int _current = 0;

  static const int _slideCount = 5;
  static const Duration _period = Duration(seconds: 5);
  static const Duration _pageDuration = Duration(milliseconds: 550);

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer ??= Timer.periodic(_period, (_) => _advance());
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  void _advance() {
    if (!_page.hasClients) return;
    _page.animateToPage(
      (_current + 1) % _slideCount,
      duration: _pageDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _pause();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return LayoutBuilder(builder: (context, box) {
      // Image area scales with width (4:3); the title block is fixed.
      // The card's inner width is maxWidth − 32 (outer 16 padding) − 28
      // (container 14 padding) = maxWidth − 60 — the previous −88 base
      // computed the visual area 21px too short and every slide clipped
      // its bottom by ~22px.
      final visualH = (box.maxWidth - 60) * 3 / 4;
      return Column(
        children: [
          SizedBox(
            // ceilToDouble: the 4:3 aspect height can be fractional —
            // rounding DOWN left a 0.5px column overflow.
            height: visualH.ceilToDouble() + 118,
            child: Listener(
              onPointerDown: (_) => _pause(),
              onPointerUp: (_) => _start(),
              onPointerCancel: (_) => _start(),
              child: PageView(
                controller: _page,
                onPageChanged: (i) => setState(() => _current = i),
                children: [
                  _SlideCard(
                    icon: Icons.center_focus_strong_outlined,
                    title: t('home.carousel.scan.title',
                        'AI Skin Lesion Scanning'),
                    desc: t('home.carousel.scan.desc',
                        'Watch the scanning pipeline run on a demo photo.'),
                    child: const _SlideScan(),
                  ),
                  _SlideCard(
                    icon: Icons.auto_fix_high_outlined,
                    title: t('home.carousel.quality.title',
                        'Smart Photo Quality Check'),
                    desc: t('home.carousel.quality.desc',
                        'Blur, brightness and framing are checked before prediction runs.'),
                    child: const _SlideQuality(),
                  ),
                  _SlideCard(
                    icon: Icons.insights_outlined,
                    title: t('home.carousel.analysis.title',
                        'AI-Assisted Analysis'),
                    desc: t('home.carousel.analysis.desc',
                        'Predicted class, confidence and limitations — clearly presented.'),
                    child: const _SlideAnalysis(),
                  ),
                  _SlideCard(
                    icon: Icons.layers_outlined,
                    title: t('home.carousel.compare.title',
                        'Multiple Image Comparison'),
                    desc: t('home.carousel.compare.desc',
                        'Surfaces prediction stability and disagreement across photos.'),
                    child: const _SlideCompare(),
                  ),
                  _SlideCard(
                    icon: Icons.calendar_month_outlined,
                    title: t('home.carousel.tracker.title',
                        'Skin Health Tracking'),
                    desc: t('home.carousel.tracker.desc',
                        'Follow a lesion over time with dated photos.'),
                    child: const _SlideTracker(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slideCount; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _current ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _current ? DcColors.primary : DcColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      );
    });
  }
}

/// Card frame shared by all slides: white surface + visual + title row.
class _SlideCard extends StatelessWidget {
  const _SlideCard({
    required this.icon,
    required this.title,
    required this.desc,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String desc;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: DcColors.bgCard,
          borderRadius: BorderRadius.circular(DcRadii.xl),
          border: Border.all(color: DcColors.border),
          boxShadow: DcShadows.lg
              .map((s) => BoxShadow(
                    color: s.color,
                    offset: s.offset,
                    blurRadius: s.blurRadius,
                  ))
              .toList(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 4 / 3, child: child),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment(-1, -1),
                      end: Alignment(1, 1),
                      colors: [DcColors.primary, DcColors.primaryDark],
                    ),
                  ),
                  child: Icon(icon, size: 18, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: DcType.body(size: 15.5, weight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              style: DcType.small(size: 12.5, color: DcColors.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- slide 1: scan

class _SlideScan extends StatefulWidget {
  const _SlideScan();

  @override
  State<_SlideScan> createState() => _SlideScanState();
}

class _SlideScanState extends State<_SlideScan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beam = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _beam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/scan_demo_1.jpg',
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
        // Horizontal cyan/green scanning beam sweeping left → right.
        AnimatedBuilder(
          animation: _beam,
          builder: (context, _) {
            final v = CurvedAnimation(
              parent: _beam,
              curve: Curves.easeInOutCubicEmphasized,
            ).value;
            return LayoutBuilder(builder: (context, box) {
              final x = 12 + v * (box.maxWidth - 24);
              return Stack(
                children: [
                  Positioned(
                    left: x - 12,
                    top: 12,
                    bottom: 12,
                    width: 24,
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
                    left: x - 1.5,
                    top: 12,
                    bottom: 12,
                    width: 3,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Color(0xFF0D9488),
                            Color(0xFF2563EB),
                            Color(0xFF0D9488),
                            Colors.transparent,
                          ],
                          stops: [0, 0.3, 0.5, 0.7, 1],
                        ),
                        boxShadow: [
                          BoxShadow(color: Color(0x8013B5A6), blurRadius: 12),
                          BoxShadow(color: Color(0x3313B5A6), blurRadius: 24),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            });
          },
        ),
        ..._brackets(),
        Positioned(
          top: 10,
          right: 10,
          child: _chip(
            'DEMO • no live scan',
            background: const Color(0x990F172A),
            color: Colors.white,
          ),
        ),
        Positioned(
          bottom: 10,
          left: 10,
          child: _pill('AI analysis ready'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- slide 2: quality

class _SlideQuality extends StatefulWidget {
  const _SlideQuality();

  @override
  State<_SlideQuality> createState() => _SlideQualityState();
}

class _SlideQualityState extends State<_SlideQuality>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/scan_demo_2.jpg',
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedBuilder(
            animation: _cycle,
            builder: (context, _) {
              double share(int start, int end) {
                final v = Interval(start / 10, end / 10,
                        curve: Curves.easeOutCubic)
                    .transform(_cycle.value);
                return v;
              }

              return Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _qualityMeter(
                      Icons.blur_on_rounded, 'Sharpness', 82, share(0, 4)),
                  _qualityMeter(Icons.brightness_6_outlined, 'Brightness', 91,
                      share(3, 7)),
                  _qualityMeter(Icons.center_focus_strong_outlined, 'Framing',
                      88, share(6, 10)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _qualityMeter(IconData icon, String label, int target, double t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: DcColors.primaryDark),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: DcType.xs(size: 11.5, weight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${(t * target).round()}',
              style: DcType.xs(size: 11.5,
                  weight: FontWeight.w800,
                  color: DcColors.primaryDark),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: t,
            minHeight: 6,
            backgroundColor: DcColors.bgSoft,
            valueColor: const AlwaysStoppedAnimation(DcColors.primary),
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------- slide 3: analysis

class _SlideAnalysis extends StatefulWidget {
  const _SlideAnalysis();

  @override
  State<_SlideAnalysis> createState() => _SlideAnalysisState();
}

class _SlideAnalysisState extends State<_SlideAnalysis>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _cycle,
      builder: (context, _) {
        final conf = Interval(0, .5, curve: Curves.easeOutCubic)
            .transform(_cycle.value);
        final stability = Interval(.2, .7, curve: Curves.easeOutCubic)
            .transform(_cycle.value);
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/scan_demo_1.jpg',
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: DcColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        // flex:1 + loose fit — the long chip shares space
                        // with the spacer instead of forcing the row past
                        // its box on narrow widths (ellipsis engages).
                        Flexible(
                          child: _chip('nv · top class (demo)',
                              background:
                                  DcColors.warning.withValues(alpha: .18),
                              color: DcColors.confWarnText),
                        ),
                        const Spacer(),
                        _chip('87%',
                            background: DcColors.primarySoft,
                            color: DcColors.primaryDark),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _bar(conf, DcColors.primary),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _bar(stability, DcColors.secondary),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Stability ${((stability) * 83).round()}%',
                          style: DcType.xs(size: 10.5,
                              weight: FontWeight.w700,
                              color: DcColors.secondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _bar(double t, Color color) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: t,
        minHeight: 6,
        backgroundColor: DcColors.bgSoft,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

// ---------------------------------------------------------- slide 4: compare

class _SlideCompare extends StatefulWidget {
  const _SlideCompare();

  @override
  State<_SlideCompare> createState() => _SlideCompareState();
}

class _SlideCompareState extends State<_SlideCompare>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  static const _photos = [
    'assets/images/scan_demo_3.jpg',
    'assets/images/scan_demo_4.jpg',
    'assets/images/scan_demo_5.jpg',
  ];
  static const _labels = ['A', 'B', 'C'];
  static const _classes = ['nv', 'nv', 'mel'];

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _cycle,
      builder: (context, _) {
        return Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: Opacity(
                        opacity: Interval(i * .2, i * .2 + .5,
                                curve: Curves.easeOut)
                            .transform(_cycle.value),
                        child: Padding(
                          padding: EdgeInsets.only(
                              left: i == 0 ? 0 : 4, right: i == 2 ? 0 : 4),
                          child: Column(
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.asset(
                                        _photos[i],
                                        fit: BoxFit.cover,
                                        gaplessPlayback: true,
                                      ),
                                    ),
                                    Positioned(
                                      top: 4,
                                      left: 4,
                                      child: _chip(_labels[i],
                                          background: const Color(0x990F172A),
                                          color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _classes[i],
                                style: DcType.xs(size: 11,
                                    weight: FontWeight.w800,
                                    color: _classes[i] == 'mel'
                                        ? DcColors.warning
                                        : DcColors.primaryDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: DcColors.confWarnBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DcColors.confWarnBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 16, color: DcColors.confWarnText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Disagreement detected — photo C differs. Check stability before trusting a result.',
                      style: DcType.xs(size: 10.5,
                          weight: FontWeight.w600,
                          color: DcColors.confWarnText),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------- slide 5: tracker

class _SlideTracker extends StatefulWidget {
  const _SlideTracker();

  @override
  State<_SlideTracker> createState() => _SlideTrackerState();
}

class _SlideTrackerState extends State<_SlideTracker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DcColors.bgSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DcColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_outlined,
                  size: 16, color: DcColors.primaryDark),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Lesion follow-up · left arm',
                  style: DcType.xs(size: 12, weight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _chip('3 records',
                  background: DcColors.primarySoft,
                  color: DcColors.primaryDark),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: AnimatedBuilder(
              animation: _draw,
              builder: (context, _) {
                final t = Curves.easeOutCubic.transform(_draw.value);
                return CustomPaint(
                  size: Size.infinite,
                  painter: _SparklinePainter(progress: t),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              _TrackDot(label: 'Day 0', active: true),
              _TrackDot(label: 'Day 14', active: false),
              _TrackDot(label: 'Day 30', active: false),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 13, color: DcColors.textMuted),
              const SizedBox(width: 6),
              Text(
                'Private to your account',
                style: DcType.xs(size: 10.5, color: DcColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackDot extends StatelessWidget {
  const _TrackDot({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? DcColors.primary : DcColors.borderStrong,
            border: Border.all(
              color: active
                  ? DcColors.primary.withValues(alpha: .3)
                  : DcColors.border,
              width: 3,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: DcType.xs(size: 10,
              weight: FontWeight.w700,
              color: active ? DcColors.primaryDark : DcColors.textMuted),
        ),
      ],
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[
      Offset(0, size.height * .55),
      Offset(size.width * .25, size.height * .62),
      Offset(size.width * .5, size.height * .45),
      Offset(size.width * .75, size.height * .3),
      Offset(size.width, size.height * .22),
    ];
    final drawn = <Offset>[];
    // Draw only the portion covered by [0, progress]. clamp() yields
    // `num` — coerce to double so Offset.lerp's `t` parameter typechecks.
    final maxIndex =
        progress.clamp(0.0, 1.0).toDouble() * (points.length - 1);
    final full = maxIndex.floor();
    for (var i = 0; i <= full; i++) {
      drawn.add(points[i]);
    }
    if (full < points.length - 1) {
      final frac = maxIndex - full;
      final a = points[full];
      final b = points[full + 1];
      drawn.add(Offset.lerp(a, b, frac)!);
    }
    if (drawn.length < 2) return;

    final line = Path()
      ..moveTo(drawn.first.dx, drawn.first.dy);
    for (final p in drawn.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }

    final area = Path()
      ..moveTo(drawn.first.dx, size.height)
      ..lineTo(drawn.first.dx, drawn.first.dy);
    for (final p in drawn.skip(1)) {
      area.lineTo(p.dx, p.dy);
    }
    area.lineTo(drawn.last.dx, size.height);
    area.close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            DcColors.primary.withValues(alpha: .25),
            DcColors.primary.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = DcColors.primaryDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    // Leading dot.
    final last = drawn.last;
    canvas.drawCircle(last, 5, Paint()..color = DcColors.primaryDark);
    canvas.drawCircle(
      last,
      9,
      Paint()..color = DcColors.primary.withValues(alpha: .25),
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.progress != progress;
}

// ------------------------------------------------------------- shared pieces

Widget _chip(String label, {required Color background, required Color color}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: DcType.xs(size: 10, weight: FontWeight.w800, color: color),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

Widget _pill(String label) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: DcColors.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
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
          label,
          style: DcType.xs(size: 10.5, weight: FontWeight.w600),
        ),
      ],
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
    const r = 4.0;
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
