import '../../core/models/fantagiornata_model.dart';
import '../../core/models/giornata_score_model.dart';

/// Logica PURA condivisa delle pagelle (Home, Squadra), testabile senza UI.

enum StatoPunteggio {
  provvisorio('Risultato provvisorio'),
  ufficiale('Risultato ufficiale'),
  rettificato('Risultato rettificato');

  const StatoPunteggio(this.etichetta);
  final String etichetta;
}

StatoPunteggio statoPunteggioDa(
  GiornataScoreModel score,
  FantagiornataModel? giornata,
) {
  final pipeline = giornata?.statoPipeline;
  final pubblicata = giornata?.pubblicataAt;
  final ricalcolo = score.calcoloEseguitoAt;
  final calcoloIniziale = score.calcolatoAt;
  if (giornata?.stato != StatoGiornata.calcolata ||
      (pipeline != null && pipeline != 'published') ||
      (pubblicata != null && ricalcolo?.isAfter(pubblicata) == true)) {
    return StatoPunteggio.provvisorio;
  }
  if ((score.correzioneAdmin ?? 0) != 0 ||
      (calcoloIniziale != null &&
          ricalcolo?.isAfter(calcoloIniziale) == true)) {
    return StatoPunteggio.rettificato;
  }
  return StatoPunteggio.ufficiale;
}

String motivoPanchina(String? codice) => switch (codice) {
  'fuoriRosa' => 'Fuori rosa alla scadenza',
  'senzaVoto' => 'Nessun voto utile',
  'nessunoSlotNelBlocco' => 'Nessuna assenza nel blocco',
  'precedenzaPanchina' => 'Precedenza ad altre riserve',
  'datoIndeterminabile' => 'Motivo non disponibile',
  _ => 'Non utilizzato',
};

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

/// Motivo del punteggio d'ufficio, come lo scrive il motore di calcolo in
/// `users/{uid}/scores/{gid}.ufficioMotivo` (gestfyp
/// `functions/phases/calcolo.js`).
enum MotivoUfficio {
  /// Campionato: alla deadline nessuna formazione valida (LS-001 §4).
  formazioneMancante,

  /// Rosa completata dopo la deadline della giornata (delibera PA-03).
  iscrizioneTardiva,

  /// Torneo: nessuna scheda di pronostici valida alla deadline (TP-001 §3).
  schedaMancante,
}

/// Il motivo letto dallo score, o `null` se assente o sconosciuto.
///
/// Un valore che il client non conosce vale come nessun motivo: meglio un
/// testo neutro che attribuire all'utente una causa che non è la sua.
MotivoUfficio? motivoUfficioDa(String? raw) {
  for (final m in MotivoUfficio.values) {
    if (m.name == raw) return m;
  }
  return null;
}

/// Titolo del riquadro d'ufficio.
String titoloUfficio(String? motivo) => switch (motivoUfficioDa(motivo)) {
  MotivoUfficio.formazioneMancante => 'Formazione non inserita',
  // Non «iscrizione»: nell'app l'iscrizione è quella fatta sul sito, mentre
  // il motore guarda `rosterCompletatoAt` > deadline (gestfyp eligibility.js).
  MotivoUfficio.iscrizioneTardiva => 'Rosa completata dopo la deadline',
  MotivoUfficio.schedaMancante => 'Scheda di pronostici non inserita',
  null => 'Punteggio d\'ufficio',
};

/// Causa del punteggio d'ufficio, come frase senza punto finale; `null`
/// quando il motivo non è noto, e allora il testo non ne nomina alcuna.
///
/// Le frasi non citano paragrafi del regolamento: il paragrafo citato in
/// precedenza non esisteva (#105).
String? causaUfficio(String? motivo) => switch (motivoUfficioDa(motivo)) {
  MotivoUfficio.formazioneMancante =>
    'Alla deadline non risultava salvata alcuna formazione valida',
  MotivoUfficio.iscrizioneTardiva =>
    'La rosa è stata completata dopo la deadline di questa giornata',
  MotivoUfficio.schedaMancante =>
    'Alla deadline non risultava salvata alcuna scheda di pronostici valida',
  null => null,
};

/// Riga breve del verdetto in Home.
String sintesiUfficio(String? motivo) => switch (motivoUfficioDa(motivo)) {
  MotivoUfficio.formazioneMancante =>
    'Nessuna formazione valida alla deadline.',
  MotivoUfficio.iscrizioneTardiva =>
    'Rosa completata dopo la deadline di questa giornata.',
  MotivoUfficio.schedaMancante =>
    'Nessuna scheda di pronostici valida alla deadline.',
  null => 'Punteggio d\'ufficio per questa giornata.',
};

/// Sintesi di una riga del perché di un voto: «2 × Vittoria · Jolly ·
/// B1M ×0,95» (audit UI del 15/10/2026, intervento 6).
///
/// Gli eventi con la stessa etichetta si contano invece di ripetersi; quelli
/// con un moltiplicatore lo portano accanto. Le etichette arrivano dal
/// motore di calcolo così come sono: niente plurali ricostruiti qui, che
/// sarebbero indovinati. Vuota quando il voto non ha eventi.
String sintesiVoto(VotoBreakdown breakdown) {
  final conteggi = <String, int>{};
  final moltiplicatori = <String>[];
  for (final e in breakdown.eventi) {
    final label = e.label.trim();
    if (label.isEmpty) continue;
    final m = e.moltiplicatore;
    if (m != null) {
      moltiplicatori.add('$label ×${_cifra(m)}');
    } else {
      conteggi[label] = (conteggi[label] ?? 0) + 1;
    }
  }
  return [
    for (final MapEntry(key: label, value: n) in conteggi.entries)
      n > 1 ? '$n × $label' : label,
    ...moltiplicatori,
  ].join(' · ');
}

/// Cifra all'italiana, senza zeri inutili: `0,95`, `2`.
String _cifra(double v) => v
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');
