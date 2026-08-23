import 'package:flutter/material.dart';

import '../services/sessione_sentinella.dart';
import '../theme/app_colors.dart';
import 'global_strip.dart';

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
        return const GlobalStrip(
          icon: Icons.no_accounts_rounded,
          message: kSessioneScadutaMessage,
          tone: AppColors.error,
        );
      },
    );
  }
}
