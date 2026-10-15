import 'package:equatable/equatable.dart';

import 'fantagiornata_model.dart';
import 'giornata_score_model.dart';

/// Il voto di un atleta nell'ultima giornata calcolata, come lo mostra la
/// scheda atleta (audit UI del 15/10/2026, intervento 6).
class UltimoVotoAtleta extends Equatable {
  const UltimoVotoAtleta({
    required this.giornata,
    required this.voto,
    this.dettaglio,
  });

  final FantagiornataModel giornata;

  /// Voto pubblico della vista `results`. `null` = S.V. o assente.
  final double? voto;

  /// Lo slot della PROPRIA pagella, quando l'atleta era fra i propri
  /// titolari: porta la scomposizione del voto. La vista pubblica `results`
  /// non la porta, quindi per un atleta altrui resta `null`.
  final ScoreDetail? dettaglio;

  @override
  List<Object?> get props => [giornata, voto, dettaglio];
}
