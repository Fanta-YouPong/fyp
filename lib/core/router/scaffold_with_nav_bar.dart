import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../layout/responsive.dart';
import '../theme/app_colors.dart';
import '../widgets/confirm_dialog.dart';

/// Destinazioni principali dell'app: un'unica definizione per bottom bar
/// (compact) e navigation rail (medium/expanded).
const _destinations = [
  (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Home'),
  (
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups_rounded,
    label: 'Squadra',
  ),
  (
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront_rounded,
    label: 'Mercato',
  ),
  (
    icon: Icons.leaderboard_outlined,
    selectedIcon: Icons.leaderboard_rounded,
    label: 'Classifica',
  ),
  (
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
    label: 'Profilo',
  ),
];

/// Shell dell'app: naviga i 5 branch di [StatefulNavigationShell].
/// - compact (telefono): NavigationBar in basso;
/// - medium/expanded (tablet/desktop): NavigationRail laterale con contenuto
///   affiancato — una vera web app, non una mobile app allargata.
class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(int index) {
    // Ritoccando lo stesso tab si torna alla sua location iniziale.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  Future<void> _handlePop(BuildContext context) async {
    // Da un tab diverso da Home si torna alla Home; dalla Home si chiede
    // conferma di uscita dall'app.
    if (navigationShell.currentIndex != 0) {
      _goBranch(0);
      return;
    }
    final shouldExit = await showConfirmDialog(
      context,
      title: 'Esci dall\'app',
      message: 'Vuoi davvero uscire da FantaYouPong?',
      confirmLabel: 'Esci',
    );
    if (shouldExit) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = context.isCompact;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handlePop(context);
      },
      child: Scaffold(
        body: isCompact
            ? navigationShell
            : Row(
                children: [
                  _buildRail(context),
                  const VerticalDivider(width: 1),
                  Expanded(child: navigationShell),
                ],
              ),
        bottomNavigationBar: isCompact
            ? NavigationBar(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _goBranch,
                destinations: [
                  for (final d in _destinations)
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: d.label,
                    ),
                ],
              )
            : null,
      ),
    );
  }

  Widget _buildRail(BuildContext context) {
    final extended = context.appSize == AppSize.expanded;
    return NavigationRail(
      selectedIndex: navigationShell.currentIndex,
      onDestinationSelected: _goBranch,
      extended: extended,
      minExtendedWidth: 200,
      labelType: extended
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Image.asset(
          'assets/logo.png',
          height: 36,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.sports_tennis_rounded,
            size: 36,
            color: AppColors.brandDark,
          ),
        ),
      ),
      destinations: [
        for (final d in _destinations)
          NavigationRailDestination(
            icon: Icon(d.icon),
            selectedIcon: Icon(d.selectedIcon),
            label: Text(d.label),
          ),
      ],
    );
  }
}
