import '../../core/models/giornata_score_model.dart';

/// Logica PURA condivisa delle pagelle (Home, Squadra), testabile senza UI.

/// Uno slot ha un voto reale quando il giocatore effettivo (titolare
/// presente o subentrato) ha ricevuto un voto valido. Il voto POLITICO
/// (nessun sostituto idoneo) NON è un voto reale: lo slot è "scoperto".
bool slotHaVotoReale(ScoreDetail slot) => !slot.votoPolitico;

/// Slot della formazione con voto reale, ordinati dal più alto al più
/// basso. Nel caso d'ufficio (`ufficio == true`, `dettaglio` vuoto) la
/// lista è vuota: la sezione va nascosta, mai rappresentata come voti
/// individuali.
List<ScoreDetail> pagelleOrdinate(GiornataScoreModel score) {
  if (score.ufficio) return const [];
  return score.dettaglio.where(slotHaVotoReale).toList()
    ..sort((a, b) => b.votoFinale.compareTo(a.votoFinale));
}

/// "I tuoi Top Players" (Home): tutti i giocatori con voto > 6; se sono
/// 3 o meno, si amplia ai primi 3 per voto (così la sezione mostra sempre
/// almeno i migliori). Vuota solo se non c'è alcun voto reale (⇒ sezione
/// nascosta). I voti politici/S.V. restano esclusi (via [pagelleOrdinate]).
List<ScoreDetail> topPlayers(GiornataScoreModel score) {
  final ordinati = pagelleOrdinate(score);
  final sopraSoglia = ordinati.where((s) => s.votoFinale > 6).toList();
  if (sopraSoglia.length > 3) return sopraSoglia;
  return ordinati.take(3).toList();
}

/// Etichetta breve della giornata dal suo id (es. "g01" → "Giornata 1").
String etichettaGiornata(String gid) {
  final digits = RegExp(r'\d+').firstMatch(gid)?.group(0);
  final n = digits == null ? null : int.tryParse(digits);
  return n == null ? 'Giornata ${gid.toUpperCase()}' : 'Giornata $n';
}
