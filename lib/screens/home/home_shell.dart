/// HomeShell: the main-app scaffold — navbar replica on top with the
/// hamburger opening the Material 3 navigation drawer, five-item fixed
/// bottom navigation below, chatbot FAB overlay (hidden on the Assistant
/// tab, where the chat is already the page content). Auth/onboarding
/// screens are outside this shell (per requirement).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/brand.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/chatbot.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Branch index → route, used to highlight the current page in the drawer.
  static const List<String> _branchRoutes = [
    Routes.home,
    Routes.scan,
    Routes.history,
    Routes.assistant,
    Routes.profile,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onAssistant = shell.currentIndex == 3;
    return Scaffold(
      appBar: DcAppBar(
        title: GestureDetector(
          onTap: () => shell.goBranch(0, initialLocation: true),
          child: const DcBrandRowInline(),
        ),
      ),
      drawer: AppDrawer(current: _branchRoutes[shell.currentIndex]),
      body: Stack(
        children: [
          Positioned.fill(child: shell),
          if (!onAssistant)
            const Positioned(
              right: 16,
              bottom: 90,
              child: ChatbotFab(),
            ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: shell.currentIndex,
        onTap: (i) => shell.goBranch(
          i,
          initialLocation: i == shell.currentIndex,
        ),
      ),
    );
  }
}

/// Brand row used in the app bar (tappable → home).
class DcBrandRowInline extends StatelessWidget {
  const DcBrandRowInline({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const DcBrandRow(),
        const Spacer(),
        // Small dashboard shortcut when signed in (site navbar parity).
        Consumer(builder: (context, ref, _) {
          final auth = ref.watch(authProvider);
          if (!auth.isAuthed) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(right: 44),
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => context.go(Routes.dashboard),
              icon: const Icon(Icons.space_dashboard_outlined, size: 22),
              tooltip: 'Dashboard',
            ),
          );
        }),
      ],
    );
  }
}

/// Shared "page title + subtitle" header used by inner pages.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.badge,
    required this.title,
    this.subtitle,
    this.actions,
  });

  final String badge;
  final String title;
  final String? subtitle;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppBadge(label: badge),
        const SizedBox(height: 12),
        Text(title, style: DcType.h1()),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(subtitle!, style: DcType.lead()),
        ],
        if (actions != null && actions!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: actions!),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Divider row with "or continue with email" (auth screens).
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'or continue with email'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: DcType.xs()),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
