import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/finestra_builder.dart';

/// Card della prossima giornata: countdown e stato del bottone derivano
/// dalla FINESTRA DI SCHIERAMENTO (blocco a dataInizio−15min, regola
/// ufficiale) — la stessa fonte di verità di pagina Squadra e banner
/// home, così le UI non si contraddicono mai. FinestraBuilder porta già
/// stream del calendario e tick al minuto per il countdown.
class NextMatchdayCard extends StatelessWidget {
  const NextMatchdayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      builder: (context, finestra) {
        if (finestra.giornataTarget == null) return _emptyState(context);
        return _matchdayCard(context, finestra);
      },
    );
  }

  Widget _matchdayCard(BuildContext context, FinestraSchieramento finestra) {
    final giornata = finestra.giornataTarget!;
    final aperta = finestra.aperta;
    final termine = finestra.termine;
    final countdown = aperta && termine != null
        ? formatCountdown(termine.difference(DateTime.now()))
        : 'In corso';
    final sottotitolo = aperta
        ? (termine == null
            ? 'Scadenza da definire'
            : 'Scadenza: ${formatScadenzaIt(termine)}')
        : (finestra.prossimaApertura == null
            ? 'Giornata in corso'
            : 'Riapre: ${formatScadenzaIt(finestra.prossimaApertura!)}');
    // Tutta la card apre il calendario completo; il bottone interno mantiene
    // il suo tap (Schiera formazione → /team).
    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.electricBlue, AppColors.electricBlue.withValues(alpha: 0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.electricBlue.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text('${giornata.numero}ª Giornata', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 6),
                  const Icon(Icons.calendar_month_rounded,
                      color: Colors.white70, size: 18),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  children: [
                    Icon(aperta ? Icons.timer_rounded : Icons.lock_rounded,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 4),
                    Text(countdown, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            sottotitolo,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: aperta ? () => context.go('/team') : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.electricBlue,
                disabledBackgroundColor: Colors.white38,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(aperta ? 'SCHIERA FORMAZIONE' : 'FORMAZIONE BLOCCATA',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: Colors.grey.shade400, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Calendario in arrivo. Tocca per vedere le giornate.',
                style: TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}
