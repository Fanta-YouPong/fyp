import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../widgets/offline_banner.dart';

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

/// Shell dell'app: bottom navigation + IndexedStack dei 5 branch gestita da
/// [StatefulNavigationShell]. Sostituisce `MainShell` e il suo `ValueNotifier`
/// statico globale (lo stato dei tab vive ora nel router, testabile).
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
        title: const Text('Esci dall\'app',
            style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
        content: const Text('Vuoi davvero uscire da Fanta YouPong?',
            style: TextStyle(color: Colors.black87)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ANNULLA', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ESCI', style: TextStyle(color: AppColors.rubberRed, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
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
        // Banner offline globale sopra il contenuto di tutti i tab (A4).
        body: Column(
          children: [
            const OfflineBanner(),
            Expanded(child: navigationShell),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, -4)),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: navigationShell.currentIndex,
            onTap: _goBranch,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: AppColors.electricBlue,
            unselectedItemColor: Colors.grey.shade400,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
            elevation: 0,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
              BottomNavigationBarItem(icon: Icon(Icons.sports_soccer_rounded), label: 'Squadra'),
              BottomNavigationBarItem(icon: Icon(Icons.storefront_rounded), label: 'Mercato'),
              BottomNavigationBarItem(icon: Icon(Icons.leaderboard_rounded), label: 'Classifica'),
              BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: 'Profilo'),
            ],
          ),
        ),
      ),
    );
  }
}
