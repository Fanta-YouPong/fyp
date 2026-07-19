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
    final nonAncoraAperta =
        finestra.motivo == MotivoFinestraSchieramento.nonAncoraAperta;
    // Era un Container che leggeva shade300/shade900 da un MaterialColor.
    // La forma e' quella di StatusBanner: icona, titolo, messaggio.
    return StatusBanner(
      kind: StatusKind.warning,
      icon: Icons.lock_rounded,
      title: 'Formazione bloccata',
      message: nonAncoraAperta ? kLineupNotOpenMessage : kLineupLockedMessage,
    );
  }
}
