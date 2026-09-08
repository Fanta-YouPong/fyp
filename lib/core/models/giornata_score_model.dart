import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'fantagiornata_model.dart';
import 'schieramento_window.dart';

/// Evento che contribuisce al calcolo del voto finale.
class VotoEvento extends Equatable {
  final String codice;
  final String label;
  final double valore;
  final double? moltiplicatore;
  final String? icona;

  const VotoEvento({
    required this.codice,
    required this.label,
    required this.valore,
    this.moltiplicatore,
    this.icona,
  });

  factory VotoEvento.fromMap(Map<String, dynamic> map) {
    return VotoEvento(
      codice: map['codice'] as String,
      label: map['label'] as String,
      valore: (map['valore'] as num).toDouble(),
      moltiplicatore: (map['moltiplicatore'] as num?)?.toDouble(),
      icona: map['icona'] as String?,
    );
  }

  @override
  List<Object?> get props => [codice, label, valore, moltiplicatore, icona];
}

/// Dettaglio server-authoritative del calcolo di un voto.
class VotoBreakdown extends Equatable {
  final double base;
  final List<VotoEvento> eventi;
  final double preArrotondamento;
  final double delta;

  VotoBreakdown({
    required this.base,
    required List<VotoEvento> eventi,
    required this.preArrotondamento,
    required this.delta,
  }) : eventi = List.unmodifiable(eventi);

  factory VotoBreakdown.fromMap(Map<String, dynamic> map) {
    final rawEventi = map['eventi'] as List<dynamic>;
    return VotoBreakdown(
      base: (map['base'] as num).toDouble(),
      eventi: rawEventi
          .map(
            (evento) =>
                VotoEvento.fromMap(Map<String, dynamic>.from(evento as Map)),
          )
          .toList(growable: false),
      preArrotondamento: (map['preArrotondamento'] as num).toDouble(),
      delta: (map['delta'] as num).toDouble(),
    );
  }

  @override
  List<Object?> get props => [base, eventi, preArrotondamento, delta];
}

/// Riga di dettaglio del punteggio di uno slot titolare in una
/// fantagiornata.
class ScoreDetail extends Equatable {
  /// Chi produce il voto dello slot (titolare, oppure il subentrato).
  final String playerId;

  /// Il titolare originale dello slot (== [playerId] se non sostituito).
  final String titolareId;
  final double votoFinale;
  final VotoBreakdown? breakdown;
  // Il titolare era assente ed è stato rimpiazzato da un subentrante.
  final bool sostituito;
  // Nessun subentrante idoneo: applicato il voto politico (4).
  final bool votoPolitico;
  // Voto assegnato dall'admin SOLO per questo utente (campo Firestore
  // `override`; rinominato qui per non oscurare l'annotazione @override).
  final bool overrideVoto;

  const ScoreDetail({
    required this.playerId,
    String? titolareId,
    required this.votoFinale,
    this.breakdown,
    this.sostituito = false,
    this.votoPolitico = false,
    this.overrideVoto = false,
  }) : titolareId = titolareId ?? playerId;

  factory ScoreDetail.fromMap(Map<String, dynamic> map) {
    final playerId = (map['playerId'] ?? '').toString();
    final rawBreakdown = map['breakdown'];
    return ScoreDetail(
      playerId: playerId,
      titolareId: (map['titolareId'] ?? playerId).toString(),
      votoFinale: (map['votoFinale'] ?? 0).toDouble(),
      breakdown: rawBreakdown is Map
          ? VotoBreakdown.fromMap(Map<String, dynamic>.from(rawBreakdown))
          : null,
      sostituito: map['sostituito'] ?? false,
      votoPolitico: map['votoPolitico'] ?? false,
      overrideVoto: map['override'] ?? false,
    );
  }

  @override
  List<Object?> get props => [
    playerId,
    titolareId,
    votoFinale,
    breakdown,
    sostituito,
    votoPolitico,
    overrideVoto,
  ];
}

/// Scomposizione del punteggio di una Fantagiornata TORNEO
/// (FYP-CONTRACT-TP-001), come la scrive il motore di calcolo nel campo
/// `pronostici` dello score (`gestfyp/functions/phases/calcolo.js`).
///
/// `base` è `null` quando l'utente non aveva una scheda valida: in quel caso
/// il 44 d'ufficio sostituisce integralmente la giornata e NON riceve la base
/// 60 (§3). Non è un dato mancante, è la differenza fra i due casi.
class PronosticiScore extends Equatable {
  const PronosticiScore({
    this.base,
    this.puntiPronostici = 0,
    this.corrette = 0,
    this.errate = 0,
    this.annullate = 0,
    this.versioneScheda,
  });

  /// Base della scheda valida (60), oppure `null` col 44 d'ufficio.
  final double? base;

  /// Somma dei valori delle domande corrette e di quelle annullate (§5).
  final double puntiPronostici;

  final int corrette;
  final int errate;

  /// Domande annullate: valgono il valore pieno per chi ha una scheda valida.
  final int annullate;

  /// Versione della scheda applicata, cioè l'ultima salvata entro deadline.
  final int? versioneScheda;

  factory PronosticiScore.fromMap(Map<String, dynamic> map) => PronosticiScore(
    base: (map['base'] as num?)?.toDouble(),
    puntiPronostici: (map['puntiPronostici'] as num?)?.toDouble() ?? 0,
    corrette: (map['corrette'] as num?)?.toInt() ?? 0,
    errate: (map['errate'] as num?)?.toInt() ?? 0,
    annullate: (map['annullate'] as num?)?.toInt() ?? 0,
    versioneScheda: (map['versioneScheda'] as num?)?.toInt(),
  );

  @override
  List<Object?> get props => [
    base,
    puntiPronostici,
    corrette,
    errate,
    annullate,
    versioneScheda,
  ];
}

/// Punteggio di un utente in una fantagiornata.
/// Documento in `users/{uid}/scores/{giornataId}`.
/// Scritto SOLO dalla Cloud Function di calcolo (server-authoritative).
class GiornataScoreModel extends Equatable {
  final String giornataId;

  /// Punteggio FINALE (= calcolato + eventuale correzione admin).
  /// Il campo Firestore autoritativo è `punteggioFinale`; `punti` resta come
  /// alias retro-compatibile (lo score scritto dal motore valorizza entrambi).
  final double punti;
  final List<ScoreDetail> dettaglio;
  final DateTime? calcolatoAt;

  /// Voto d'ufficio 44: l'utente non aveva mai salvato una formazione
  /// (regolamento §8.7) oppure, nelle giornate Torneo, nessuna scheda di
  /// pronostici valida entro la deadline (TP-001 §3). In tal caso
  /// [dettaglio] è vuoto e [ufficioMotivo] dice quale dei due.
  final bool ufficio;

  /// Il `tipo` della Fantagiornata come lo scrive il motore di calcolo:
  /// `campionato`, `torneo` o `ci`. Distingue quale CONTRATTO ha prodotto
  /// questo punteggio, e quindi come va letto.
  final TipoGiornata tipo;

  /// Perché è stato assegnato il punteggio d'ufficio: `formazioneMancante`
  /// oppure `schedaMancante`. Vuoto quando [ufficio] è falso.
  final String? ufficioMotivo;

  /// Scomposizione della scheda di pronostici; presente solo nelle giornate
  /// giocate a pronostici.
  final PronosticiScore? pronostici;

  /// `true` quando la giornata è stata giocata con la scheda di pronostici
  /// invece che con la formazione.
  bool get aPronostici => giornataAPronostici(tipo);

  /// Totale della giornata come nome reale dello score (== [punti]): usato
  /// dalle Pagelle per non riferirsi a denominazioni inesistenti.
  double get punteggioFinale => punti;

  const GiornataScoreModel({
    required this.giornataId,
    this.punti = 0.0,
    this.dettaglio = const [],
    this.calcolatoAt,
    this.ufficio = false,
    this.tipo = TipoGiornata.campionato,
    this.ufficioMotivo,
    this.pronostici,
  });

  factory GiornataScoreModel.fromFirestore(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    final rawDettaglio = (map['dettaglio'] as List<dynamic>? ?? const []);
    final rawPronostici = map['pronostici'];
    return GiornataScoreModel(
      giornataId: doc.id,
      punti: (map['punti'] ?? map['punteggioFinale'] ?? 0).toDouble(),
      dettaglio: rawDettaglio
          .map((e) => ScoreDetail.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      calcolatoAt: (map['calcolatoAt'] as Timestamp?)?.toDate(),
      ufficio: map['ufficio'] ?? false,
      // Uno score senza `tipo` è di campionato: è quello che il motore
      // scriveva prima dei contratti 2026/27, e ricadere sul default è
      // esattamente ciò che quegli score significano.
      tipo: FantagiornataModel.tipoFromString(map['tipo'] as String?),
      ufficioMotivo: map['ufficioMotivo'] as String?,
      pronostici: rawPronostici is Map
          ? PronosticiScore.fromMap(Map<String, dynamic>.from(rawPronostici))
          : null,
    );
  }

  @override
  List<Object?> get props => [
    giornataId,
    punti,
    dettaglio,
    calcolatoAt,
    ufficio,
    tipo,
    ufficioMotivo,
    pronostici,
  ];
}
