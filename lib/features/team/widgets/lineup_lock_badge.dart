import 'package:flutter/material.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/status_banner.dart';

/// Stato informativo a finestra chiusa: sostituisce il bottone di modifica
/// con il motivo del blocco e quando riaprirà.
class LineupLockBadge extends StatelessWidget {
  final FinestraSchieramento finestra;

  const LineupLockBadge({super.key, required this.finestra});

  @override
  Widget build(BuildContext context) {
    final riapertura = finestra.prossimaApertura;
    final giornata = finestra.giornataTarget;
    return StatusBanner(
      kind: StatusKind.warning,
      icon: Icons.lock_rounded,
      title: 'Formazione bloccata',
      message: riapertura != null
          ? '${giornata != null ? 'Giornata ${giornata.numero} in corso. ' : ''}'
                'Riapre ${formatScadenzaIt(riapertura)}.'
          : 'Riapre alla conclusione della giornata.',
    );
  }
}
