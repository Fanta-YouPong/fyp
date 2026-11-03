import '../../core/widgets/support_dialog.dart';
import 'package:flutter/material.dart';

import '../../core/account_status/account_status_notifier.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/date_format_it.dart';

/// Schermata mostrata al giocatore sospeso o bannato (Fase 9c). Minimale:
/// l'estetica verrà allineata al design-system in un passo successivo (redesign
/// in corso). Il gate è nel router; qui si spiega perché e si offre solo
/// l'uscita. La revoca è lato admin: alla riattivazione il gate lascia rientrare.
class BlockedAccountPage extends StatelessWidget {
  const BlockedAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final account = AccountStatusScope.of(context);
    final bannato = account.stato == 'bannato';
    final titolo = bannato ? 'Account bloccato' : 'Account sospeso';
    final fine = account.fineAt;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  bannato ? Icons.block : Icons.pause_circle_outline,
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
                if (account.motivo != null && account.motivo!.isNotEmpty)
                  Text(
                    account.motivo!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                if (!bannato && fine != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Fino al ${_scadenzaLocale(fine)}.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
                const SizedBox(height: 24),
                // Il contatto di supporto sta ANCHE qui, ed e' il posto dove
                // serve di piu': chi e' stato bloccato non puo' aprire il
                // Profilo, cioe' l'unica schermata che lo conteneva. La sola
                // persona che ha bisogno di scrivere era l'unica senza voce.
                TextButton.icon(
                  onPressed: () => showSupportDialog(context),
                  icon: const Icon(Icons.support_agent_rounded, size: 18),
                  label: const Text('Contatta il supporto'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => AuthServiceScope.of(context).signOut(),
                  child: const Text('Esci'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _scadenzaLocale(DateTime d) {
    final locale = d.toLocal();
    final hh = locale.hour.toString().padLeft(2, '0');
    final mm = locale.minute.toString().padLeft(2, '0');
    return '${formatDataCompletaIt(locale)} $hh:$mm';
  }
}
