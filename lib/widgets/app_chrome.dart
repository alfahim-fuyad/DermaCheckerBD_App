/// App chrome: navbar replica (blur + logo + hamburger), the mobile menu
/// panel (drawer — matches the site's mobile nav + the app mockup), and the
/// FIVE-ITEM fixed bottom navigation (the app's single intentional design
/// addition: Home, Scan, History, Library, Profile).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n/app_i18n.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../navigation/app_router.dart';
import '../providers/providers.dart';
import 'brand.dart';
import 'dc_button.dart';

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

/// Top app bar — the site's navbar reproduced: white blur surface, bottom
/// border, brand row, hamburger opening the menu panel.
class DcAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const DcAppBar({super.key, this.title, this.showMenu = true, this.bottom});

  final Widget? title;
  final bool showMenu;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(bottom != null ? 64 + bottom!.preferredSize.height : 64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppBar(
      toolbarHeight: 64,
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

  void _openMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      useSafeArea: true,
      builder: (_) => const DcMenuPanel(),
    );
  }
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
                        _LangPill(
                          label: 'EN',
                          selected: lang == AppLanguage.en,
                          onTap: () =>
                              ref.read(localeProvider.notifier).set(AppLanguage.en),
                        ),
                        const SizedBox(width: 8),
                        _LangPill(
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

class _LangPill extends StatelessWidget {
  const _LangPill({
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

/// THE five-item fixed bottom navigation (Home · Scan · History · Library ·
/// Profile) — the app's only intentional design addition, styled from the
/// website tokens: white bar, top border, green active state + indicator.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<_NavItem> _items = [
    _NavItem('হোম', 'Home', Icons.home_rounded, Routes.home),
    _NavItem('স্ক্যান', 'Scan', Icons.photo_camera_rounded, Routes.scan),
    _NavItem('হিস্ট্রি', 'History', Icons.history_rounded, Routes.history),
    _NavItem('লাইব্রেরি', 'Library', Icons.menu_book_rounded, Routes.library),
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
          height: 62,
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
    final color = active ? DcColors.primary : DcColors.secondary;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Icon(item.icon, size: 24, color: color),
              if (active)
                Positioned(
                  top: -13,
                  child: Container(
                    width: 32,
                    height: 3,
                    decoration: BoxDecoration(
                      color: DcColors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontFamily:
                  InheritedLang.of(context) == AppLanguage.bn
                      ? DcType.banglaFamily
                      : DcType.bodyFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
