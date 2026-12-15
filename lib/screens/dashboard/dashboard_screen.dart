/// Dashboard — the website's /accounts/dashboard/ page, restyled for a
/// clean professional mobile layout: gradient welcome header, 2×2 stat
/// cards, 7-day activity bar chart, class-distribution pie, a 2-column
/// quick-action grid and a recent-activity list. All values come from
/// GET /api/dashboard/.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_models.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/dc_page.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DashboardData? _data;
  bool _loading = true;
  String? _error;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    // Pull-to-refresh keeps the current cards on screen instead of
    // flashing the full-screen spinner again.
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) {
      setState(() {
        _loading = false;
        _error = _t('app.dash.signin_error', 'Sign in to see your dashboard.');
      });
      return;
    }
    try {
      final data = await ref.read(dashboardServiceProvider).load(
            token: auth.token!,
          );
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Anything non-API (socket errors, parsing) — never leave the screen
      // stuck on the spinner.
      if (!mounted) return;
      setState(() {
        _error = _t('app.dash.network_error',
            'Could not reach the DermaCheckerBD server. Check your connection and try again.');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Explicit back arrow — a page with a drawer + no back stack (opened
      // from the drawer menu) would otherwise get Flutter's auto drawer-☰
      // on the LEFT next to DcAppBar's menu button on the RIGHT.
      appBar: DcAppBar(leading: const DcBackLeading()),
      drawer: AppDrawer(current: Routes.dashboard),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    if (_loading) {
      return DcLoading(label: t('common.loading', 'Loading your dashboard…'));
    }
    final data = _data;
    if (_error != null || data == null) {
      // Not signed in: a clean call-to-action instead of an error
      // + retry loop that can never succeed.
      if (!ref.watch(authProvider).isAuthed) {
        return _signInPrompt(context);
      }
      return DcError(
          message: _error ?? t('app.dash.unavailable', 'Dashboard unavailable.'),
          onRetry: () => _load());
    }

    final stats = data.stats;
    final user = ref.watch(authProvider).user;
    // Real derived stat: the 7-day activity the charts below use.
    final last7 = data.dailyCounts.fold<int>(0, (sum, c) => sum + c.count);
    final isEmpty = stats.totalPredictions == 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: RefreshIndicator(
          onRefresh: () => _load(silent: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _welcomeHeader(user?.displayName ?? 'there', last7, isEmpty),
                const SizedBox(height: 16),
                // 4 stat cards (2×2) — all real values from GET /api/dashboard/.
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.center_focus_strong_outlined,
                        value: '${stats.totalPredictions}',
                        label: t('dash.total_predictions', 'Total predictions'),
                        color: DcColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.timeline_outlined,
                        value: '$last7',
                        label: t('dash.last_7_days', 'Last 7 days'),
                        color: DcColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.calendar_month_outlined,
                        value: '${stats.trackedLesions}',
                        label: t('dash.tracked_lesions', 'Tracked lesions'),
                        color: DcColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.picture_as_pdf_outlined,
                        value: '${stats.reportsAvailable}',
                        label: t('dash.reports_available', 'Reports available'),
                        color: DcColors.warning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Empty account: make the zero-state obvious and actionable.
                if (isEmpty) ...[
                  AppCard(
                    child: EmptyState(
                      icon: Icons.center_focus_strong_outlined,
                      title: t('dash.no_predictions', 'No skin analyses yet.'),
                      subtitle: t('dash.no_predictions_sub',
                          'Run your first check to see your statistics, charts and reports here.'),
                      action: DcButton.primary(
                        label: t('dash.first_scan', 'Start your first scan'),
                        icon: Icons.center_focus_strong_outlined,
                        onPressed: () => context.go(Routes.scan),
                      ),
                    ),
                  ),
                ] else ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('dash.activity_7day', '7-day prediction activity'),
                            style: DcType.h5()),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 200,
                          child: _dailyBar(data),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('dash.by_class', 'Predictions by class'),
                            style: DcType.h5()),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 200,
                          child: _classPie(data),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          children: [
                            for (final c in data.classDistribution)
                              if (c.count > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: kClassChartColors[c.code] ??
                                            DcColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${c.code.toUpperCase()} ${c.count}',
                                      style: DcType.xs(size: 10.5),
                                    ),
                                  ],
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // Quick actions — 2-column icon grid, scan highlighted.
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('dash.quick_actions', 'Quick actions'),
                          style: DcType.h5()),
                      const SizedBox(height: 12),
                      _quickActionGrid(context),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Recent activity.
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(t('dash.recent_activity', 'Recent activity'),
                                  style: DcType.h5())),
                          TextButton(
                            onPressed: () => context.go(Routes.history),
                            child: Text(t('history.title', 'Prediction history')),
                          ),
                        ],
                      ),
                      if (data.recentPredictions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: EmptyState(
                            icon: Icons.inbox_outlined,
                            title: t('dash.no_activity', 'No activity yet'),
                            subtitle: t('dash.no_activity_sub',
                                'Your predictions will appear here.'),
                          ),
                        )
                      else
                        for (final p in data.recentPredictions)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                _ClassChip(code: p.predictedClass),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.imageName.isEmpty
                                            ? t('app.history.skin_image', 'Skin image')
                                            : p.imageName,
                                        style: DcType.body(
                                            size: 13.5,
                                            weight: FontWeight.w600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        p.predictedName,
                                        style: DcType.xs(
                                            color: DcColors.textMuted),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  Fmt.timeAgo(p.createdAt),
                                  style: DcType.xs(size: 10.5),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- header

  Widget _welcomeHeader(String name, int last7, bool isEmpty) {
    final initial =
        name.isEmpty ? 'D' : name.substring(0, 1).toUpperCase();
    return AppCard(
      gradient: const LinearGradient(
        begin: Alignment(-1, -1),
        end: Alignment(1, 1),
        colors: [DcColors.primary, DcColors.primaryDark],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Text(
              initial,
              style: DcType.heading(20,
                  weight: FontWeight.w800, color: Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('dash.welcome', 'WELCOME BACK'),
                  style: DcType.xs(
                    color: Colors.white.withValues(alpha: 0.75),
                    weight: FontWeight.w700,
                  ).copyWith(fontSize: 10, letterSpacing: 1),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: DcType.heading(19,
                      weight: FontWeight.w800, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  isEmpty
                      ? _t('dash.subtitle',
                          'Your skin analysis workspace. Run your first scan to get started.')
                      : _t('app.dash.activity_summary',
                              '{n} analyses in the last 7 days — all data from your account.')
                          .replaceAll('{n}', '$last7'),
                  style: DcType.xs(
                      size: 11.5,
                      color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _signInPrompt(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: AppCard(
          gradient: const LinearGradient(
            begin: Alignment(-1, -1),
            end: Alignment(1, 1),
            colors: [DcColors.primary, DcColors.primaryDark],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_outline_rounded,
                    size: 26, color: Colors.white),
              ),
              const SizedBox(height: 14),
              Text(
                t('app.dash.signin_title', 'Sign in required'),
                style: DcType.h4(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                t('app.dash.signin_body',
                    'Your dashboard shows your real prediction history, charts and reports. Sign in to view it.'),
                textAlign: TextAlign.center,
                style: DcType.small(
                    size: 13, color: Colors.white.withValues(alpha: 0.9)),
              ),
              const SizedBox(height: 16),
              DcButton.primary(
                label: t('auth.sign_in', 'Sign in'),
                icon: Icons.login_rounded,
                onPressed: () => context.go(Routes.login),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------ quick actions

  Widget _quickActionGrid(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final actions = [
      (t('dash.new_scan', 'Start a new scan'), Icons.center_focus_strong_outlined, Routes.scan, true),
      (t('home.feature.chatbot.title', 'AI Skin Assistant'), Icons.smart_toy_outlined, Routes.assistant, false),
      (t('feature.find_doctors', 'Doctor Finder'), Icons.location_on_outlined, Routes.doctors, false),
      (t('feature.tracker', 'Skin Health Tracker'), Icons.calendar_month_outlined, Routes.tracker, false),
      (t('feature.photo_guide', 'Photo Guide'), Icons.image_outlined, Routes.photoGuide, false),
      (t('feature.reliability', 'Reliability'), Icons.show_chart, Routes.reliability, false),
      (t('feature.library', 'Library'), Icons.menu_book_outlined, Routes.library, false),
    ];
    Widget tile(int i) {
      final a = actions[i];
      return _QuickAction(
        icon: a.$2,
        label: a.$1,
        highlighted: a.$4,
        onTap: () {
          // Branch routes switch tabs; feature pages push on top.
          if (a.$3 == Routes.assistant || a.$3 == Routes.scan) {
            context.go(a.$3);
          } else {
            context.push(a.$3);
          }
        },
      );
    }

    return Column(
      children: [
        for (var r = 0; r < (actions.length + 1) ~/ 2; r++)
          Padding(
            padding: EdgeInsets.only(bottom: r < (actions.length + 1) ~/ 2 - 1 ? 10 : 0),
            // IntrinsicHeight gives the stretch-aligned Row a bounded
            // height (the dashboard lives inside a scroll view with
            // unbounded height — plain stretch threw
            // "BoxConstraints forces an infinite height" and blanked the
            // whole dashboard layout in release builds).
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(r * 2)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: r * 2 + 1 < actions.length
                        ? tile(r * 2 + 1)
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ charts

  Widget _dailyBar(DashboardData data) {
    String t(String k, String v) => T.of(context, k, v);
    final counts = data.dailyCounts;
    if (counts.isEmpty) {
      return Center(
          child: Text(t('dash.no_activity', 'No activity in the last 7 days.'),
              style: const TextStyle(color: DcColors.textMuted)));
    }
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (v) => const FlLine(
            color: DcColors.border,
            strokeWidth: 1,
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (v, meta) => Text(
                v.toInt().toString(),
                style: DcType.xs(size: 10, color: DcColors.textMuted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= counts.length) return const SizedBox.shrink();
                final dt = DateTime.tryParse(counts[i].date);
                return Text(
                  dt != null ? '${dt.day}/${dt.month}' : '',
                  style: DcType.xs(size: 9.5, color: DcColors.textMuted),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        maxY: ((counts.map((c) => c.count).reduce((a, b) => a > b ? a : b)
                    .toDouble() +
                1)
            .clamp(1, 50)
            .toDouble()),
        barGroups: [
          for (var i = 0; i < counts.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: counts[i].count.toDouble(),
                  width: 16,
                  borderRadius: BorderRadius.circular(6),
                  color: const Color(0xD90D9488),
                  rodStackItems: [],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _classPie(DashboardData data) {
    String t(String k, String v) => T.of(context, k, v);
    final nonZero =
        data.classDistribution.where((c) => c.count > 0).toList();
    if (nonZero.isEmpty) {
      return Center(
          child: Text(t('dash.no_predictions', 'No predictions yet.'),
              style: const TextStyle(color: DcColors.textMuted)));
    }
    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 46,
        sections: [
          for (final c in nonZero)
            PieChartSectionData(
              value: c.count.toDouble(),
              color: kClassChartColors[c.code] ?? DcColors.primary,
              radius: 38,
              showTitle: false,
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- widgets

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DcRadii.lg),
        border: Border.all(color: DcColors.border),
        boxShadow: DcShadows.sm.map((s) => BoxShadow(
              color: s.color,
              offset: s.offset,
              blurRadius: s.blurRadius,
            )).toList(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(DcRadii.md),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const Spacer(),
              Text(
                value,
                style: DcType.heading(26,
                    weight: FontWeight.w800, color: DcColors.text),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            label.toUpperCase(),
            style: DcType.xs(
              color: DcColors.textMuted,
              weight: FontWeight.w700,
            ).copyWith(fontSize: 9.5, letterSpacing: 0.6),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? DcColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(DcRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DcRadii.md),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DcRadii.md),
            border: highlighted
                ? null
                : Border.all(color: DcColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: highlighted
                      ? Colors.white.withValues(alpha: 0.22)
                      : DcColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: highlighted ? Colors.white : DcColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: DcType.xs(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: highlighted ? Colors.white : DcColors.text,
                ).copyWith(height: 1.25),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Neutral mono class chip for recent-activity rows (category unknown on
/// the dashboard payload, so no green/red/premaligant coloring here).
class _ClassChip extends StatelessWidget {
  const _ClassChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DcColors.bgSoft,
        borderRadius: BorderRadius.circular(DcRadii.sm),
        border: Border.all(color: DcColors.border),
      ),
      child: Text(
        code.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: DcType.monoFamily,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: DcColors.reportInk,
        ),
      ),
    );
  }
}
