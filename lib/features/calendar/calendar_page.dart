import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/services/season_service.dart';
import '../../core/theme/app_colors.dart';
import 'formazione_giornata_view.dart';

/// Calendario completo delle giornate (sola lettura). Raggiungibile
/// toccando la card "prossima giornata" in Home. Mostra stato, data
/// d'inizio e deadline di schieramento di ogni giornata.
class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Calendario',
          style: TextStyle(
            color: AppColors.brandBlue,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: StreamBuilder<List<FantagiornataModel>>(
        stream: SeasonService().giornateStream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.brandBlue),
            );
          }
          if (snap.hasError) {
            return _messaggio(
              Icons.wifi_off,
              'Impossibile caricare il calendario.\nRiprova più tardi.',
            );
          }
          final giornate = snap.data ?? const [];
          if (giornate.isEmpty) {
            return _messaggio(
              Icons.event_busy_rounded,
              'Nessuna giornata in programma.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: giornate.length,
            itemBuilder: (context, i) => _GiornataCard(g: giornate[i]),
          );
        },
      ),
    );
  }

  Widget _messaggio(IconData icona, String testo) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icona, size: 48, color: AppColors.textDisabled),
          const SizedBox(height: 12),
          Text(testo, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _GiornataCard extends StatelessWidget {
  const _GiornataCard({required this.g});

  final FantagiornataModel g;

  @override
  Widget build(BuildContext context) {
    final (etichetta, colore) = _stato(g.stato);
    // Un SOLO momento chiave: la deadline coincide con la chiusura delle
    // formazioni e l'inizio della giornata (niente più "Schieri entro"
    // separato). Fallback a dataInizio se la deadline non è impostata.
    final momento = g.deadline ?? g.dataInizio;
    return InkWell(
      // Tap ⇒ formazione della giornata in sola lettura (E1).
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        // Giornata non ancora aperta ⇒ non c'è formazione da consultare:
        // piccolo avviso e nessuna navigazione (richiesta esplicita).
        if (g.stato == StatoGiornata.programmata) {
          final apre = g.aperturaAt;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  apre == null
                      ? 'La ${g.numero}ª giornata non è ancora aperta.'
                      : 'La ${g.numero}ª giornata si apre '
                            '${_data(apre)}.',
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
              ),
            );
          return;
        }
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FormazioneGiornataView(uid: uid, giornata: g),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.brandBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${g.numero}',
                    style: const TextStyle(
                      color: AppColors.brandBlue,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      height: 1,
                    ),
                  ),
                  const Text(
                    'GIORN.',
                    style: TextStyle(
                      color: AppColors.brandBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 8,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // La DATA è l'informazione principale (a colpo d'occhio).
                  Text(
                    momento == null ? 'Data da definire' : _data(momento),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Inizio giornata e chiusura formazioni',
                    style: TextStyle(
                      color: AppColors.textDisabled,
                      fontSize: 11,
                    ),
                  ),
                  // L'apertura è l'altro estremo della finestra: senza, una
                  // giornata "In programma" non dice quando diventerà
                  // schierabile e la Home sembra contraddire il calendario.
                  if (g.stato == StatoGiornata.programmata &&
                      g.aperturaAt != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Formazioni dal ${_data(g.aperturaAt!)}',
                      style: const TextStyle(
                        color: AppColors.brandBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colore.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                etichetta,
                style: TextStyle(
                  color: colore,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  (String, Color) _stato(StatoGiornata s) => switch (s) {
    StatoGiornata.programmata => ('In programma', AppColors.textSecondary),
    StatoGiornata.aperta => ('Schierabile', AppColors.successInk),
    StatoGiornata.chiusa => ('In attesa voti', AppColors.warning),
    StatoGiornata.calcolata => ('Conclusa', AppColors.brandBlue),
  };

  String _data(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$dd/$mm ore $hh:$min';
  }
}
