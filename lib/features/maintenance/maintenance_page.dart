import 'package:flutter/material.dart';

import '../../core/app_mode/app_mode_notifier.dart';

/// Schermata mostrata ai giocatori quando l'app è in manutenzione o emergency
/// lock. Minimale: l'estetica verrà allineata al design-system in un passo
/// successivo (mentre il redesign è in corso). Il gate è nel router; qui si
/// informa soltanto, con titolo/messaggio configurati dall'admin.
class MaintenancePage extends StatelessWidget {
  const MaintenancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final appMode = AppModeScope.of(context);
    final emergenza = appMode.mode == 'emergencyLock';
    final titolo =
        appMode.titolo ??
        (emergenza ? 'App temporaneamente bloccata' : 'Manutenzione in corso');
    final messaggio =
        appMode.messaggio ?? 'Stiamo lavorando per te. Riprova tra poco.';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  emergenza ? Icons.lock_outline_rounded : Icons.build_rounded,
                  size: 64,
                  color: const Color(0xFF1D4ED8),
                ),
                const SizedBox(height: 20),
                Text(
                  titolo,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  messaggio,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
