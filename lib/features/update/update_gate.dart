import 'package:flutter/material.dart';

import '../../core/app_mode/update_gate_notifier.dart';
import 'update_required_page.dart';

/// Copre l'app quando la versione installata è sotto il minimo richiesto.
///
/// È una SOVRAPPOSIZIONE sopra il router, come [ConnectionGate] e per gli
/// stessi motivi: sotto non cambia nulla — rotta corrente, bloc e sessione
/// restano dove sono — e non ci sono cicli di navigazione da gestire. In più,
/// qui la sovrapposizione risolve un problema che una rotta non risolverebbe:
/// il muro deve valere anche **da sloggati**, quindi deve coprire `/login` e
/// `/register`, che il gate della manutenzione lascia invece passare.
///
/// ## Ordine rispetto agli altri blocchi globali
///
/// Nel `builder` di `MaterialApp.router` questo gate sta **sotto** il gate
/// offline, non sopra. Non è un dettaglio: senza rete l'aggiornamento non si
/// può nemmeno scaricare, quindi la schermata utile è quella della connessione,
/// non un muro con un pulsante che non porterebbe da nessuna parte. Il loader
/// d'avvio resta sopra a entrambi.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.notifier, required this.child});

  final UpdateGateNotifier notifier;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: notifier,
      builder: (context, _) {
        final bloccato = notifier.deveAggiornare;
        // La radice è SEMPRE lo Stack, e solo la copertura è condizionale.
        // Restituire ora `child` e ora uno `Stack` cambierebbe il tipo del
        // widget in quello slot: `Widget.canUpdate` sarebbe falso e il
        // framework rifarebbe da capo tutto il sottoalbero — che qui è il
        // `Router` dell'app, cioè rotta corrente e stato di ogni pagina.
        return Stack(
          children: [
            // Opaco e a schermo intero: sotto resta tutto montato, ma nulla è
            // raggiungibile. `ExcludeSemantics` toglie anche l'albero di
            // accessibilità: senza, un lettore di schermo continuerebbe a
            // trovare — e ad attivare — i comandi sotto una schermata che per
            // tutti gli altri è un muro.
            ExcludeSemantics(excluding: bloccato, child: child),
            if (bloccato)
              Positioned.fill(
                child: UpdateRequiredPage(
                  titolo: notifier.requisito?.titolo,
                  messaggio: notifier.requisito?.messaggio,
                  novita: notifier.requisito?.novita ?? const [],
                  indirizzoStore: notifier.indirizzo,
                  versioneInstallata: notifier.versioneInstallata,
                ),
              ),
          ],
        );
      },
    );
  }
}
