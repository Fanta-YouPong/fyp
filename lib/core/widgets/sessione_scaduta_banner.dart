import 'package:flutter/material.dart';

import '../services/sessione_sentinella.dart';

/// Striscia che dichiara la sessione scaduta.
///
/// Esiste perché con la persistenza offline di Firestore una sessione morta
/// non ha sintomi: le pagine si popolano dalla cache e sembrano vive. Senza
/// questa riga l'utente scopre il problema solo quando un salvataggio
/// fallisce — e non ha modo di collegare le due cose.
///
/// È un avviso, non un blocco: i dati in cache restano l'ultima cosa vera che
/// abbiamo visto, e nasconderli non aiuterebbe nessuno.
class SessioneScadutaBanner extends StatelessWidget {
  const SessioneScadutaBanner({super.key, SessioneSentinella? sentinella})
    : sentinellaOverride = sentinella;

  final SessioneSentinella? sentinellaOverride;

  @override
  Widget build(BuildContext context) {
    final sentinella = sentinellaOverride ?? SessioneSentinella.istanza;
    return ValueListenableBuilder<bool>(
      valueListenable: sentinella.scaduta,
      builder: (context, scaduta, _) {
        if (!scaduta) return const SizedBox.shrink();
        return Material(
          color: const Color(0xFFB91C1C),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.no_accounts_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      kSessioneScadutaMessage,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
