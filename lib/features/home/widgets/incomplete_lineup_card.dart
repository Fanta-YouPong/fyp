import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../../core/widgets/status_banner.dart';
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
        //
        // `formazioneAperta` copre anche il caso in cui la finestra è aperta
        // ma la giornata si gioca a pronostici (TP-001 §1): lì una formazione
        // «incompleta» non manda perso niente, e l'avviso sarebbe un invito a
        // fare la cosa sbagliata.
        if (!finestra.formazioneAperta) return const SizedBox.shrink();
        return StreamBuilder<({List<String> titolari, List<String> panchina})?>(
          stream: _lineupStream,
          builder: (context, snap) {
            // Nessun flash del banner finché non è arrivato il primo dato
            // (il doc può legittimamente non esistere: hasData resta false).
            if (snap.connectionState != ConnectionState.active) {
              return const SizedBox.shrink();
            }
            final lineup = snap.data;
            final completa =
                lineup != null &&
                lineup.titolari.length == FypRules.totalTitolari &&
                lineup.panchina.length == FypRules.maxPanchina;
            if (completa) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: StatusBanner(
                kind: StatusKind.info,
                icon: Icons.groups_rounded,
                title: 'Formazione da schierare',
                message:
                    'La tua rosa è pronta: schiera ${FypRules.totalTitolari} '
                    'titolari e ${FypRules.maxPanchina} panchinari prima del '
                    'blocco.',
                action: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => context.go('/team'),
                    child: const Text('SCHIERA LA FORMAZIONE'),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
