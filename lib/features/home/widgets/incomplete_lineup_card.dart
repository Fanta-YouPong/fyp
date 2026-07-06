import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../team/services/lineup_service.dart';

/// CTA "hai un'azione da fare": visibile finché la formazione salvata non è
/// completa (11 titolari + 5 panchinari), con finestra di schieramento
/// aperta. Si nasconde DA SOLO al salvataggio (stream su lineups/current) e
/// a finestra chiusa. Decide autonomamente la propria visibilità: il
/// chiamante la monta solo quando la rosa è completa.
class IncompleteLineupCard extends StatefulWidget {
  final String uid;

  const IncompleteLineupCard({super.key, required this.uid});

  @override
  State<IncompleteLineupCard> createState() => _IncompleteLineupCardState();
}

class _IncompleteLineupCardState extends State<IncompleteLineupCard> {
  // Stream creato una sola volta (pattern anti-risottoscrizione della home).
  late final Stream<({List<String> titolari, List<String> panchina})?>
      _lineupStream = LineupService().savedLineupStream(widget.uid);

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      builder: (context, finestra) {
        // Finestra chiusa: la formazione è bloccata di fatto, nessuna
        // azione possibile ⇒ nessun banner (scelta esplicita di design).
        if (!finestra.aperta) return const SizedBox.shrink();
        return StreamBuilder<({List<String> titolari, List<String> panchina})?>(
          stream: _lineupStream,
          builder: (context, snap) {
            // Nessun flash del banner finché non è arrivato il primo dato
            // (il doc può legittimamente non esistere: hasData resta false).
            if (snap.connectionState != ConnectionState.active) {
              return const SizedBox.shrink();
            }
            final lineup = snap.data;
            final completa = lineup != null &&
                lineup.titolari.length == FypRules.totalTitolari &&
                lineup.panchina.length == FypRules.maxPanchina;
            if (completa) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: AppColors.electricBlue.withValues(alpha: 0.3),
                      width: 2),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.electricBlue.withValues(alpha: 0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.groups_rounded, color: AppColors.electricBlue),
                        SizedBox(width: 8),
                        Text('Formazione da schierare',
                            style: TextStyle(
                                color: AppColors.electricBlue,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'La tua rosa è pronta: schiera ${FypRules.totalTitolari} titolari '
                      'e ${FypRules.maxPanchina} panchinari prima del blocco.',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => context.go('/team'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.electricBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('SCHIERA LA FORMAZIONE',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
