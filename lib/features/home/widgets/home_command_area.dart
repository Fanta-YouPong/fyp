import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/services/scores_repository.dart';
import '../../../core/theme/app_tokens.dart';
import 'next_matchday_card.dart';
import 'verdict_command_card.dart';

/// La testa della Home: **la superficie di comando e ciò che la accompagna**.
///
/// Esiste come un widget solo perché la regola che governa questa zona è una
/// sola: *un blocco navy per schermata*. Il verdetto dell'ultima giornata e la
/// prossima giornata competono per quel posto, e chi lo occupa dipende dai
/// dati — non da come è scritta la pagina. Tenerli in due widget indipendenti
/// significava lasciare a chi compone la Home il compito di non montarne due,
/// che è esattamente il tipo di regola che si perde alla prima modifica.
///
/// - C'è un punteggio calcolato ⇒ **il comando è il verdetto**, e la prossima
///   giornata scende ad avviso contestuale sotto di esso. È la composizione
///   del design approvato.
/// - Non c'è ancora alcun punteggio ⇒ **il comando è la prossima giornata**.
///   Il design non copre questo caso (mostra sempre un verdetto): è
///   un'estrapolazione dichiarata, e sceglie di non lasciare la Home senza
///   superficie di comando all'inizio della stagione, quando l'unica cosa da
///   fare è proprio schierare.
class HomeCommandArea extends StatefulWidget {
  const HomeCommandArea({
    super.key,
    required this.uid,
    required this.onOpenMatchday,
    required this.rosaCompleta,
    this.nextMatchday,
    this.loadScore,
    this.now,
  });

  final String uid;

  /// Senza rosa non si schiera: la superficie di comando tiene il conto alla
  /// rovescia ma non offre l'azione. Vedi [NextMatchdayCard.rosaCompleta].
  final bool rosaCompleta;

  /// Apre la pagella della giornata mostrata dal verdetto.
  final ValueChanged<String> onOpenMatchday;

  /// Costruttore della prossima giornata nella presentazione decisa qui.
  /// Iniettabile perché i test possano montarla con una finestra finta.
  final Widget Function(NextMatchdayPresentation)? nextMatchday;

  final Future<GiornataScoreModel?> Function()? loadScore;
  final DateTime Function()? now;

  @override
  State<HomeCommandArea> createState() => _HomeCommandAreaState();
}

class _HomeCommandAreaState extends State<HomeCommandArea> {
  /// `late`: costruire il repository tocca `FirebaseFirestore.instance`, che in
  /// un widget test non è inizializzato. Con [HomeCommandArea.loadScore]
  /// iniettato il ramo `??` non lo raggiunge mai, quindi non deve nemmeno
  /// esistere.
  late final ScoresRepository _repo = ScoresRepository();
  late Future<GiornataScoreModel?> _scoreFuture;

  @override
  void initState() {
    super.initState();
    _scoreFuture = _loadScore();
  }

  @override
  void didUpdateWidget(HomeCommandArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.loadScore != widget.loadScore) {
      _scoreFuture = _loadScore();
    }
  }

  /// La fonte unica delle letture punteggi è il repository: la query locale
  /// era identica riga per riga a `latestScore`, e duplicarla significava
  /// avere due punti da aggiornare insieme.
  Future<GiornataScoreModel?> _loadScore() =>
      widget.loadScore?.call() ?? _repo.latestScore(widget.uid);

  Widget _next(NextMatchdayPresentation p) =>
      widget.nextMatchday?.call(p) ??
      NextMatchdayCard(presentation: p, rosaCompleta: widget.rosaCompleta);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GiornataScoreModel?>(
      future: _scoreFuture,
      builder: (context, snapshot) {
        final score = snapshot.data;
        if (score == null) {
          // Include l'attesa: finché non si sa se un verdetto esiste, la Home
          // mostra ciò che mostrava prima. Nessuno spazio riservato e poi
          // riempito — il design system non ha uno scheletro di caricamento e
          // non se ne inventa uno qui.
          return _next(NextMatchdayPresentation.command);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            VerdictCommandCard(
              score: score,
              now: widget.now,
              onOpen: () => widget.onOpenMatchday(score.giornataId),
            ),
            const SizedBox(height: AppSpacing.md),
            _next(NextMatchdayPresentation.banner),
          ],
        );
      },
    );
  }
}
