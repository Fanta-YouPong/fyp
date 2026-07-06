import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/services/season_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format_it.dart';

/// Card della prossima giornata con countdown live verso la deadline.
class NextMatchdayCard extends StatefulWidget {
  const NextMatchdayCard({super.key});

  @override
  State<NextMatchdayCard> createState() => _NextMatchdayCardState();
}

class _NextMatchdayCardState extends State<NextMatchdayCard> {
  final SeasonService _seasonService = SeasonService();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Aggiornamento al minuto: sufficiente per un countdown Xg Yh Zm.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FantagiornataModel>>(
      stream: _seasonService.giornateStream,
      builder: (context, snapshot) {
        final giornate = snapshot.data ?? const <FantagiornataModel>[];
        final giornata = prossimaGiornata(giornate, DateTime.now());
        if (giornata == null) {
          return _emptyState(snapshot.connectionState == ConnectionState.waiting);
        }
        return _matchdayCard(context, giornata);
      },
    );
  }

  Widget _matchdayCard(BuildContext context, FantagiornataModel giornata) {
    final scadenza = giornata.deadline ?? giornata.dataInizio;
    final countdown =
        scadenza == null ? '—' : formatCountdown(scadenza.difference(DateTime.now()));
    final schierabile = giornata.isSchierabile;
    return Container(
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
              Text('${giornata.numero}ª Giornata', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 4),
                    Text(countdown, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            scadenza == null ? 'Scadenza da definire' : 'Scadenza: ${formatScadenzaIt(scadenza)}',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: schierabile ? () => context.go('/team') : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.electricBlue,
                disabledBackgroundColor: Colors.white38,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(schierabile ? 'SCHIERA FORMAZIONE' : 'FORMAZIONE NON ANCORA APERTA',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(bool loading) {
    return Container(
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
          Expanded(
            child: Text(
              loading ? 'Caricamento calendario…' : 'Calendario in arrivo. Nessuna giornata in programma.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
