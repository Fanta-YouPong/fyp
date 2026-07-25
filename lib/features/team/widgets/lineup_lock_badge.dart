import 'package:flutter/material.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/widgets/status_banner.dart';

/// Stato informativo a finestra chiusa: sostituisce il bottone di modifica
/// con il motivo del blocco senza promettere una data di riapertura.
class LineupLockBadge extends StatelessWidget {
  final FinestraSchieramento finestra;

  const LineupLockBadge({super.key, required this.finestra});

  @override
  Widget build(BuildContext context) {
    // Titolo e messaggio seguono il motivo: "bloccata" e "in attesa del
    // calcolo" sono situazioni diverse e l'utente deve poterle distinguere.
    // Il testo vive in FinestraSchieramento.messaggio, fonte unica.
    final attesa = finestra.motivo == MotivoFinestraSchieramento.attesaCalcolo;
    // "Non ancora aperta" non e' un blocco: e' un appuntamento. Chiamarla
    // "bloccata" farebbe sospettare un guasto proprio mentre tutto funziona.
    final nonAperta =
        finestra.motivo == MotivoFinestraSchieramento.nonAncoraAperta;
    // Era un Container che leggeva shade300/shade900 da un MaterialColor.
    // La forma e' quella di StatusBanner: icona, titolo, messaggio.
    return StatusBanner(
      kind: nonAperta ? StatusKind.info : StatusKind.warning,
      icon: attesa
          ? Icons.hourglass_top_rounded
          : nonAperta
          ? Icons.schedule_rounded
          : Icons.lock_rounded,
      title: attesa
          ? 'Punteggi in calcolo'
          : nonAperta
          ? 'Formazioni non ancora aperte'
          : 'Formazione bloccata',
      message: finestra.messaggio,
    );
  }
}
