import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../constants/backend.dart';
import '../models/league_errors.dart';
import '../models/league_h2h.dart';
import '../models/league_invite.dart';
import '../models/league_model.dart';
import 'sessione_sentinella.dart';

/// UNICA porta d'accesso alle leghe private.
///
/// TRUST BOUNDARY. Ogni mutazione (creare, entrare, uscire, invitare,
/// revocare, rimuovere) passa da una callable in gestfyp: il client non scrive
/// MAI su `leagues`, `members`, `users/{uid}/leagues` o `leagueInvites`, e le
/// Security Rules lo vietano comunque. Qui dentro non c'è nessuna logica di
/// join: i limiti (5 leghe, 50 membri), l'abbonamento e la validità
/// dell'invito li decide il server, in transazione. Quello che segue serve a
/// LEGGERE e a MOSTRARE.
///
/// Il link d'invito non è un'autorizzazione: è solo un modo di trasportare un
/// token opaco fino a `resolveLeagueInvite`.
class LeaguesService {
  LeaguesService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _functions =
          functions ?? FirebaseFunctions.instanceFor(region: kFunctionsRegion);

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  /// Timeout esplicito sulle callable: senza, un backend irraggiungibile
  /// lascia la UI in attesa fino a ~70s (percepito come blocco infinito).
  /// Stesso valore di [MarketService], per la stessa ragione.
  static const _callableTimeout = Duration(seconds: 20);

  /// Tetto più alto per il caricamento del logo: qui viaggia un'immagine, non
  /// un payload di poche centinaia di byte, e su rete mobile lenta 20 secondi
  /// scadono mentre l'invio sta ancora funzionando.
  static const _uploadTimeout = Duration(seconds: 60);

  /// Firestore accetta al massimo 30 valori in un `whereIn`.
  static const _maxWhereIn = 30;

  static final Random _random = Random.secure();

  /// Identificativo di richiesta per l'IDEMPOTENZA lato server.
  ///
  /// Serve al caso concreto del doppio tocco e del retry di rete: senza,
  /// «crea lega» premuto due volte crea due leghe e ne consuma due dei cinque
  /// slot. Il server memorizza l'esito della prima e ripete quello.
  /// Generato con [Random.secure] per non collidere fra dispositivi; non è un
  /// segreto e non autorizza nulla.
  static String nuovoClientRequestId() {
    const alfabeto = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(
      24,
      (_) => alfabeto[_random.nextInt(alfabeto.length)],
    ).join();
  }

  // --- LETTURE -------------------------------------------------------------

  /// Le leghe dell'utente, dalla proiezione per-utente scritta dal backend.
  ///
  /// Si legge `users/{uid}/leagues` e non `leagues`: il documento lega è
  /// leggibile solo dai membri, quindi una query su `leagues` sarebbe
  /// respinta, e una collection group su `members` costerebbe un indice e una
  /// lettura per lega. La proiezione porta già nome, logo, modalità e numero
  /// di membri: la lista si disegna con UNA query.
  Stream<List<LeagueMembershipSummary>> myLeaguesStream(String uid) {
    if (uid.isEmpty) return Stream.value(const []);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('leagues')
        .orderBy('joinedAt', descending: true)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map(LeagueMembershipSummary.fromFirestore).toList(),
        );
  }

  /// Documento lega in tempo reale: il numero di membri cambia sotto gli occhi
  /// di chi sta invitando, ed è esattamente il dato che deve restare fresco
  /// (una lega che si riempie mentre guardi la pagina).
  Stream<League?> leagueStream(String leagueId) => _firestore
      .collection('leagues')
      .doc(leagueId)
      .snapshots()
      .map((doc) => doc.exists ? League.fromFirestore(doc) : null);

  /// Membri della lega, ordinati per data d'ingresso (il fondatore per primo).
  Stream<List<LeagueMember>> membersStream(String leagueId) => _firestore
      .collection('leagues')
      .doc(leagueId)
      .collection('members')
      .orderBy('joinedAt')
      .snapshots()
      .map((snap) => snap.docs.map(LeagueMember.fromFirestore).toList());

  // --- SCONTRI DIRETTI -----------------------------------------------------
  //
  // Lettura DIRETTA delle tre collection, come per la lega e per l'elenco dei
  // membri: non c'e' una callable, perche' sarebbe un endpoint per rispondere
  // a una domanda a cui le Security Rules rispondono gia'. Scrittura: NESSUN
  // client, proprietario compreso. Una competizione i cui risultati li scrive
  // un partecipante non e' una competizione.

  /// Il girone congelato, `leagues/{id}/h2h/calendario`.
  ///
  /// E' uno stream e non una lettura sola perche' il documento NASCE mentre la
  /// pagina puo' essere aperta: la lega si avvia alla prima fantagiornata
  /// pubblicata, senza che nessuno prema niente. Con un `.get()` chi stava
  /// guardando il riquadro «in formazione» ci sarebbe rimasto davanti.
  Stream<H2HCalendario?> h2hCalendarioStream(String leagueId) => _firestore
      .collection('leagues')
      .doc(leagueId)
      .collection('h2h')
      .doc('calendario')
      .snapshots()
      .map((doc) => doc.exists ? H2HCalendario.fromFirestore(doc) : null);

  /// La classifica head-to-head, `leagues/{id}/h2h/classifica`.
  Stream<H2HClassifica?> h2hClassificaStream(String leagueId) => _firestore
      .collection('leagues')
      .doc(leagueId)
      .collection('h2h')
      .doc('classifica')
      .snapshots()
      .map((doc) => doc.exists ? H2HClassifica.fromFirestore(doc) : null);

  /// Le giornate gia' giocate, in ordine di calendario della LEGA.
  ///
  /// L'ordinamento e' su `indice` e non sull'id del documento: gli id sono le
  /// fantagiornate reali (`g01`, `g07`, …) e una lega che parte a stagione
  /// avviata ha `g07` come propria PRIMA giornata. Ordinare per id
  /// funzionerebbe per coincidenza finche' gli id restano ordinabili come
  /// stringhe, e smetterebbe di funzionare senza che nessuno lo colleghi a
  /// questa riga.
  Stream<List<H2HGiornata>> h2hGiornateStream(String leagueId) => _firestore
      .collection('leagues')
      .doc(leagueId)
      .collection('h2hGiornate')
      .orderBy('indice')
      .snapshots()
      .map((snap) => snap.docs.map(H2HGiornata.fromFirestore).toList());

  /// Punteggi dei membri, IN TEMPO REALE.
  ///
  /// NON esiste un secondo punteggio fantasy: si legge la classifica generale
  /// già pubblicata (`classifiche/generale/entries`, dense ranking calcolato
  /// dalla pipeline) e la si RESTRINGE ai membri. Cambia la popolazione, non
  /// il punteggio. L'ordinamento lo fa [classificaDaPunti], che resta pura.
  ///
  /// **È uno stream, e prima era una lettura sola.** I punteggi cambiano
  /// quando la pipeline pubblica una giornata, cioè per un motivo che non ha
  /// nulla a che vedere con i membri: con un `.get()` l'unico modo di rifare
  /// la classifica interna era che qualcuno entrasse o uscisse dalla lega.
  /// Restava ferma all'apertura della pagina, e si aggiornava quasi mai — e
  /// comunque per il motivo sbagliato.
  ///
  /// La query è la stessa di prima, blocchi da 30 compresi: cambia solo che
  /// resta in ascolto. Il documento della lega e i membri hanno già il loro
  /// stream; questo è il terzo pezzo che mancava.
  ///
  /// Un membro senza entry non viene inventato a zero: non compare nella
  /// mappa, [classificaDaPunti] lo mette in fondo con `punti == null` e la UI
  /// mostra «—». Prima del primo calcolo stagionale sono tutti così, ed è la
  /// verità.
  Stream<Map<String, double>> puntiStream(List<String> uids) {
    if (uids.isEmpty) return Stream.value(const {});

    final entries = _firestore
        .collection('classifiche')
        .doc('generale')
        .collection('entries');

    // Firestore accetta 30 valori per `whereIn`: una lega piena da 50 sta in
    // due blocchi, non in cinquanta letture.
    final blocchi = <List<String>>[
      for (var i = 0; i < uids.length; i += _maxWhereIn)
        uids.skip(i).take(_maxWhereIn).toList(growable: false),
    ];

    final parziali = List<Map<String, double>>.filled(blocchi.length, const {});
    // Ogni blocco è uno stream a sé: si tengono i risultati per indice e si
    // riemette l'UNIONE, o il secondo blocco cancellerebbe il primo. E si
    // aspetta che tutti abbiano parlato almeno una volta, altrimenti la lega
    // da 50 lampeggerebbe con mezza classifica.
    final visti = List<bool>.filled(blocchi.length, false);
    final sottoscrizioni =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    late final StreamController<Map<String, double>> controller;

    void ascolta() {
      for (var i = 0; i < blocchi.length; i++) {
        final indice = i;
        sottoscrizioni.add(
          entries
              .where(FieldPath.documentId, whereIn: blocchi[indice])
              .snapshots()
              .listen((snap) {
                final blocco = <String, double>{};
                for (final doc in snap.docs) {
                  final valore = doc.data()['punti'];
                  if (valore is num) blocco[doc.id] = valore.toDouble();
                }
                parziali[indice] = blocco;
                visti[indice] = true;
                if (visti.contains(false)) return;
                controller.add({for (final p in parziali) ...p});
              }, onError: controller.addError),
        );
      }
    }

    controller = StreamController<Map<String, double>>(
      onListen: ascolta,
      onCancel: () {
        for (final s in sottoscrizioni) {
          // Non si aspetta: `cancel()` smette di consegnare all'istante, e il
          // Future che restituisce non serve a nessuno qui.
          unawaited(s.cancel());
        }
        sottoscrizioni.clear();
      },
    );
    return controller.stream;
  }

  /// Ordinamento e ranking della classifica di lega, ISOLATO dall'I/O per
  /// essere testabile: punteggio decrescente, chi non ha punteggio in fondo, e
  /// DENSE RANKING (1,1,2) come la classifica generale — due leghe non possono
  /// raccontare la stessa parità in due modi diversi.
  static List<LeagueStanding> classificaDaPunti(
    List<LeagueMember> membri,
    Map<String, double> punti,
  ) {
    final ordinati = [...membri]
      ..sort((a, b) {
        final pa = punti[a.uid];
        final pb = punti[b.uid];
        if (pa == null && pb == null) {
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
        }
        if (pa == null) return 1;
        if (pb == null) return -1;
        final cmp = pb.compareTo(pa);
        return cmp != 0
            ? cmp
            : a.username.toLowerCase().compareTo(b.username.toLowerCase());
      });

    final classifica = <LeagueStanding>[];
    var rank = 0;
    double? precedente;
    var primo = true;
    for (final m in ordinati) {
      final p = punti[m.uid];
      // Dense ranking: si avanza solo quando il punteggio cambia. Chi non ha
      // punteggio non condivide la posizione con chi ne ha uno.
      if (primo || p != precedente || p == null) {
        rank++;
        precedente = p;
        primo = false;
      }
      classifica.add(
        LeagueStanding(
          rank: rank,
          uid: m.uid,
          username: m.username,
          teamName: m.teamName,
          profileImageUrl: m.profileImageUrl,
          punti: p,
        ),
      );
    }
    return classifica;
  }

  // --- MUTAZIONI TRUSTED ---------------------------------------------------

  /// Crea una lega. Il creatore diventa owner E membro nella stessa
  /// transazione server: non esiste una lega senza il suo fondatore dentro.
  ///
  /// [clientRequestId] va generato UNA volta per tentativo dell'utente e
  /// riusato nei retry (vedi [nuovoClientRequestId]).
  Future<String> createLeague({
    required String name,
    required LeagueMode mode,
    required String clientRequestId,
    String? logoUrl,
  }) async {
    final res = await _chiama('createLeague', {
      'name': name.trim(),
      'mode': mode.wire,
      'clientRequestId': clientRequestId,
      if (logoUrl != null && logoUrl.isNotEmpty) 'logoUrl': logoUrl,
    });
    final leagueId = res['leagueId']?.toString() ?? '';
    if (leagueId.isEmpty) {
      throw const LeagueException(
        'Creazione della lega non riuscita. Riprova.',
      );
    }
    return leagueId;
  }

  /// Genera un invito condivisibile. Riservata a owner/admin: il permesso lo
  /// riverifica il server, qui si nasconde soltanto il pulsante.
  Future<LeagueInvite> createInvite({
    required String leagueId,
    required String clientRequestId,
  }) async {
    final res = await _chiama('createLeagueInvite', {
      'leagueId': leagueId,
      'clientRequestId': clientRequestId,
    });
    return LeagueInvite.fromCallable(res);
  }

  Future<void> revokeInvite({
    required String leagueId,
    required String inviteId,
  }) => _chiama('revokeLeagueInvite', {
    'leagueId': leagueId,
    'inviteId': inviteId,
  });

  /// Gli inviti ATTIVI della lega. Riservata a owner/admin: il permesso lo
  /// riverifica il server, qui si nasconde soltanto la sezione.
  ///
  /// È ciò che rendeva [revokeInvite] quasi inutile: revocare vuole il token,
  /// e il token il client ce l'aveva solo in memoria, nella sessione in cui
  /// l'invito era stato generato. Chiuso il telefono, un codice condiviso per
  /// sbaglio restava valido e nessuna schermata poteva nemmeno dire che
  /// esistesse.
  ///
  /// Il server manda SOLO gli attivi: revocati, scaduti ed esauriti sono già
  /// filtrati e non arrivano. Lo storico dei revocati vive nella console
  /// amministrativa, che è il posto in cui serve.
  ///
  /// Non porta `clientRequestId`: è una lettura, non crea niente (V2).
  Future<LeagueInviteList> listInvites(String leagueId) async {
    final res = await _chiama('listLeagueInvites', {'leagueId': leagueId});
    return LeagueInviteList.fromCallable(res);
  }

  /// Rinomina la lega. Riservata a owner/admin.
  ///
  /// Il nome è DENORMALIZZATO in tre posti — il documento lega, lo specchio
  /// `users/{uid}/leagues/{leagueId}` di ogni membro, e l'anteprima
  /// dell'invito — e il client non ha modo di riconciliarli. Non ci prova: è
  /// il server a riscrivere ogni specchio nella stessa transazione, e il nome
  /// nuovo torna al client dallo stream della lega come qualsiasi altro
  /// cambiamento.
  ///
  /// Restituisce il nome NORMALIZZATO dal server, che può non essere quello
  /// mandato (spazi ai bordi, spazi doppi). Non lo si scrive nello stato: si
  /// legge per dirlo a chi ha rinominato, mentre la pagina lo riceve dallo
  /// stream.
  ///
  /// Nessun `clientRequestId`: una rinomina non crea niente, quindi il server
  /// non ha una chiave da cui riconoscere il duplicato e **il doppio tocco lo
  /// deve fermare il client** (V2).
  Future<String> renameLeague({
    required String leagueId,
    required String name,
  }) async {
    final res = await _chiama('renameLeague', {
      'leagueId': leagueId,
      'name': name.trim(),
    });
    return res['name']?.toString() ?? '';
  }

  /// Risolve un token d'invito in un'anteprima.
  ///
  /// È il server a dire se chi guarda può entrare: `viewerState` dipende da
  /// dati che il client non può leggere (quante leghe ha l'utente, se ha
  /// l'abbonamento, chi c'è già dentro). Il client non deduce nulla.
  Future<LeagueInvitePreview> resolveInvite(String inviteId) async {
    final res = await _chiama('resolveLeagueInvite', {'inviteId': inviteId});
    return LeagueInvitePreview.fromCallable(res);
  }

  /// Entra nella lega. È QUI che valgono davvero i limiti: l'anteprima può
  /// essere vecchia di un minuto e il cinquantunesimo membro deve essere
  /// respinto anche se ha visto «puoi entrare».
  Future<String> joinLeague({
    required String inviteId,
    required String clientRequestId,
  }) async {
    final res = await _chiama('joinLeague', {
      'inviteId': inviteId,
      'clientRequestId': clientRequestId,
    });
    return res['leagueId']?.toString() ?? '';
  }

  Future<void> leaveLeague(String leagueId) =>
      _chiama('leaveLeague', {'leagueId': leagueId});

  Future<void> removeMember({required String leagueId, required String uid}) =>
      _chiama('removeLeagueMember', {'leagueId': leagueId, 'uid': uid});

  /// Cede la lega a un altro membro. **Riservata al proprietario**: nemmeno un
  /// `admin` di lega puo' chiamarla, e il server lo riverifica.
  ///
  /// Il **vecchio proprietario resta nella lega** come `member`. Cedere la
  /// lega non e' lasciarla, e farlo uscire sarebbe stata una seconda
  /// operazione nascosta dentro la prima.
  ///
  /// [clientRequestId] e' OBBLIGATORIO e va riusato nei retry dello STESSO
  /// tentativo: senza registro di idempotenza, il ritentativo di un
  /// trasferimento riuscito arriverebbe quando chi chiama non e' piu'
  /// proprietario e riceverebbe `NOT_AUTHORIZED` — un errore che descrive
  /// esattamente il successo appena ottenuto.
  ///
  /// **UN IDENTIFICATIVO VALE PER UNA SOLA OPERAZIONE.** Il registro e'
  /// condiviso da tutte le callable di lega e la chiave non porta
  /// l'operazione: riusare per un trasferimento un identificativo gia' speso
  /// per una creazione, o per il trasferimento di un'ALTRA lega, viene
  /// rifiutato con `REQUEST_ID_INVALID`. Se ne genera uno nuovo per ogni
  /// operazione — vedi [nuovoClientRequestId].
  Future<LeagueTransferResult> transferOwnership({
    required String leagueId,
    required String uid,
    required String clientRequestId,
  }) async {
    final res = await _chiama('transferLeagueOwnership', {
      'leagueId': leagueId,
      'uid': uid,
      'clientRequestId': clientRequestId,
    });
    return LeagueTransferResult.fromCallable(res);
  }

  /// Scioglie la lega. **Riservata al proprietario**, consentita in qualsiasi
  /// momento, competizione avviata compresa.
  ///
  /// **E' un SOFT DELETE, non una cancellazione**: `status: archived` piu'
  /// `dissolvedAt`, inviti attivi tutti revocati, specchi
  /// `users/{uid}/leagues/{leagueId}` cancellati — la lega sparisce da «Le mie
  /// leghe» di tutti — e `leaguesCount` di ogni membro giu' di uno subito, cosi'
  /// il posto nel limite di cinque e' riutilizzabile all'istante. Lo storico
  /// resta dov'e'.
  ///
  /// **Non e' reversibile**, e non per severita': lo scioglimento ha gia'
  /// restituito i posti, e ripristinarlo vorrebbe dire ri-occuparli a nome di
  /// persone che nel frattempo possono averne riempiti altri.
  ///
  /// Nessun `clientRequestId`: e' idempotente per natura — sciogliere due
  /// volte risponde `giaSciolta: true` e `postiLiberati: 0`, senza un secondo
  /// decremento.
  Future<LeagueDissolveResult> dissolveLeague(String leagueId) async {
    final res = await _chiama('dissolveLeague', {'leagueId': leagueId});
    return LeagueDissolveResult.fromCallable(res);
  }

  /// Carica il logo della lega inviando i BYTE al server.
  ///
  /// Il client non scrive su Storage e non compone né percorso né URL: le
  /// Security Rules gli negano `league_logos/`, e non è una svista. Le rules
  /// non leggono Firestore, quindi non sanno chi sia owner di quale lega:
  /// concedere la scrittura significherebbe lasciare sovrascrivere il logo di
  /// una lega altrui. È `setLeagueLogo` a verificare il ruolo, a riconoscere il
  /// formato dall'intestazione del file e a restituire l'URL.
  ///
  /// La validazione qui sotto è solo UX — evita un viaggio di rete inutile per
  /// un file palesemente sbagliato. Quella che conta è del server.
  ///
  /// [clientRequestId] va riusato nei retry dello STESSO tentativo: senza, un
  /// invio ripetuto per una risposta persa caricherebbe due immagini.
  Future<String> setLogo({
    required String leagueId,
    required Uint8List bytes,
    required String clientRequestId,
  }) async {
    final res = await _chiama('setLeagueLogo', {
      'leagueId': leagueId,
      'image': base64Encode(bytes),
      'clientRequestId': clientRequestId,
    }, timeout: _uploadTimeout);
    final url = res['logoUrl']?.toString() ?? '';
    if (url.isEmpty) {
      throw const LeagueException(
        'Caricamento del logo non riuscito. Riprova.',
      );
    }
    return url;
  }

  Future<void> removeLogo(String leagueId) =>
      _chiama('removeLeagueLogo', {'leagueId': leagueId});

  /// Invocazione comune: timeout, sentinella di sessione e traduzione
  /// dell'errore in [LeagueException] con il CODICE preservato, perché la UI
  /// deve poter distinguere «sei già dentro» da «non ha funzionato».
  Future<Map<String, dynamic>> _chiama(
    String nome,
    Map<String, dynamic> payload, {
    Duration? timeout,
  }) async {
    // Sessione già nota come scaduta: ci si ferma prima di partire, invece di
    // regalare un'attesa e poi un errore generico.
    SessioneSentinella.istanza.assicuraSessioneValida();
    try {
      final res = await _functions
          .httpsCallable(
            nome,
            options: HttpsCallableOptions(timeout: timeout ?? _callableTimeout),
          )
          .call<Map<String, dynamic>>(payload);
      SessioneSentinella.istanza.registraSuccesso();
      return Map<String, dynamic>.from(res.data);
    } on FirebaseFunctionsException catch (e) {
      SessioneSentinella.istanza.registraCodice(e.code);
      throw LeagueException(
        leagueErrorMessage(e.code, e.message, e.details),
        codice: leagueErrorCode(e.details),
      );
    }
  }
}
