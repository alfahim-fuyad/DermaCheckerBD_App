/// Dashboard — the website's /accounts/dashboard/ page: 4 stat cards,
/// 7-day activity bar chart, class-distribution pie, quick actions grid,
/// recent activity list. All values come from GET /api/dashboard/.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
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
        _error = 'Sign in to see your dashboard.';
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
        _error =
            'Could not reach the DermaCheckerBD server. Check your '
            'connection and try again.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: DcAppBar(),
      drawer: AppDrawer(current: Routes.dashboard),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const DcLoading(label: 'Loading your dashboard…');
    }
    final data = _data;
    if (_error != null || data == null) {
      return DcError(message: _error ?? 'Dashboard unavailable.', onRetry: () => _load());
    }
    final stats = data.stats;
    final user = ref.watch(authProvider).user;
    // Real derived stat: the 7-day activity the charts below already use.
    final last7 =
        data.dailyCounts.fold<int>(0, (sum, c) => sum + c.count);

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
                AppBadge(label: 'Dashboard', icon: Icons.space_dashboard_outlined),
                const SizedBox(height: 10),
                Text(
                  'Welcome back, ${user?.displayName ?? ''}',
                  style: DcType.h1(),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your skin analysis workspace — every number below is real data from your account.',
                  style: DcType.small(),
                ),
                const SizedBox(height: 16),
                // 4 stat cards (2×2) — all real values from GET /api/dashboard/.
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.center_focus_strong_outlined,
                        value: '${stats.totalPredictions}',
                        label: 'Total predictions',
                        color: DcColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.timeline_outlined,
                        value: '$last7',
                        label: 'Last 7 days',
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
                        label: 'Tracked lesions',
                        color: DcColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.picture_as_pdf_outlined,
                        value: '${stats.reportsAvailable}',
                        label: 'Reports available',
                        color: DcColors.warning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Empty account: make the zero-state obvious and actionable.
                if (stats.totalPredictions == 0) ...[
                  const AppCard(
                    child: EmptyState(
                      icon: Icons.center_focus_strong_outlined,
                      title: 'No skin analyses yet.',
                      subtitle:
                          'Run your first check to see your statistics, charts and reports here.',
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

          // Charts row.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('7-day prediction activity', style: DcType.h5()),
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
                Text('Predictions by class', style: DcType.h5()),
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
          const SizedBox(height: 20),

          // Quick actions — the three most-used destinations first.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quick actions', style: DcType.h5()),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    DcButton.outline(
                      label: 'AI Skin Assistant',
                      icon: Icons.smart_toy_outlined,
                      onPressed: () => context.go(Routes.assistant),
                    ),
                    DcButton.outline(
                      label: 'Doctor Finder',
                      icon: Icons.location_on_outlined,
                      onPressed: () => context.push(Routes.doctors),
                    ),
                    DcButton.outline(
                      label: 'Skin Health Tracker',
                      icon: Icons.calendar_month_outlined,
                      onPressed: () => context.push(Routes.tracker),
                    ),
                    DcButton.primary(
                      label: 'Start a new scan',
                      icon: Icons.center_focus_strong_outlined,
                      onPressed: () => context.go(Routes.scan),
                    ),
                    DcButton.outline(
                      label: 'Photo Guide',
                      icon: Icons.image_outlined,
                      onPressed: () => context.push(Routes.photoGuide),
                    ),
                    DcButton.outline(
                      label: 'Reliability',
                      icon: Icons.show_chart,
                      onPressed: () => context.push(Routes.reliability),
                    ),
                    DcButton.outline(
                      label: 'Library',
                      icon: Icons.menu_book_outlined,
                      onPressed: () => context.push(Routes.library),
                    ),
                  ],
                ),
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
                    Expanded(child: Text('Recent activity', style: DcType.h5())),
                    TextButton(
                      onPressed: () => context.go(Routes.history),
                      child: const Text('Prediction history'),
                    ),
                  ],
                ),
                if (data.recentPredictions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: EmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No activity yet',
                      subtitle: 'Your predictions will appear here.',
                    ),
                  )
                else
                  for (final p in data.recentPredictions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: DcColors.primarySoft,
                              borderRadius: BorderRadius.circular(DcRadii.sm),
                            ),
                            child: const Icon(
                                Icons.center_focus_strong_outlined,
                                size: 18,
                                color: DcColors.primaryDark),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.imageName.isEmpty
                                      ? 'Skin image'
                                      : p.imageName,
                                  style: DcType.body(
                                      size: 13.5, weight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${p.predictedClass.toUpperCase()} — ${p.predictedName}',
                                  style: DcType.xs(),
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

  Widget _dailyBar(DashboardData data) {
    final counts = data.dailyCounts;
    if (counts.isEmpty) {
      return const Center(
          child: Text('No activity in the last 7 days.',
              style: TextStyle(color: DcColors.textMuted)));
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
        maxY: (counts.map((c) => c.count).reduce((a, b) => a > b ? a : b)
                    .toDouble() +
                1)
            .clamp(1, 50),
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
    final nonZero =
        data.classDistribution.where((c) => c.count > 0).toList();
    if (nonZero.isEmpty) {
      return const Center(
          child: Text('No predictions yet.',
              style: TextStyle(color: DcColors.textMuted)));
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
      padding: const EdgeInsets.all(16),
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
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(DcRadii.md),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: DcType.heading(30, weight: FontWeight.w800, color: color),
          ),
          Text(label.toUpperCase(),
              style: DcType.xs(
                color: DcColors.textMuted,
                weight: FontWeight.w700,
              ).copyWith(fontSize: 10, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}
