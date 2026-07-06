import 'package:flutter/material.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/utils/date_format_it.dart';

/// Stato informativo a finestra chiusa: sostituisce il bottone di modifica
/// con il motivo del blocco e quando riaprirà.
class LineupLockBadge extends StatelessWidget {
  final FinestraSchieramento finestra;

  const LineupLockBadge({super.key, required this.finestra});

  @override
  Widget build(BuildContext context) {
    final riapertura = finestra.prossimaApertura;
    final giornata = finestra.giornataTarget;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_rounded, color: Colors.orange.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Formazione bloccata',
                    style: TextStyle(
                        color: Colors.orange.shade900,
                        fontWeight: FontWeight.w900,
                        fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  riapertura != null
                      ? '${giornata != null ? 'Giornata ${giornata.numero} in corso. ' : ''}'
                          'Riapre ${formatScadenzaIt(riapertura)}.'
                      : 'Riapre alla conclusione della giornata.',
                  style:
                      TextStyle(color: Colors.orange.shade900, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
