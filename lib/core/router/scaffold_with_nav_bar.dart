import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../app_mode/app_mode_notifier.dart';
import '../layout/responsive.dart';
import '../theme/app_colors.dart';
import '../widgets/read_only_banner.dart';
import '../widgets/regole_disallineate_banner.dart';
import '../widgets/sessione_scaduta_banner.dart';

List<({int index, bool initialLocation})> bottomNavigationActions({
  required int currentIndex,
  required int targetIndex,
}) {
  return [
    if (currentIndex == 1 && targetIndex != 1)
      (index: 1, initialLocation: true),
    (
      index: targetIndex,
      initialLocation: targetIndex == 1 || targetIndex == currentIndex,
    ),
  ];
}

/// Destinazioni principali: UNICA definizione condivisa da bottom bar
/// (telefono) e navigation rail (tablet/desktop).
const _destinations = [
  (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Home'),
  // Squadra usa `groups`: l'icona precedente era un pallone da CALCIO in
  // un'app di tennistavolo.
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
/// - medium/expanded (tablet/desktop): NavigationRail laterale, invece di una
///   bottom bar allargata a tutto schermo.
///
/// Sostituisce `MainShell` e il suo `ValueNotifier` statico globale (lo stato
/// dei tab vive nel router, testabile).
class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(int index) {
    for (final action in bottomNavigationActions(
      currentIndex: navigationShell.currentIndex,
      targetIndex: index,
    )) {
      navigationShell.goBranch(
        action.index,
        initialLocation: action.initialLocation,
      );
    }
  }

  Future<bool> _showExitAppDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Esci dall\'app',
          style: TextStyle(
            color: AppColors.electricBlue,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: const Text(
          'Vuoi davvero uscire da Fanta YouPong?',
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'ANNULLA',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'ESCI',
              style: TextStyle(
                color: AppColors.rubberRed,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = context.isCompact;
    // L'assenza di connessione non è più un banner qui dentro (A4) ma un
    // blocco a schermo intero montato sopra il router (ConnectionGate in
    // main.dart): con la persistenza offline di Firestore le pagine si
    // popolano dalla cache e sembrano funzionanti, quindi una striscia
    // discreta sopra una schermata viva non bastava.
    final content = navigationShell;

    // Sola lettura (readOnly): striscia globale su TUTTI i tab. La banner
    // consuma l'inset di stato (SafeArea); rimuoviamo quel padding dal
    // contenuto sotto così le AppBar delle pagine non lo aggiungono di nuovo
    // (nessun doppio spazio). Fuori da readOnly nulla cambia: rischio zero.
    final solaLettura = appInSolaLettura(
      AppModeScope.maybeOf(context)?.mode ?? 'normal',
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // Da un tab diverso da Home si torna alla Home; dalla Home si chiede
        // conferma di uscita dall'app.
        if (navigationShell.currentIndex != 0) {
          _goBranch(0);
        } else {
          final shouldExit = await _showExitAppDialog(context);
          if (shouldExit) SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: Column(
          children: [
            if (solaLettura) const ReadOnlyBanner(),
            // X-03: si mostra da sé solo quando c'è un disallineamento, che
            // si spera non accada mai. Non consuma spazio negli altri casi.
            const RegoleDisallineateBanner(),
            // Sessione scaduta: con la cache di Firestore le pagine sembrano
            // vive, quindi senza questa riga non c'è alcun sintomo.
            const SessioneScadutaBanner(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: solaLettura,
                child: isCompact
                    ? content
                    : Row(
                        children: [
                          _buildRail(context),
                          const VerticalDivider(width: 1),
                          Expanded(child: content),
                        ],
                      ),
              ),
            ),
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
