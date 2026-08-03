import 'package:flutter/material.dart';

import '../services/regole_sentinella.dart';

/// Striscia mostrata quando le regole di gioco del client non coincidono con
/// quelle applicate dal server (X-03).
///
/// È un avviso, non un blocco: il server resta l'autorità e rifiuta comunque
/// ciò che non è valido, quindi impedire di giocare sarebbe una punizione per
/// un problema di aggiornamento. Quello che serve all'utente è sapere PERCHÉ
/// l'app si comporta in modo strano — altrimenti l'unico sintomo è un
/// pulsante spento senza spiegazione.
///
/// Compare solo dopo un salvataggio: la firma del server arriva insieme alla
/// risposta di `saveRoster`/`saveLineup`. Prima non c'è nulla da confrontare,
/// e inventarsi un allarme prima di avere il dato sarebbe peggio del silenzio.
class RegoleDisallineateBanner extends StatelessWidget {
  const RegoleDisallineateBanner({super.key, RegoleSentinella? sentinella})
    : sentinellaOverride = sentinella;

  final RegoleSentinella? sentinellaOverride;

  @override
  Widget build(BuildContext context) {
    final sentinella = sentinellaOverride ?? RegoleSentinella.istanza;
    return ValueListenableBuilder<String?>(
      valueListenable: sentinella.firmaServerDivergente,
      builder: (context, firma, _) {
        final avviso = sentinella.avviso;
        if (avviso == null) return const SizedBox.shrink();
        return Material(
          color: const Color(0xFFB45309),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.system_update_alt_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      avviso,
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
