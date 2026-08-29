/// Modello degli SCONTRI DIRETTI, come il backend lo scrive.
///
/// **Qui non si calcola niente.** Il girone lo congela `league_h2h.js` alla
/// prima fantagiornata pubblicata, i risultati li produce la pipeline dai
/// punteggi fantasy gia' pubblicati, la classifica la riscrive il server a
/// ogni giornata. Il client legge tre documenti e li disegna: un accoppiamento
/// ricalcolato lato client sarebbe un secondo regolamento accanto a quello
/// vero, e il giorno in cui i due divergessero sarebbe l'app a sembrare rotta.
///
/// L'unica cosa che il client PROIETTA e' il turno successivo — vedi
/// [proiettaProssimoTurno] — e la proietta con l'aritmetica che il contratto
/// scrive, senza inventare accoppiamenti: gli incontri li prende comunque dal
/// calendario congelato.
///
/// **Nessun nome in questi documenti.** Calendario, giornate e classifica
/// portano soli uid: la cancellazione di un account deve far sparire
/// `username` e `teamName` da ogni documento leggibile dagli altri membri, e
/// una copia congelata nel calendario sarebbe stata una copia in piu' da
/// inseguire. I nomi si risolvono da `leagues/{id}/members`, che la pagina
/// sta gia' leggendo. Un uid senza membership resta un uid: e' esattamente
/// cio' che deve comparire dopo una cancellazione.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Un accoppiamento del girone.
///
/// **[casa] e [trasferta] NON hanno semantica.** Sono due etichette prodotte
/// dal metodo del cerchio: l'esito non dipende da esse, vince chi ha fatto
/// piu' punti fantasy in quella giornata. Esistono perche' un tabellone senza
/// «chi contro chi» non si disegna.
class H2HIncontro extends Equatable {
  const H2HIncontro({required this.casa, required this.trasferta});

  final String casa;
  final String trasferta;

  factory H2HIncontro.fromMap(Map<Object?, Object?> map) => H2HIncontro(
    casa: map['casa']?.toString() ?? '',
    trasferta: map['trasferta']?.toString() ?? '',
  );

  /// L'avversario di [uid] in questo incontro, `null` se non vi partecipa.
  String? avversarioDi(String uid) {
    if (uid.isEmpty) return null;
    if (casa == uid) return trasferta;
    if (trasferta == uid) return casa;
    return null;
  }

  bool coinvolge(String uid) =>
      uid.isNotEmpty && (casa == uid || trasferta == uid);

  @override
  List<Object?> get props => [casa, trasferta];
}

/// Un turno del ciclo: i suoi accoppiamenti.
class H2HTurno extends Equatable {
  const H2HTurno({required this.turno, this.incontri = const []});

  final int turno;
  final List<H2HIncontro> incontri;

  factory H2HTurno.fromMap(Map<Object?, Object?> map) => H2HTurno(
    turno: (map['turno'] as num?)?.toInt() ?? 0,
    incontri: _lista(map['incontri'], H2HIncontro.fromMap),
  );

  @override
  List<Object?> get props => [turno, incontri];
}

/// `leagues/{leagueId}/h2h/calendario` — il girone CONGELATO.
///
/// Scritto una volta sola, all'avvio, sui membri ordinati per anzianita'
/// d'ingresso. Con N partecipanti pari escono N−1 turni e ogni coppia si
/// incontra esattamente una volta; oltre il ciclo si ricomincia identici —
/// stesso turno, stessi accoppiamenti, stessi lati. Non e' un girone di
/// ritorno, perche' casa e trasferta non significano niente.
class H2HCalendario extends Equatable {
  const H2HCalendario({
    required this.leagueId,
    this.seasonId = '',
    this.membri = const [],
    this.turniPerCiclo = 0,
    this.turni = const [],
    this.giornataInizialeId = '',
    this.numeroIniziale = 0,
    this.congelatoAt,
  });

  final String leagueId;
  final String seasonId;

  /// Ordine congelato dei partecipanti. **Soli uid.**
  final List<String> membri;

  /// Turni di un ciclo completo: N−1 con N partecipanti.
  final int turniPerCiclo;

  final List<H2HTurno> turni;

  /// Fantagiornata REALE su cui il calendario e' stato agganciato: non esiste
  /// un secondo calendario di stagione.
  final String giornataInizialeId;
  final int numeroIniziale;
  final DateTime? congelatoAt;

  factory H2HCalendario.fromMap(String leagueId, Map<String, dynamic> map) =>
      H2HCalendario(
        leagueId: map['leagueId']?.toString() ?? leagueId,
        seasonId: map['seasonId']?.toString() ?? '',
        membri:
            (map['membri'] as List?)
                ?.map((e) => e?.toString() ?? '')
                .where((e) => e.isNotEmpty)
                .toList(growable: false) ??
            const [],
        turniPerCiclo: (map['turniPerCiclo'] as num?)?.toInt() ?? 0,
        turni: _lista(map['turni'], H2HTurno.fromMap),
        giornataInizialeId: map['giornataInizialeId']?.toString() ?? '',
        numeroIniziale: (map['numeroIniziale'] as num?)?.toInt() ?? 0,
        congelatoAt: (map['congelatoAt'] as Timestamp?)?.toDate(),
      );

  factory H2HCalendario.fromFirestore(DocumentSnapshot doc) =>
      H2HCalendario.fromMap(
        doc.reference.parent.parent?.id ?? '',
        doc.data() as Map<String, dynamic>? ?? const {},
      );

  /// Gli incontri del turno [turno] (1-based), vuoto se il turno non esiste.
  ///
  /// Cerca per NUMERO di turno e non per posizione nella lista: la posizione
  /// combacia solo finche' il server scrive i turni in ordine, e appoggiarsi a
  /// quella coincidenza significherebbe leggere il turno sbagliato il giorno
  /// in cui non combaciasse piu'.
  List<H2HIncontro> incontriDelTurno(int turno) {
    for (final t in turni) {
      if (t.turno == turno) return t.incontri;
    }
    return const [];
  }

  @override
  List<Object?> get props => [
    leagueId,
    seasonId,
    membri,
    turniPerCiclo,
    turni,
    giornataInizialeId,
    numeroIniziale,
    congelatoAt,
  ];
}

/// Chi ha vinto uno scontro, come lo dichiara il backend.
///
/// Non e' dedotto dai punti lato client: il campo `esito` arriva dal server,
/// che e' la sola autorita' su cosa conta come vittoria.
enum H2HEsito {
  casa,
  trasferta,
  pareggio;

  static H2HEsito fromWire(Object? raw) => switch (raw) {
    'casa' => H2HEsito.casa,
    'trasferta' => H2HEsito.trasferta,
    _ => H2HEsito.pareggio,
  };
}

/// Come e' andata a CHI GUARDA. Non e' un quarto esito: e' [H2HEsito] letto
/// dal lato di un uid, che e' l'unico modo in cui una schermata lo mostra.
enum H2HEsitoUtente { vittoria, pareggio, sconfitta }

/// Un risultato di giornata dentro `h2hGiornate/{giornataId}`.
class H2HRisultato extends Equatable {
  const H2HRisultato({
    required this.casa,
    required this.trasferta,
    this.puntiCasa = 0,
    this.puntiTrasferta = 0,
    this.casaSenzaPunteggio = false,
    this.trasfertaSenzaPunteggio = false,
    this.esito = H2HEsito.pareggio,
    this.puntiH2HCasa = 0,
    this.puntiH2HTrasferta = 0,
  });

  final String casa;
  final String trasferta;

  /// Punteggio fantasy della giornata, quello GIA' pubblicato dalla pipeline.
  final double puntiCasa;
  final double puntiTrasferta;

  /// **«Zero punti» e «nessun punteggio» sono cose diverse**, ed e' l'unica
  /// informazione con cui si risponde a chi contesta una sconfitta senza aver
  /// visto una partita. Chi non ha una entry di giornata vale 0 ai fini dello
  /// scontro, e il fatto viene riportato invece che nascosto.
  final bool casaSenzaPunteggio;
  final bool trasfertaSenzaPunteggio;

  final H2HEsito esito;

  /// 3 / 1 / 0, come li ha assegnati il server. Il client non li ricalcola.
  final int puntiH2HCasa;
  final int puntiH2HTrasferta;

  factory H2HRisultato.fromMap(Map<Object?, Object?> map) => H2HRisultato(
    casa: map['casa']?.toString() ?? '',
    trasferta: map['trasferta']?.toString() ?? '',
    puntiCasa: (map['puntiCasa'] as num?)?.toDouble() ?? 0,
    puntiTrasferta: (map['puntiTrasferta'] as num?)?.toDouble() ?? 0,
    casaSenzaPunteggio: map['casaSenzaPunteggio'] == true,
    trasfertaSenzaPunteggio: map['trasfertaSenzaPunteggio'] == true,
    esito: H2HEsito.fromWire(map['esito']),
    puntiH2HCasa: (map['puntiH2HCasa'] as num?)?.toInt() ?? 0,
    puntiH2HTrasferta: (map['puntiH2HTrasferta'] as num?)?.toInt() ?? 0,
  );

  bool coinvolge(String uid) =>
      uid.isNotEmpty && (casa == uid || trasferta == uid);

  String? avversarioDi(String uid) {
    if (casa == uid) return trasferta;
    if (trasferta == uid) return casa;
    return null;
  }

  /// Punti fantasy di [uid] in questo scontro, `null` se non vi partecipa.
  double? puntiDi(String uid) {
    if (casa == uid) return puntiCasa;
    if (trasferta == uid) return puntiTrasferta;
    return null;
  }

  double? puntiAvversarioDi(String uid) {
    if (casa == uid) return puntiTrasferta;
    if (trasferta == uid) return puntiCasa;
    return null;
  }

  /// `true` se [uid] non aveva un punteggio di giornata. Vale anche per un
  /// uid che non partecipa, e in quel caso non lo si sta chiedendo.
  bool senzaPunteggio(String uid) {
    if (casa == uid) return casaSenzaPunteggio;
    if (trasferta == uid) return trasfertaSenzaPunteggio;
    return false;
  }

  bool avversarioSenzaPunteggio(String uid) {
    if (casa == uid) return trasfertaSenzaPunteggio;
    if (trasferta == uid) return casaSenzaPunteggio;
    return false;
  }

  /// Punti H2H guadagnati da [uid], `null` se non partecipa.
  int? puntiH2HDi(String uid) {
    if (casa == uid) return puntiH2HCasa;
    if (trasferta == uid) return puntiH2HTrasferta;
    return null;
  }

  /// L'esito visto da [uid]. LEGGE `esito`, non lo deduce dai punti: il
  /// confronto e' del server, e due confronti sono uno di troppo.
  H2HEsitoUtente? esitoDi(String uid) {
    if (esito == H2HEsito.pareggio) {
      return coinvolge(uid) ? H2HEsitoUtente.pareggio : null;
    }
    final vincitore = esito == H2HEsito.casa ? casa : trasferta;
    if (!coinvolge(uid)) return null;
    return vincitore == uid
        ? H2HEsitoUtente.vittoria
        : H2HEsitoUtente.sconfitta;
  }

  @override
  List<Object?> get props => [
    casa,
    trasferta,
    puntiCasa,
    puntiTrasferta,
    casaSenzaPunteggio,
    trasfertaSenzaPunteggio,
    esito,
    puntiH2HCasa,
    puntiH2HTrasferta,
  ];
}

/// `leagues/{leagueId}/h2hGiornate/{giornataId}` — una fantagiornata giocata.
///
/// L'id del documento e' l'id REALE della fantagiornata (`g01`, `g02`, …):
/// il calendario della lega e' il calendario della stagione, non un secondo
/// calendario parallelo.
class H2HGiornata extends Equatable {
  const H2HGiornata({
    required this.giornataId,
    this.leagueId = '',
    this.numero = 0,
    this.indice = 0,
    this.ciclo = 1,
    this.turno = 0,
    this.risultati = const [],
    this.calcolatoAt,
  });

  final String giornataId;
  final String leagueId;

  /// Numero della fantagiornata nella stagione.
  final int numero;

  /// Posizione 1-based nel calendario della LEGA: la prima giornata giocata
  /// dalla lega ha indice 1 anche se e' la settima della stagione.
  final int indice;

  /// Quante volte il girone si e' ripetuto. Il secondo ciclo rigioca gli
  /// stessi accoppiamenti, nello stesso ordine.
  final int ciclo;

  /// Turno del ciclo.
  final int turno;

  final List<H2HRisultato> risultati;
  final DateTime? calcolatoAt;

  factory H2HGiornata.fromMap(String giornataId, Map<String, dynamic> map) =>
      H2HGiornata(
        giornataId: map['giornataId']?.toString() ?? giornataId,
        leagueId: map['leagueId']?.toString() ?? '',
        numero: (map['numero'] as num?)?.toInt() ?? 0,
        indice: (map['indice'] as num?)?.toInt() ?? 0,
        ciclo: (map['ciclo'] as num?)?.toInt() ?? 1,
        turno: (map['turno'] as num?)?.toInt() ?? 0,
        risultati: _lista(map['risultati'], H2HRisultato.fromMap),
        calcolatoAt: (map['calcolatoAt'] as Timestamp?)?.toDate(),
      );

  factory H2HGiornata.fromFirestore(DocumentSnapshot doc) =>
      H2HGiornata.fromMap(
        doc.id,
        doc.data() as Map<String, dynamic>? ?? const {},
      );

  /// Lo scontro di [uid] in questa giornata, `null` se non ne ha uno.
  H2HRisultato? risultatoDi(String uid) {
    for (final r in risultati) {
      if (r.coinvolge(uid)) return r;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    giornataId,
    leagueId,
    numero,
    indice,
    ciclo,
    turno,
    risultati,
    calcolatoAt,
  ];
}

/// Una riga di `leagues/{leagueId}/h2h/classifica`.
///
/// **Il [rank] e' DENSE e lo calcola il server sui soli punti H2H.** A pari
/// punti due partecipanti CONDIVIDONO la posizione: non esiste un tie-break
/// sportivo, e non per dimenticanza — differenza di punti fantasy, scontri
/// diretti e numero di vittorie sono tutte regole plausibili e nessuna e'
/// scritta da nessuna parte. L'ordine in cui le voci arrivano (`uid`
/// crescente) e' una chiave tecnica stabile, **non una graduatoria**: due voci
/// con lo stesso rank sono pari, comunque siano stampate.
///
/// [vittorie], [pareggi], [sconfitte], [fantasyFatti] e [fantasySubiti]
/// viaggiano perche' servono a chi guarda, ma **non ordinano**.
class H2HVoceClassifica extends Equatable {
  const H2HVoceClassifica({
    required this.rank,
    required this.uid,
    this.punti = 0,
    this.giocate = 0,
    this.vittorie = 0,
    this.pareggi = 0,
    this.sconfitte = 0,
    this.fantasyFatti = 0,
    this.fantasySubiti = 0,
  });

  final int rank;
  final String uid;

  /// Punti H2H: 3 per vittoria, 1 per pareggio, 0 per sconfitta. Sommati dal
  /// server.
  final int punti;

  final int giocate;
  final int vittorie;
  final int pareggi;
  final int sconfitte;
  final double fantasyFatti;
  final double fantasySubiti;

  factory H2HVoceClassifica.fromMap(Map<Object?, Object?> map) =>
      H2HVoceClassifica(
        rank: (map['rank'] as num?)?.toInt() ?? 0,
        uid: map['uid']?.toString() ?? '',
        punti: (map['punti'] as num?)?.toInt() ?? 0,
        giocate: (map['giocate'] as num?)?.toInt() ?? 0,
        vittorie: (map['vittorie'] as num?)?.toInt() ?? 0,
        pareggi: (map['pareggi'] as num?)?.toInt() ?? 0,
        sconfitte: (map['sconfitte'] as num?)?.toInt() ?? 0,
        fantasyFatti: (map['fantasyFatti'] as num?)?.toDouble() ?? 0,
        fantasySubiti: (map['fantasySubiti'] as num?)?.toDouble() ?? 0,
      );

  @override
  List<Object?> get props => [
    rank,
    uid,
    punti,
    giocate,
    vittorie,
    pareggi,
    sconfitte,
    fantasyFatti,
    fantasySubiti,
  ];
}

/// `leagues/{leagueId}/h2h/classifica`.
class H2HClassifica extends Equatable {
  const H2HClassifica({
    required this.leagueId,
    this.voci = const [],
    this.giornateCalcolate = 0,
    this.turniPerCiclo = 0,
    this.ultimaGiornataId = '',
    this.ultimoTurno = 0,
    this.ultimoCiclo = 0,
    this.aggiornataAt,
  });

  final String leagueId;
  final List<H2HVoceClassifica> voci;

  /// Quante giornate della lega sono gia' state agganciate. E' anche la base
  /// della proiezione del turno successivo — vedi [proiettaProssimoTurno].
  final int giornateCalcolate;

  final int turniPerCiclo;
  final String ultimaGiornataId;
  final int ultimoTurno;
  final int ultimoCiclo;
  final DateTime? aggiornataAt;

  factory H2HClassifica.fromMap(String leagueId, Map<String, dynamic> map) =>
      H2HClassifica(
        leagueId: map['leagueId']?.toString() ?? leagueId,
        voci: _lista(map['voci'], H2HVoceClassifica.fromMap),
        giornateCalcolate: (map['giornateCalcolate'] as num?)?.toInt() ?? 0,
        turniPerCiclo: (map['turniPerCiclo'] as num?)?.toInt() ?? 0,
        ultimaGiornataId: map['ultimaGiornataId']?.toString() ?? '',
        ultimoTurno: (map['ultimoTurno'] as num?)?.toInt() ?? 0,
        ultimoCiclo: (map['ultimoCiclo'] as num?)?.toInt() ?? 0,
        aggiornataAt: (map['aggiornataAt'] as Timestamp?)?.toDate(),
      );

  factory H2HClassifica.fromFirestore(DocumentSnapshot doc) =>
      H2HClassifica.fromMap(
        doc.reference.parent.parent?.id ?? '',
        doc.data() as Map<String, dynamic>? ?? const {},
      );

  /// La voce di [uid], `null` se non c'e'.
  H2HVoceClassifica? voceDi(String uid) {
    for (final v in voci) {
      if (v.uid == uid) return v;
    }
    return null;
  }

  /// Quanti condividono un certo [rank]. Serve a dire «pari merito» dove il
  /// dense rank lo significa, invece di stampare due volte lo stesso numero
  /// come se fosse un refuso.
  int quantiAlRank(int rank) => voci.where((v) => v.rank == rank).length;

  @override
  List<Object?> get props => [
    leagueId,
    voci,
    giornateCalcolate,
    turniPerCiclo,
    ultimaGiornataId,
    ultimoTurno,
    ultimoCiclo,
    aggiornataAt,
  ];
}

/// Il turno che si giochera' alla prossima fantagiornata pubblicata.
///
/// **Non e' scritto a database, di proposito**: una giornata «programmata»
/// che poi non si gioca — stagione finita, lega archiviata — resterebbe li' a
/// dire il falso. E non porta un id di fantagiornata: quale sara' la prossima
/// lo decide la pipeline, non il calendario della lega.
class H2HProssimoTurno extends Equatable {
  const H2HProssimoTurno({
    required this.indice,
    required this.turno,
    required this.ciclo,
    this.incontri = const [],
  });

  /// Posizione 1-based nel calendario della lega.
  final int indice;
  final int turno;
  final int ciclo;
  final List<H2HIncontro> incontri;

  H2HIncontro? incontroDi(String uid) {
    for (final i in incontri) {
      if (i.coinvolge(uid)) return i;
    }
    return null;
  }

  @override
  List<Object?> get props => [indice, turno, ciclo, incontri];
}

/// Proietta il turno successivo dal calendario congelato.
///
/// E' l'aritmetica scritta nel contratto, e nient'altro:
///
/// ```
/// indice = giornateCalcolate + 1
/// turno  = ((indice - 1) mod turniPerCiclo) + 1
/// ciclo  = ((indice - 1) div turniPerCiclo) + 1
/// ```
///
/// Gli incontri NON si ricalcolano: si prendono dal turno corrispondente del
/// calendario, che e' congelato. Restituisce `null` quando il calendario non
/// c'e' ancora o non ha turni — cioe' quando non c'e' niente di vero da dire.
H2HProssimoTurno? proiettaProssimoTurno(
  H2HCalendario? calendario,
  int giornateCalcolate,
) {
  if (calendario == null) return null;
  final perCiclo = calendario.turniPerCiclo;
  if (perCiclo <= 0 || calendario.turni.isEmpty) return null;
  if (giornateCalcolate < 0) return null;

  final indice = giornateCalcolate + 1;
  final turno = ((indice - 1) % perCiclo) + 1;
  final ciclo = ((indice - 1) ~/ perCiclo) + 1;
  return H2HProssimoTurno(
    indice: indice,
    turno: turno,
    ciclo: ciclo,
    incontri: calendario.incontriDelTurno(turno),
  );
}

/// Legge una lista di mappe dal filo, scartando quello che non lo e'.
///
/// Firestore restituisce `List<dynamic>` con dentro `Map<Object?, Object?>`:
/// un cast diretto a `List<Map<String, dynamic>>` esplode, e un elemento
/// malformato non deve portarsi via l'intero documento.
List<T> _lista<T>(Object? raw, T Function(Map<Object?, Object?>) leggi) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<Object?, Object?>>()
      .map(leggi)
      .toList(growable: false);
}
