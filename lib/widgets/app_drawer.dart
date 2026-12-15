/// Material 3 navigation drawer — the app's hamburger side menu.
///
/// Slides from the left, DermaCheckerBD branding on top, and the site's
/// information architecture in the requested order: Home, How It Works,
/// Features (expandable submenu), About, AI Skin Assistant, then the
/// account section (Dashboard, Profile, Sign Out) for signed-in users.
/// The Doctor Panel entry inside Features is only rendered for authorized
/// doctors/admins (`DCUser.isStaff`, parsed from GET /api/auth/me/).
///
/// Every main screen's Scaffold hosts `AppDrawer(current: <route>)` and a
/// three-line menu button in its app bar; the drawer closes itself after a
/// destination is selected and highlights the current page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/app_config.dart';
import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../navigation/app_router.dart';
import '../providers/providers.dart';
import 'app_chrome.dart';
import 'brand.dart';
import 'dc_button.dart';

class AppDrawer extends ConsumerStatefulWidget {
  const AppDrawer({super.key, required this.current});

  /// Route to highlight as the current page (e.g. [Routes.home]).
  final String current;

  @override
  ConsumerState<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends ConsumerState<AppDrawer> {
  bool _featuresOpen = false;

  String _t(String key, String fallback) => T.of(context, key, fallback);

  /// Tab-like destinations reset the stack (go); content pages are pushed
  /// so the system back button returns to where the user came from.
  static const Set<String> _stackResetRoutes = {
    Routes.home,
    Routes.scan,
    Routes.history,
    Routes.assistant,
    Routes.profile,
    Routes.dashboard,
  };

  void _go(String route) {
    Navigator.of(context).pop(); // close the drawer first
    if (_stackResetRoutes.contains(route)) {
      if (route != widget.current) context.go(route);
    } else {
      context.push(route);
    }
  }

  Future<void> _openDoctorPanel() async {
    Navigator.of(context).pop();
    // The Doctor Panel is a staff-only workspace of the existing website;
    // open it in the external browser instead of duplicating it in the app.
    try {
      await launchUrl(Uri.parse(AppConfig.baseUrl),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not open the browser. Visit '
              'dermacheckerbd.hostless.app and sign in to reach the panel.'),
        ));
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final t = (String k, String v) => T.of(context, k, v);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('nav.sign_out', 'Sign out')),
        content: Text(t(
          'nav.sign_out.confirm',
          'Sign out of DermaCheckerBD on this device?',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('nav.sign_out', 'Sign out')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // Secure logout: revoke the token server-side and clear the local
    // session (AuthController.logout → SessionStore.clear).
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go(Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final staff = auth.user?.isDoctorOrAdmin ?? false;

    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          children: [
            // Branding header.
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const DcBrandRow(logoSize: 40, fontSize: 19),
                  const SizedBox(height: 6),
                  Text(
                    _t('nav.tagline', 'AI-powered skin analysis'),
                    style: DcType.xs(color: DcColors.textMuted),
                  ),
                ],
              ),
            ),
            const Divider(height: 24),

            // 1. Home.
            _tile(_t('nav.home', 'Home'), Icons.home_outlined, Routes.home),
            // 2. How It Works.
            _tile(_t('nav.how_it_works', 'How It Works'),
                Icons.settings_outlined, Routes.howItWorks),
            // 3. Features ▼ (expandable submenu, animated).
            _featuresHeader(),
            ClipRect(
              child: AnimatedSize(
                duration: kTransitionDuration,
                curve: kTransitionCurve,
                alignment: Alignment.topCenter,
                child: _featuresOpen
                    ? Column(
                        children: [
                          for (final m in kFeatureMenuItems)
                            if (m.route != doctorsPanelStub || staff)
                              _tile(
                                _t(m.labelKey, m.labelEn),
                                m.icon,
                                m.route == doctorsPanelStub
                                    ? null
                                    : m.route,
                                onTapOverride: m.route == doctorsPanelStub
                                    ? _openDoctorPanel
                                    : null,
                                sub: true,
                              ),
                        ],
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ),
            // 4. About.
            _tile(_t('nav.about', 'About'), Icons.info_outline_rounded,
                Routes.about),
            // Chatbot — a separate entry that opens the AI Skin Assistant.
            _tile(
              _t('nav.assistant', 'AI Skin Assistant'),
              Icons.smart_toy_outlined,
              Routes.assistant,
            ),

            const Divider(height: 24),

            // Account section — only while signed in. Signed-out visitors
            // see the Guest Mode note (completely temporary results) + Sign In.
            if (auth.isAuthed) ...[
              _userRow(auth),
              _tile(_t('nav.dashboard', 'Dashboard'),
                  Icons.space_dashboard_outlined, Routes.dashboard),
              _tile(_t('nav.profile', 'Profile'),
                  Icons.person_outline_rounded, Routes.profile),
              _tile(
                _t('nav.sign_out', 'Sign out'),
                Icons.logout_rounded,
                null,
                onTapOverride: _confirmSignOut,
                destructive: true,
              ),
            ] else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bolt_outlined,
                              size: 16, color: Color(0xFF0369A1)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _t('guest.drawer_note_title',
                                  'Guest Mode is on'),
                              style: DcType.small(
                                weight: FontWeight.w700,
                                color: const Color(0xFF075985),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t('guest.drawer_note_body',
                            'Prediction, doctors, warning signs, photo guide and library are open — but results are temporary. Sign in to keep history, tracker, records and saved reports.'),
                        style: DcType.xs(
                            size: 10.5, color: const Color(0xFF075985)),
                      ),
                    ],
                  ),
                ),
              ),
              _tile(_t('nav.sign_in', 'Sign In'), Icons.login_rounded,
                  Routes.login),
            ],

            const Divider(height: 24),

            // Language toggle — same pills as the website nav.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Consumer(builder: (context, ref, _) {
                final lang = ref.watch(localeProvider);
                return Row(
                  children: [
                    DcLangPill(
                      label: 'EN',
                      selected: lang == AppLanguage.en,
                      onTap: () => ref
                          .read(localeProvider.notifier)
                          .set(AppLanguage.en),
                    ),
                    const SizedBox(width: 8),
                    DcLangPill(
                      label: 'বাংলা',
                      selected: lang == AppLanguage.bn,
                      onTap: () => ref
                          .read(localeProvider.notifier)
                          .set(AppLanguage.bn),
                    ),
                  ],
                );
              }),
            ),
            const SizedBox(height: 14),
            DcButton.primary(
              label: _t('nav.start_scan', 'Start Scan'),
              icon: Icons.center_focus_strong_outlined,
              expanded: true,
              onPressed: () => _go(Routes.scan),
            ),
          ],
        ),
      ),
    );
  }

  Widget _userRow(AuthState auth) {
    final user = auth.user;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: DcColors.primarySoft,
            child: Text(
              user?.initials ?? '?',
              style: DcType.xs(
                weight: FontWeight.w700,
                color: DcColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.displayName ?? '',
                  style: DcType.body(size: 14, weight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (user?.isDoctorOrAdmin ?? false)
                  Text(
                    _t('nav.staff_badge', 'Doctor / admin'),
                    style: DcType.xs(size: 10.5, color: DcColors.primaryDark),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _featuresHeader() {
    final selected = widget.current != Routes.home &&
        _kFeatureRoutes.contains(widget.current);
    return _tileBase(
      icon: Icons.grid_view_rounded,
      label: _t('nav.features', 'Features'),
      selected: selected,
      trailing: AnimatedRotation(
        turns: _featuresOpen ? 0.5 : 0,
        duration: kTransitionDuration,
        child: const Icon(Icons.expand_more_rounded,
            size: 22, color: DcColors.textMuted),
      ),
      onTap: () => setState(() => _featuresOpen = !_featuresOpen),
    );
  }

  Widget _tile(
    String label,
    IconData icon,
    String? route, {
    VoidCallback? onTapOverride,
    bool sub = false,
    bool destructive = false,
  }) {
    final selected = route != null && route == widget.current;
    return _tileBase(
      icon: icon,
      label: label,
      selected: selected,
      sub: sub,
      destructive: destructive,
      onTap: onTapOverride ?? () => _go(route!),
    );
  }

  Widget _tileBase({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
    bool sub = false,
    bool destructive = false,
    Widget? trailing,
  }) {
    final fg = destructive
        ? DcColors.danger
        : selected
            ? DcColors.primaryDark
            : DcColors.text;
    return Padding(
      padding: EdgeInsets.only(
        bottom: 2,
        left: sub ? 14 : 0,
        right: sub ? 6 : 0,
      ),
      child: Material(
        color: selected ? DcColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: destructive
                      ? DcColors.danger
                      : selected
                          ? DcColors.primaryDark
                          : DcColors.textMuted,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: DcType.body(
                      size: sub ? 14.5 : 15.5,
                      weight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
                ?trailing,
                if (selected && trailing == null)
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: DcColors.primaryDark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Feature routes known to the drawer — used to highlight "Features" when a
/// feature page is open.
const Set<String> _kFeatureRoutes = {
  Routes.photoGuide,
  Routes.scan,
  Routes.reliability,
  Routes.reliabilityDashboard,
  Routes.multiImage,
  Routes.tracker,
  Routes.history,
  Routes.library,
  Routes.warningSigns,
  Routes.doctors,
  doctorsPanelStub,
};
