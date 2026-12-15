/// App chrome: navbar replica (blur + logo + hamburger), the mobile menu
/// panel (drawer — matches the site's mobile nav + the app mockup), and the
/// FIVE-ITEM fixed bottom navigation (the app's single intentional design
/// addition: Home, Scan, History, Library, Profile).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../navigation/app_router.dart';
import '../providers/providers.dart';
import 'brand.dart';
import 'dc_button.dart';

/// Professional exit-confirmation dialog — shown when the Android system
/// back button / gesture is pressed on a screen with nowhere left to
/// navigate back to (the Home tab of the main shell, or a root-level
/// auth/onboarding screen). "Cancel" (or tapping the barrier) dismisses
/// it; "Exit" closes the application normally via SystemNavigator.pop().
///
/// The dialog texts match the requirement exactly and fall back to them
/// when no translation exists for the active language.
Future<void> confirmExit(BuildContext context) async {
  String t(String k, String v) => T.of(context, k, v);
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.lg),
      ),
      title: Text(t('app.exit.title', 'Exit DermaCheckerBD?')),
      content: Text(
        t('app.exit.message', 'Are you sure you want to exit the app?'),
        style: DcType.body(size: 14.5, color: DcColors.textMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(t('common.cancel', 'Cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: DcColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(t('app.exit.confirm', 'Exit')),
        ),
      ],
    ),
  );
  if (ok == true) {
    // Close the application normally (finishes the Flutter activity).
    await SystemNavigator.pop();
  }
}

/// Back-navigation guard for ROOT-level screens (splash, onboarding, auth
/// pages): a system back press POPS normally when a back stack exists
/// (e.g. login pushed from the drawer), and otherwise shows the shared
/// exit-confirmation dialog — a single back press never closes the app
/// directly. The main shell (HomeShell) uses the same [confirmExit]
/// dialog but pins `canPop: false` since the shell is always the stack
/// root. Same PopScope API everywhere — no second navigation system.
class ExitConfirmScope extends StatelessWidget {
  const ExitConfirmScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        confirmExit(context);
      },
      child: child,
    );
  }
}

/// Features submenu — mirrors the site's Features dropdown exactly.
class _MenuItem {
  const _MenuItem(this.labelKey, this.labelEn, this.route, this.icon);

  final String labelKey;
  final String labelEn;
  final String route;
  final IconData icon;
}

const List<_MenuItem> kFeatureMenuItems = [
  _MenuItem('nav.features.smart_photo_guide', 'Smart Photo Guide', Routes.photoGuide, Icons.image_outlined),
  _MenuItem('nav.features.skin_image_prediction', 'Skin Image Prediction', Routes.scan, Icons.center_focus_strong_outlined),
  _MenuItem('nav.features.prediction_reliability', 'Prediction Reliability', Routes.reliability, Icons.show_chart),
  _MenuItem('nav.features.reliability_dashboard', 'Reliability Dashboard', Routes.reliabilityDashboard, Icons.bar_chart_rounded),
  _MenuItem('nav.features.multi_image', 'Multi-Image Comparison', Routes.multiImage, Icons.layers_outlined),
  _MenuItem('nav.features.lesion_tracker', 'Lesion Follow-up Tracker', Routes.tracker, Icons.calendar_month_outlined),
  _MenuItem('nav.features.prediction_history', 'Prediction History', Routes.history, Icons.history),
  _MenuItem('nav.features.library', 'Skin Health Library', Routes.library, Icons.menu_book_outlined),
  _MenuItem('nav.features.warning_signs', 'Warning Signs Checker', Routes.warningSigns, Icons.warning_amber_outlined),
  _MenuItem('nav.features.doctors', 'Find Nearby Doctors', Routes.doctors, Icons.location_on_outlined),
  _MenuItem('nav.features.doctor_panel', 'Doctor Panel', doctorsPanelStub, Icons.playlist_add_check_rounded),
];

// Route stub for the staff-only doctor panel (web only).
const String doctorsPanelStub = '/doctor-panel-stub';

/// Opens the app's navigation menu from ANY header: the host Scaffold's
/// Material 3 side drawer when one is attached, otherwise the legacy
/// bottom-sheet menu panel. Shared by DcAppBar's right-side menu button
/// and DcMenuButton so both always behave identically.
void openAppMenu(BuildContext context) {
  final scaffold = Scaffold.maybeOf(context);
  if (scaffold?.hasDrawer ?? false) {
    scaffold!.openDrawer();
    return;
  }
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    useSafeArea: true,
    builder: (_) => const DcMenuPanel(),
  );
}

/// Top app bar — the site's navbar reproduced: white blur surface, bottom
/// border, brand row, hamburger opening the navigation drawer (falls back
/// to the legacy bottom-sheet menu panel when the host Scaffold has no
/// drawer attached).
///
/// Single-hamburger invariant: exactly ONE ☰ per header, always on the
/// RIGHT. While `showMenu` is true and the host Scaffold has a drawer,
/// automatic leading is disabled so AppBar can never add Flutter's drawer
/// ☰ on the LEFT next to it. Pushed pages pin an explicit
/// [DcBackLeading] for the back arrow instead.
class DcAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const DcAppBar({
    super.key,
    this.title,
    this.showMenu = true,
    this.bottom,
    // Default true keeps the automatic back arrow / drawer hamburger on
    // pushed pages. Pass false on hosts with their own leading chrome (the
    // main shell) so AppBar doesn't auto-add a second ☰ on the left.
    this.implyLeading = true,
    // Explicit leading widget (e.g. DcBackLeading) — when set it replaces
    // the automatic leading entirely, so a page with a drawer NEVER gets
    // Flutter's auto drawer-☰ on the left next to the right-side menu.
    this.leading,
  });

  final Widget? title;
  final bool showMenu;
  final PreferredSizeWidget? bottom;
  final bool implyLeading;
  final Widget? leading;

  @override
  Size get preferredSize =>
      Size.fromHeight(bottom != null ? 64 + bottom!.preferredSize.height : 64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // While the right-side menu ☰ is shown and the host Scaffold has a
    // drawer, never let AppBar auto-imply a leading (a drawer ☰ would
    // appear on the LEFT whenever the page has no back stack — the
    // duplicate hamburger). Explicit `leading` (DcBackLeading) is
    // unaffected by this guard.
    final hostHasDrawer = showMenu &&
        leading == null &&
        (Scaffold.maybeOf(context)?.hasDrawer ?? false);
    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading:
          implyLeading && leading == null && !hostHasDrawer,
      leading: leading,
      backgroundColor: Colors.white.withValues(alpha: 0.92),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      bottom: bottom,
      title: title ?? const DcBrandRow(),
      titleSpacing: 16,
      actions: [
        if (showMenu)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 44,
              height: 44,
              child: IconButton.outlined(
                onPressed: () => _openMenu(context),
                icon: const Icon(Icons.menu, size: 24),
                style: IconButton.styleFrom(
                  side: const BorderSide(color: DcColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),
      ],
      shape: const Border(
        bottom: BorderSide(color: DcColors.border),
      ),
    );
  }

  void _openMenu(BuildContext context) => openAppMenu(context);
}

/// The mobile menu panel — same items/icons as the website's nav and the
/// app mockup: Home, How It Works, Features (expanded list), About,
/// Sign In / Dashboard + Profile, EN/বাংলা toggle, Start Scan button.
class DcMenuPanel extends ConsumerStatefulWidget {
  const DcMenuPanel({super.key});

  @override
  ConsumerState<DcMenuPanel> createState() => _DcMenuPanelState();
}

class _DcMenuPanelState extends ConsumerState<DcMenuPanel> {
  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final lang = ref.watch(localeProvider);
    final t = (String k, String v) => T.of(context, k, v);

    Widget item(String label, String route, IconData icon,
        {bool feature = false, VoidCallback? special}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: special ??
                () {
                  Navigator.of(context).pop();
                  context.go(route);
                },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  if (feature)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: const BoxDecoration(
                        color: DcColors.primary,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    Icon(icon, size: 22, color: DcColors.text),
                  SizedBox(width: feature ? 8 : 14),
                  Expanded(
                    child: Text(
                      label,
                      style: DcType.body(size: 16, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(DcRadii.lg)),
          ),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: DcColors.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    item(t('nav.home', 'Home'), Routes.home, Icons.home_outlined),
                    item(t('nav.how_it_works', 'How It Works'), Routes.howItWorks,
                        Icons.settings_outlined),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Material(
                        color: DcColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          child: Row(
                            children: [
                              const Icon(Icons.grid_view_rounded,
                                  size: 22, color: DcColors.text),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  t('nav.features', 'Features'),
                                  style: DcType.body(
                                      size: 16, weight: FontWeight.w700),
                                ),
                              ),
                              const Icon(Icons.expand_more_rounded,
                                  size: 22, color: DcColors.text),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...kFeatureMenuItems.map((m) => Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: item(
                            t(m.labelKey, m.labelEn),
                            m.route == doctorsPanelStub ? '' : m.route,
                            m.icon,
                            feature: true,
                            special: m.route == doctorsPanelStub
                                ? () {
                                    Navigator.of(context).pop();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Doctor Panel is a staff-only workspace available on the DermaCheckerBD website.'),
                                      ),
                                    );
                                  }
                                : null,
                          ),
                        )),
                    const Divider(height: 24),
                    item(t('nav.about', 'About'), Routes.about,
                        Icons.info_outline_rounded),
                    if (auth.isAuthed) ...[
                      item(t('nav.dashboard', 'Dashboard'), Routes.dashboard,
                          Icons.space_dashboard_outlined),
                      item(t('nav.profile', 'Profile'), Routes.profile,
                          Icons.person_outline_rounded),
                      item(
                        t('nav.sign_out', 'Sign out'),
                        '',
                        Icons.logout_rounded,
                        special: () async {
                          Navigator.of(context).pop();
                          await ref.read(authProvider.notifier).logout();
                          if (context.mounted) context.go(Routes.login);
                        },
                      ),
                    ] else
                      item(t('nav.sign_in', 'Sign In'), Routes.login,
                          Icons.logout_rounded),
                    const SizedBox(height: 8),
                    // EN / বাংলা toggle — same style as the site.
                    Row(
                      children: [
                        DcLangPill(
                          label: 'EN',
                          selected: lang == AppLanguage.en,
                          onTap: () =>
                              ref.read(localeProvider.notifier).set(AppLanguage.en),
                        ),
                        const SizedBox(width: 8),
                        DcLangPill(
                          label: 'বাংলা',
                          selected: lang == AppLanguage.bn,
                          onTap: () =>
                              ref.read(localeProvider.notifier).set(AppLanguage.bn),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DcButton.primary(
                      label: t('nav.start_scan', 'Start Scan'),
                      icon: Icons.center_focus_strong_outlined,
                      expanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go(Routes.scan);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Language toggle pill (EN / বাংলা) — shared by the drawer and the
/// legacy menu panel; styled like the website.
class DcLangPill extends StatelessWidget {
  const DcLangPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DcColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? DcColors.primary : DcColors.borderStrong,
            ),
          ),
          child: Text(
            label,
            style: DcType.body(
              size: 12.5,
              weight: FontWeight.w600,
              color: selected ? Colors.white : DcColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// THE five-item fixed bottom navigation (Home · Analyze · History ·
/// Assistant · Profile) — the app's only intentional design addition,
/// styled from the website tokens: white bar, top border, a Material-3
/// soft pill behind the active icon, muted-gray inactive state. Everything
/// else lives in the hamburger drawer.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<_NavItem> _items = [
    _NavItem('হোম', 'Home', Icons.home_rounded, Routes.home),
    _NavItem('বিশ্লেষণ', 'Analyze', Icons.photo_camera_rounded, Routes.scan),
    _NavItem('হিস্ট্রি', 'History', Icons.history_rounded, Routes.history),
    _NavItem(
        'সহকারী', 'Assistant', Icons.chat_bubble_rounded, Routes.assistant),
    _NavItem('প্রোফাইল', 'Profile', Icons.person_rounded, Routes.profile),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = InheritedLang.of(context) == AppLanguage.bn;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DcColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavItemTile(
                    item: _items[i],
                    label: lang ? _items[i].labelBn : _items[i].labelEn,
                    active: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.labelBn, this.labelEn, this.icon, this.route);

  final String labelBn;
  final String labelEn;
  final IconData icon;
  final String route;
}

class _NavItemTile extends StatelessWidget {
  const _NavItemTile({
    required this.item,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final _NavItem item;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBn = InheritedLang.of(context) == AppLanguage.bn;
    final ink = active ? DcColors.primaryDark : DcColors.textMuted;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Material-3 style soft pill that appears behind the active icon.
          AnimatedContainer(
            duration: kTransitionDuration,
            curve: kTransitionCurve,
            width: 56,
            height: 30,
            decoration: BoxDecoration(
              color: active ? DcColors.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: Icon(item.icon, size: 22, color: ink),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: isBn ? DcType.banglaFamily : DcType.bodyFamily,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Explicit leading back arrow for pages that attach an AppDrawer. Flutter's
/// automatic leading falls back to a drawer hamburger (☰) whenever the
/// Scaffold has a drawer AND there is no route to pop — which happens on
/// every page opened from the drawer menu (drawer items navigate with
/// `go`, so the page is the only stack entry). That auto-☰ appeared on the
/// LEFT while DcMenuButton already draws a ☰ on the RIGHT: a double
/// hamburger. Pinning this arrow guarantees exactly ONE menu icon per
/// page — on the right. Pops when a back stack exists, otherwise goes
/// Home (drawer-opened pages have no back stack).
class DcBackLeading extends StatelessWidget {
  const DcBackLeading({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.home);
        }
      },
      icon: const Icon(Icons.arrow_back_rounded),
      tooltip: 'Back',
    );
  }
}

/// Three-line hamburger button for screens that use a plain AppBar with a
/// back button — opens the host Scaffold's AppDrawer (falling back to the
/// bottom-sheet menu panel when no drawer is attached, same behavior as
/// DcAppBar's right-side menu). Back and drawer coexist on pushed feature
/// pages. This is the app's ONLY menu button: one ☰ per header, right side.
class DcMenuButton extends StatelessWidget {
  const DcMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        width: 40,
        height: 40,
        child: IconButton.outlined(
          onPressed: () => openAppMenu(context),
          icon: const Icon(Icons.menu, size: 22),
          tooltip: 'Menu',
          style: IconButton.styleFrom(
            side: const BorderSide(color: DcColors.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    );
  }
}
