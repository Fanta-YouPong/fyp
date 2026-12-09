import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../utils/dati_remoti.dart';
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

  /// #50.1 — un evento senza `label` (o con un `valore` non numerico) non
  /// deve far cadere Home e pagelle: si mostra quel che c'e'.
  factory VotoEvento.fromMap(Map<String, dynamic> map) {
    return VotoEvento(
      codice: testoRemoto(map['codice'], 'evento.codice'),
      label: testoRemoto(map['label'], 'evento.label'),
      valore: numeroRemoto(map['valore'], 'evento.valore'),
      moltiplicatore: numeroRemotoOpt(
        map['moltiplicatore'],
        'evento.moltiplicatore',
      ),
      icona: map['icona'] == null
          ? null
          : testoRemoto(map['icona'], 'evento.icona'),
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
  final bool datiCompleti;
  final bool baseDisponibile;

  VotoBreakdown({
    required this.base,
    required List<VotoEvento> eventi,
    required this.preArrotondamento,
    required this.delta,
    this.datiCompleti = true,
    this.baseDisponibile = true,
  }) : eventi = List.unmodifiable(eventi);

  /// #50.2 — `eventi` assente o di forma inattesa vale elenco vuoto: il voto
  /// finale resta leggibile anche senza la sua scomposizione.
  factory VotoBreakdown.fromMap(Map<String, dynamic> map) {
    final eventi = mappeRemote(map['eventi'], 'breakdown.eventi');
    bool finito(Object? valore) => valore is num && valore.isFinite;
    double leggi(String chiave) {
      final valore = numeroRemoto(map[chiave], 'breakdown.$chiave');
      return valore.isFinite ? valore : 0;
    }

    final dichiarati = map['eventi'];
    final validi = eventi
        .map((raw) {
          final evento = VotoEvento.fromMap(raw);
          return finito(raw['valore']) ? evento : null;
        })
        .nonNulls
        .toList();
    return VotoBreakdown(
      base: leggi('base'),
      eventi: validi,
      preArrotondamento: leggi('preArrotondamento'),
      delta: leggi('delta'),
      baseDisponibile: finito(map['base']),
      datiCompleti:
          finito(map['base']) &&
          finito(map['preArrotondamento']) &&
          finito(map['delta']) &&
          dichiarati is List &&
          validi.length == dichiarati.length,
    );
  }

  @override
  List<Object?> get props => [
    base,
    eventi,
    preArrotondamento,
    delta,
    datiCompleti,
    baseDisponibile,
  ];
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
    final playerId = testoRemoto(map['playerId'], 'dettaglio.playerId');
    final breakdown = mappaRemota(map['breakdown'], 'dettaglio.breakdown');
    return ScoreDetail(
      playerId: playerId,
      titolareId: testoRemoto(
        map['titolareId'],
        'dettaglio.titolareId',
        fallback: playerId,
      ),
      votoFinale: numeroRemoto(map['votoFinale'], 'dettaglio.votoFinale'),
      breakdown: breakdown == null ? null : VotoBreakdown.fromMap(breakdown),
      sostituito: booleanoRemoto(map['sostituito'], 'dettaglio.sostituito'),
      votoPolitico: booleanoRemoto(
        map['votoPolitico'],
        'dettaglio.votoPolitico',
      ),
      overrideVoto: booleanoRemoto(map['override'], 'dettaglio.override'),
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
enum EsitoPronostico { corretta, errata, annullata, nonRisposta }

class DettaglioPronostico extends Equatable {
  const DettaglioPronostico({
    required this.questionId,
    required this.esito,
    required this.risposta,
    required this.soluzioni,
    required this.puntiAssegnati,
  });

  final String questionId;
  final EsitoPronostico esito;
  final String? risposta;
  final List<String> soluzioni;
  final double puntiAssegnati;

  static DettaglioPronostico? leggi(Object? value) {
    if (value is! Map) return null;
    final id = value['questionId'];
    final esito = EsitoPronostico.values
        .where((esito) => esito.name == value['esito'])
        .firstOrNull;
    final punti = value['puntiAssegnati'];
    if (id is! String ||
        id.trim().isEmpty ||
        esito == null ||
        punti is! num ||
        !punti.isFinite) {
      return null;
    }

    final elenco = value['soluzioni'];
    final soluzioni = elenco is List
        ? elenco.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
        : <String>[];
    final soluzione = value['soluzione'];
    if (soluzioni.isEmpty &&
        soluzione is String &&
        soluzione.trim().isNotEmpty) {
      soluzioni.add(soluzione);
    }
    final risposta = value['risposta'];
    return DettaglioPronostico(
      questionId: id,
      esito: esito,
      risposta: risposta is String && risposta.trim().isNotEmpty
          ? risposta
          : null,
      soluzioni: List.unmodifiable(soluzioni),
      puntiAssegnati: punti.toDouble(),
    );
  }

  @override
  List<Object?> get props => [
    questionId,
    esito,
    risposta,
    soluzioni,
    puntiAssegnati,
  ];
}

class PronosticiScore extends Equatable {
  const PronosticiScore({
    this.base,
    this.puntiPronostici = 0,
    this.corrette = 0,
    this.errate = 0,
    this.annullate = 0,
    this.versioneScheda,
    this.dettaglio = const [],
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
  final List<DettaglioPronostico> dettaglio;

  factory PronosticiScore.fromMap(Map<String, dynamic> map) => PronosticiScore(
    base: numeroRemotoOpt(map['base'], 'pronostici.base'),
    puntiPronostici: numeroRemoto(
      map['puntiPronostici'],
      'pronostici.puntiPronostici',
    ),
    corrette: numeroRemoto(map['corrette'], 'pronostici.corrette').toInt(),
    errate: numeroRemoto(map['errate'], 'pronostici.errate').toInt(),
    annullate: numeroRemoto(map['annullate'], 'pronostici.annullate').toInt(),
    versioneScheda: numeroRemotoOpt(
      map['versioneScheda'],
      'pronostici.versioneScheda',
    )?.toInt(),
    dettaglio: switch (map['dettaglio']) {
      final List<Object?> righe => List.unmodifiable(
        righe.map(DettaglioPronostico.leggi).nonNulls,
      ),
      _ => const [],
    },
  );

  @override
  List<Object?> get props => [
    base,
    puntiPronostici,
    corrette,
    errate,
    annullate,
    versioneScheda,
    dettaglio,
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
  final double? punteggioCalcolato;
  final double? correzioneAdmin;
  final List<ScoreDetail> dettaglio;
  final Map<String, String> motiviPanchina;
  final DateTime? calcolatoAt;
  final DateTime? calcoloEseguitoAt;

  /// Voto d'ufficio 44: alla deadline nessuna formazione valida (LS-001 §4),
  /// oppure, nelle giornate Torneo, nessuna scheda di pronostici valida
  /// (TP-001 §3), oppure rosa completata dopo la deadline (delibera PA-03).
  /// In tal caso [dettaglio] è vuoto e [ufficioMotivo] dice quale dei tre.
  final bool ufficio;

  /// Il `tipo` della Fantagiornata come lo scrive il motore di calcolo:
  /// `campionato`, `torneo` o `ci`. Distingue quale CONTRATTO ha prodotto
  /// questo punteggio, e quindi come va letto.
  final TipoGiornata tipo;

  /// Perché è stato assegnato il punteggio d'ufficio: `formazioneMancante`,
  /// `iscrizioneTardiva` oppure `schedaMancante` (gestfyp
  /// `functions/phases/calcolo.js`). Vuoto quando [ufficio] è falso.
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
    this.punteggioCalcolato,
    this.correzioneAdmin,
    this.dettaglio = const [],
    this.motiviPanchina = const {},
    this.calcolatoAt,
    this.calcoloEseguitoAt,
    this.ufficio = false,
    this.tipo = TipoGiornata.campionato,
    this.ufficioMotivo,
    this.pronostici,
  });

  factory GiornataScoreModel.fromFirestore(DocumentSnapshot doc) {
    final map = mappaRemota(doc.data(), 'score') ?? const {};
    final pronostici = mappaRemota(map['pronostici'], 'score.pronostici');
    final calcolatoAt = map['calcolatoAt'];
    final calcoloEseguitoAt = map['calcoloEseguitoAt'];
    return GiornataScoreModel(
      giornataId: doc.id,
      punti: numeroRemoto(
        map['punteggioFinale'] ?? map['punti'],
        'score.punti',
      ),
      punteggioCalcolato: numeroRemotoOpt(
        map['punteggioCalcolato'],
        'score.punteggioCalcolato',
      ),
      correzioneAdmin: numeroRemotoOpt(
        map['correzioneAdmin'],
        'score.correzioneAdmin',
      ),
      dettaglio: mappeRemote(
        map['dettaglio'],
        'score.dettaglio',
      ).map(ScoreDetail.fromMap).toList(),
      motiviPanchina: Map.unmodifiable({
        for (final riga in mappeRemote(
          map['panchinaAudit'],
          'score.panchinaAudit',
        ))
          if (riga case {
            'playerId': final String id,
            'motivo': final String motivo,
          })
            if (id.isNotEmpty) id: motivo,
      }),
      calcolatoAt: calcolatoAt is Timestamp ? calcolatoAt.toDate() : null,
      calcoloEseguitoAt: calcoloEseguitoAt is Timestamp
          ? calcoloEseguitoAt.toDate()
          : null,
      ufficio: booleanoRemoto(map['ufficio'], 'score.ufficio'),
      // Uno score senza `tipo` è di campionato: è quello che il motore
      // scriveva prima dei contratti 2026/27, e ricadere sul default è
      // esattamente ciò che quegli score significano.
      tipo: FantagiornataModel.tipoFromString(
        map['tipo'] is String ? map['tipo'] as String : null,
      ),
      ufficioMotivo: map['ufficioMotivo'] is String
          ? map['ufficioMotivo'] as String
          : null,
      pronostici: pronostici == null
          ? null
          : PronosticiScore.fromMap(pronostici),
    );
  }

  @override
  List<Object?> get props => [
    giornataId,
    punti,
    punteggioCalcolato,
    correzioneAdmin,
    dettaglio,
    motiviPanchina,
    calcolatoAt,
    calcoloEseguitoAt,
    ufficio,
    tipo,
    ufficioMotivo,
    pronostici,
  ];
}
