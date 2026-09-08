/// SCHEDA DI 10 PRONOSTICI DELLE FANTAGIORNATE TORNEO — FYP-CONTRACT-TP-001.
///
/// Modelli di sola lettura del contenuto REDAZIONALE (le domande, scritte
/// dall'amministrazione in `fantagiornate/{gid}/domande`) e della scheda
/// dell'utente (`users/{uid}/predictions/{gid}`, scritta soltanto dalla
/// callable `savePronostici`).
///
/// Qui non si calcola nessun punteggio: il motore sta in gestfyp
/// (`functions/predictions.js`) ed è l'unica autorità su esiti e totali. Al
/// client servono la struttura, per presentarla, e la struttura è fissa.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Tipologia di una domanda: determina il valore in punti (TP-001 §2).
enum TierPronostico {
  standard(1, 'Standard'),
  intermediate(3, 'Intermedio'),
  premium(5, 'Premium');

  const TierPronostico(this.punti, this.etichetta);

  /// Valore pieno della domanda, se la risposta è corretta.
  final int punti;

  /// Nome della tipologia come lo legge il giocatore.
  final String etichetta;

  /// Parsing dal campo `tier` di Firestore; `null` se sconosciuto.
  ///
  /// Un tier che non riconosciamo NON diventa `standard`: mostrare «vale 1
  /// punto» su una domanda che ne vale 5 è peggio che non mostrarla.
  static TierPronostico? fromString(String? value) {
    for (final t in TierPronostico.values) {
      if (t.name == value) return t;
    }
    return null;
  }
}

/// Ciclo di vita di una domanda (TP-001 §6).
enum StatoDomanda {
  draft,
  published,
  locked,
  resolved,
  annulled;

  static StatoDomanda fromString(String? value) => StatoDomanda.values
      .firstWhere((s) => s.name == value, orElse: () => StatoDomanda.draft);
}

/// Struttura fissa della scheda (`TOURNAMENT_PREDICTIONS_V1`).
///
/// SPECCHIO di `functions/predictions.js` in gestfyp: 3 Standard da 1, 4
/// Intermedi da 3, 3 Premium da 5, base 60 con scheda valida, massimo 90,
/// 44 d'ufficio senza scheda valida entro la deadline. Il client non decide
/// nulla di tutto ciò — lo mostra, e il server lo applica.
abstract final class PronosticiRules {
  /// Quante domande per ciascuna tipologia.
  static const Map<TierPronostico, int> domandePerTier = {
    TierPronostico.standard: 3,
    TierPronostico.intermediate: 4,
    TierPronostico.premium: 3,
  };

  /// Totale delle domande di una scheda.
  static const int numDomande = 10;

  /// Punteggio di partenza di una scheda valida entro deadline (§3).
  static const int base = 60;

  /// Massimo ordinario: base più tutti i pronostici corretti (§3).
  static const int massimo = 90;

  /// Punteggio d'ufficio senza scheda valida entro deadline (§3).
  static const int ufficio = 44;

  /// Ordine di presentazione: quello del contratto, dal meno al più pesante.
  static const List<TierPronostico> ordineTier = [
    TierPronostico.standard,
    TierPronostico.intermediate,
    TierPronostico.premium,
  ];
}

/// Una delle 10 domande di una Fantagiornata Torneo.
///
/// La `soluzione` NON è in questo modello: prima della risoluzione il campo è
/// nullo sul documento, e leggerlo dal client non aggiungerebbe niente a chi
/// deve rispondere. Gli esiti si leggono dallo score, dopo il calcolo.
class DomandaPronostico extends Equatable {
  const DomandaPronostico({
    required this.questionId,
    required this.tier,
    required this.points,
    required this.testo,
    required this.opzioni,
    required this.stato,
    this.versione = 1,
  });

  final String questionId;

  /// `null` quando il tier salvato non è riconosciuto: la domanda resta
  /// mostrabile, ma senza dichiarare una tipologia inventata.
  final TierPronostico? tier;

  /// Valore in punti come lo dichiara il documento. È il `points` del
  /// backend, non quello dedotto dal tier: se i due divergono è un problema
  /// redazionale, e mostrare il valore reale è l'unico modo di accorgersene.
  final int points;

  final String testo;
  final List<String> opzioni;
  final StatoDomanda stato;
  final int versione;

  /// `true` quando la domanda accetta ancora risposte.
  ///
  /// Specchio di `STATI_APERTI` in `functions/predictions_save.js`: solo
  /// `published`. Una `locked` è un congelamento anticipato deciso
  /// dall'amministrazione, e il server rifiuterebbe comunque il salvataggio.
  bool get accettaRisposte => stato == StatoDomanda.published;

  factory DomandaPronostico.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? const {};
    final tier = TierPronostico.fromString(map['tier'] as String?);
    return DomandaPronostico(
      questionId: doc.id,
      tier: tier,
      // Senza `points` sul documento vale quello della tipologia: è la sola
      // deduzione consentita, ed è quella che il contratto impone (§2).
      points: (map['points'] as num?)?.toInt() ?? tier?.punti ?? 0,
      testo: (map['testo'] as String?) ?? '',
      opzioni: [
        for (final o in (map['opzioni'] as List<dynamic>? ?? const []))
          o.toString(),
      ],
      stato: StatoDomanda.fromString(map['stato'] as String?),
      versione: (map['versione'] as num?)?.toInt() ?? 1,
    );
  }

  @override
  List<Object?> get props => [
    questionId,
    tier,
    points,
    testo,
    opzioni,
    stato,
    versione,
  ];
}

/// Ordine di presentazione delle domande: per tipologia (§2), poi per
/// `questionId`.
///
/// Firestore restituisce i documenti in ordine di id, che non ha nulla a che
/// vedere con la struttura `3 + 4 + 3`. Ordinare qui è ciò che rende la
/// scheda uguale a se stessa a ogni apertura e per tutti.
List<DomandaPronostico> ordinaDomande(List<DomandaPronostico> domande) {
  final ordinate = [...domande];
  int rango(TierPronostico? t) =>
      t == null ? PronosticiRules.ordineTier.length : t.index;
  ordinate.sort((a, b) {
    final d = rango(a.tier).compareTo(rango(b.tier));
    if (d != 0) return d;
    return a.questionId.compareTo(b.questionId);
  });
  return ordinate;
}

/// La scheda dell'utente per una Fantagiornata Torneo.
///
/// Documento `users/{uid}/predictions/{gid}`: lo scrive SOLO la callable
/// `savePronostici` (le rules vietano la scrittura dal client). Qui si legge.
class SchedaPronostici extends Equatable {
  const SchedaPronostici({
    required this.giornataId,
    this.risposte = const {},
    this.versione = 0,
    this.savedAt,
    this.valida = true,
  });

  final String giornataId;

  /// `questionId` → opzione scelta. Una domanda senza voce qui è in bianco,
  /// che TP-001 §3 ammette: vale zero, come una sbagliata.
  final Map<String, String> risposte;

  final int versione;
  final DateTime? savedAt;
  final bool valida;

  /// Scheda mai salvata: la distinzione con «salvata vuota» conta, perché
  /// senza scheda valida entro deadline il punteggio è 44 d'ufficio (§3).
  bool get esiste => versione > 0;

  factory SchedaPronostici.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? const {};
    final risposte = map['risposte'];
    return SchedaPronostici(
      giornataId: doc.id,
      risposte: {
        if (risposte is Map)
          for (final e in risposte.entries)
            e.key.toString(): e.value.toString(),
      },
      versione: (map['versione'] as num?)?.toInt() ?? 0,
      savedAt: (map['savedAt'] as Timestamp?)?.toDate(),
      valida: map['valida'] as bool? ?? true,
    );
  }

  @override
  List<Object?> get props => [giornataId, risposte, versione, savedAt, valida];
}

/// Esito del salvataggio, come lo restituisce `savePronostici`.
class EsitoSalvataggioScheda extends Equatable {
  const EsitoSalvataggioScheda({
    required this.versione,
    required this.domandeRisposte,
    required this.totaleDomande,
  });

  final int versione;
  final int domandeRisposte;
  final int totaleDomande;

  @override
  List<Object?> get props => [versione, domandeRisposte, totaleDomande];
}
