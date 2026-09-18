import 'dart:async' show runZonedGuarded;
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/constants/environment.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';
import 'package:fyp/core/models/classifica_entry.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/player_vote_model.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/utils/dati_remoti.dart';
import 'package:fyp/features/market/models/market_draft.dart';
import 'package:fyp/features/team/pagelle_squadra_view.dart';

/// Issue #50 — robustezza sui dati remoti.
///
/// Un documento Firestore incompleto o di forma inattesa non deve far
/// crashare l'app: in produzione non c'e' crash reporting, quindi un `as`
/// sbagliato sul dato di un utente diventa una schermata nera senza traccia.
/// Ogni test qui sotto descrive un documento MALFORMATO e pretende che il
/// parsing lo assorba con un default dichiarato.
void main() {
  group('#50.1 VotoEvento.fromMap — campi mancanti o di tipo sbagliato', () {
    test('evento senza label e senza codice non lancia', () {
      final evento = VotoEvento.fromMap(const {'valore': 1.5});

      expect(evento.codice, '');
      expect(evento.label, '');
      expect(evento.valore, 1.5);
    });

    test('valore non numerico ricade su 0, moltiplicatore su null', () {
      final evento = VotoEvento.fromMap(const {
        'codice': 'bonus',
        'label': 'Bonus',
        'valore': 'tanti',
        'moltiplicatore': 'x2',
        'icona': 42,
      });

      expect(evento.valore, 0);
      expect(evento.moltiplicatore, isNull);
      // L'icona e' un nome di glifo: un numero non lo e', ma nemmeno merita
      // di far cadere la pagella.
      expect(evento.icona, '42');
    });
  });

  group('#50.2 VotoBreakdown.fromMap — eventi assenti o non lista', () {
    test('senza `eventi` restituisce una lista vuota', () {
      final breakdown = VotoBreakdown.fromMap(const {
        'base': 6,
        'preArrotondamento': 6.4,
        'delta': 0.4,
      });

      expect(breakdown.eventi, isEmpty);
      expect(breakdown.base, 6);
    });

    test('`eventi` non lista e numeri assenti non lanciano', () {
      final breakdown = VotoBreakdown.fromMap(const {'eventi': 'nessuno'});

      expect(breakdown.eventi, isEmpty);
      expect(breakdown.base, 0);
      expect(breakdown.preArrotondamento, 0);
      expect(breakdown.delta, 0);
    });

    test('gli elementi di `eventi` che non sono mappe vengono scartati', () {
      final breakdown = VotoBreakdown.fromMap(const {
        'base': 6,
        'eventi': [
          'rotto',
          {'codice': 'c', 'label': 'l', 'valore': 1},
          null,
        ],
        'preArrotondamento': 7,
        'delta': 1,
      });

      expect(breakdown.eventi, hasLength(1));
      expect(breakdown.eventi.single.codice, 'c');
    });
  });

  group('#50.2 GiornataScoreModel.fromFirestore — documento malformato', () {
    test(
      'punti non numerici e dettaglio con elementi rotti non lanciano',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('scores').doc('g01').set({
          'punti': 'settanta',
          'dettaglio': [
            'rotto',
            {'playerId': 'p1', 'votoFinale': 'boh'},
          ],
        });
        final doc = await firestore.collection('scores').doc('g01').get();

        final score = GiornataScoreModel.fromFirestore(doc);

        expect(score.punti, 0);
        expect(score.dettaglio, hasLength(1));
        expect(score.dettaglio.single.votoFinale, 0);
      },
    );
  });

  group('#50.3 PagelleSquadraView — elenco giornate vuoto', () {
    testWidgets('senza giornate calcolate mostra lo stato vuoto, non crasha', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PagelleSquadraView(
              uid: 'u1',
              giornate: [],
              dataSource: _SorgenteVuota(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Nessuna giornata'), findsOneWidget);
    });
  });

  group('#50.3 PagelleSquadraView — le giornate arrivano dopo il build', () {
    testWidgets('da elenco vuoto a elenco pieno la vista si sblocca', (
      tester,
    ) async {
      // Senza `selectedGid` il default e' l'ultima giornata calcolata. Il
      // caso non e' raggiungibile dai due chiamanti di oggi (passano sempre
      // un gid), ma lo stato vuoto introdotto qui crea proprio la condizione
      // in cui il buco smetterebbe di essere un crash e diventerebbe una
      // schermata bloccata per sempre.
      Widget vista(List<FantagiornataModel> giornate) => MaterialApp(
        home: Scaffold(
          body: PagelleSquadraView(
            uid: 'u1',
            giornate: giornate,
            showSelector: false,
            dataSource: const _SorgenteVuota(),
          ),
        ),
      );

      await tester.pumpWidget(vista(const []));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nessuna giornata'), findsOneWidget);

      await tester.pumpWidget(vista([_giornata('g01')]));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Nessuna giornata'), findsNothing);
      // La sorgente non ha punteggi: si arriva allo stato vuoto DELLA
      // giornata, che e' un altro messaggio. Il punto e' che la vista ha
      // ricaricato invece di restare bloccata.
      expect(find.text('Nessun voto per questa giornata.'), findsOneWidget);
    });
  });

  group('#50 il degrado lascia traccia anche in release', () {
    late FlutterExceptionHandler? flutterPrima;
    late ErrorCallback? piattaformaPrima;
    late _CrashlyticsFinto crashlytics;

    setUp(() {
      flutterPrima = FlutterError.onError;
      piattaformaPrima = PlatformDispatcher.instance.onError;
      azzeraCrashReportingPerProve();
      azzeraSegnalazioniDatiRemotiPerProve();
      crashlytics = _CrashlyticsFinto();
    });

    tearDown(() {
      FlutterError.onError = flutterPrima;
      PlatformDispatcher.instance.onError = piattaformaPrima;
      azzeraCrashReportingPerProve();
      azzeraSegnalazioniDatiRemotiPerProve();
    });

    Future<void> avvia({bool spenti = false}) => configuraCrashReporting(
      env: kEnvProd,
      web: false,
      debug: false,
      crashlytics: crashlytics,
      preferenza: _PreferenzaFinta(spenti: spenti),
    );

    test('un campo di tipo sbagliato diventa un non fatale', () async {
      await avvia();

      expect(numeroRemoto('tanti', 'classifica.punti'), 0);

      final segnalato = crashlytics.errori.single as DatoRemotoDegradato;
      expect(segnalato.campo, 'classifica.punti');
      expect(segnalato.tipoTrovato, String);
      expect(crashlytics.nonFatali, 1);
      // La chiave include il tipo: due rotture diverse sullo stesso campo
      // sono due guasti diversi.
      expect(campiRemotiDegradati, contains('classifica.punti/String'));
    });

    test('la segnalazione non porta il valore del campo', () async {
      await avvia();

      numeroRemoto('nome-cognome-di-un-utente', 'utente.punteggioTotale');

      final segnalato = crashlytics.errori.single as DatoRemotoDegradato;
      expect(segnalato.toString(), isNot(contains('nome-cognome')));
    });

    test("un campo assente non e' un degrado: nessuna segnalazione", () async {
      await avvia();

      expect(numeroRemoto(null, 'breakdown.base'), 0);

      expect(crashlytics.errori, isEmpty);
    });

    test('lo stesso percorso si segnala una volta sola', () async {
      await avvia();

      // Una collezione intera con lo stesso campo rotto: una segnalazione
      // per riga esaurirebbe la quota dei non fatali sul primo elenco.
      for (var i = 0; i < 50; i++) {
        numeroRemoto('rotto', 'classifica.punti');
      }
      numeroRemoto('rotto', 'classifica.rank');

      expect(crashlytics.nonFatali, 2);
    });

    test('con i rapporti spenti dal Profilo non parte nulla', () async {
      await avvia(spenti: true);

      numeroRemoto('tanti', 'classifica.punti');

      expect(crashlytics.errori, isEmpty);
    });

    test("prima dell'avvio non solleva", () {
      azzeraCrashReportingPerProve();

      expect(() => numeroRemoto('tanti', 'classifica.punti'), returnsNormally);
    });

    test('un canale di diagnostica guasto non rompe chi lo usa', () async {
      // `recordError` e' async e il suo Future viene scartato: senza
      // protezione un guasto del canale diventa un errore asincrono non
      // intercettato, che finisce in `PlatformDispatcher.onError`, che
      // richiama `recordError` — il guasto del canale rientrerebbe nel canale
      // guasto. Il finto qui FALLISCE davvero: quello di prima non falliva
      // mai, quindi non provava nulla.
      crashlytics = _CrashlyticsFinto(guasto: true);
      final asincroniNonIntercettati = <Object>[];
      await runZonedGuarded(() async {
        await avvia();
        expect(numeroRemoto('tanti', 'classifica.punti'), 0);
      }, (errore, _) => asincroniNonIntercettati.add(errore));
      // Lascia scorrere i microtask: e' li' che il Future fallito esploderebbe.
      await Future<void>.delayed(Duration.zero);

      expect(asincroniNonIntercettati, isEmpty);
      expect(crashlytics.nonFatali, 1);
    });

    test(
      'due rotture diverse sullo stesso campo si segnalano entrambe',
      () async {
        await avvia();

        numeroRemoto('tanti', 'classifica.punti');
        numeroRemoto(const {'v': 1}, 'classifica.punti');
        numeroRemoto('ancora', 'classifica.punti');

        // Due tipi diversi, due guasti diversi: con la chiave del solo percorso
        // il secondo sarebbe rimasto muto per tutta l'esecuzione.
        expect(crashlytics.nonFatali, 2);
        expect(campiRemotiDegradati, hasLength(2));
      },
    );
  });

  group('#50.4 MarketDraft.istanzaDi — giocatore non piu\' nel draft', () {
    test('restituisce null invece di lanciare', () {
      final draft = MarketDraft(players: [_giocatore('p1')]);

      expect(draft.istanzaDi('p1')?.id, 'p1');
      expect(draft.istanzaDi('p2'), isNull);
    });
  });

  group('#50.5 moderazioneDa — campo `moderazione` di forma inattesa', () {
    test('valore non-Map ⇒ null (fail-safe ad attivo)', () {
      expect(moderazioneDa(null), isNull);
      expect(moderazioneDa('bannato'), isNull);
      expect(moderazioneDa(const ['bannato']), isNull);
      expect(
        statoModerazioneEffettivo(moderazioneDa(7), DateTime.now()),
        'attivo',
      );
    });

    test('mappa valida viene convertita', () {
      final mappa = moderazioneDa(const {'stato': 'bannato'});

      expect(mappa, isNotNull);
      expect(statoModerazioneEffettivo(mappa, DateTime.now()), 'bannato');
    });
  });

  group('#50.6 .toDouble() su valori non numerici', () {
    test('UserModel: punteggio stringa e roster misto non lanciano', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc('u1').set({
        'username': 'Ale',
        'punteggioTotale': 'centodue',
        'roster': ['p1', 7, null, 'p2'],
      });
      final doc = await firestore.collection('users').doc('u1').get();

      final user = UserModel.fromFirestore(doc);

      expect(user.punteggioTotale, 0);
      expect(user.roster, ['p1', 'p2']);
    });

    test('UserModel.fromFirestorePublic: stessa tolleranza', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc('u2').set({
        'punteggioTotale': {'valore': 3},
        'roster': 'non-una-lista',
      });
      final doc = await firestore.collection('users').doc('u2').get();

      final user = UserModel.fromFirestorePublic(doc);

      expect(user.punteggioTotale, 0);
      expect(user.roster, isEmpty);
    });

    test('ClassificaEntry: punti non numerici ricadono su 0', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('entries').doc('u1').set({
        'rank': 3,
        'punti': 'tanti',
      });
      final doc = await firestore.collection('entries').doc('u1').get();

      final entry = ClassificaEntry.fromFirestore(doc);

      expect(entry.rank, 3);
      expect(entry.punti, 0);
    });

    test('PlayerVoteModel: voti non numerici ricadono sui default', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('votes').doc('p1').set({
        'votoBase': 'sei',
        'bonus': [],
        'malus': {'x': 1},
        'votoFinale': 'sette',
        'presente': 'si',
      });
      final doc = await firestore.collection('votes').doc('p1').get();

      final voto = PlayerVoteModel.fromFirestore(doc);

      expect(voto.votoBase, 6.0);
      expect(voto.bonus, 0.0);
      expect(voto.malus, 0.0);
      expect(voto.votoFinale, 6.0);
      // `presente` non e' un booleano: il default e' "presente".
      expect(voto.presente, isTrue);
    });
  });
}

PlayerModel _giocatore(String id) => PlayerModel(
  id: id,
  nome: 'Giocatore $id',
  categoria: 3,
  rank: 100,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

class _SorgenteVuota implements PagelleSquadraDataSource {
  const _SorgenteVuota();

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async => null;

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async => null;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => const [];

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> ids,
  ) async => const {};
}

FantagiornataModel _giornata(String id) =>
    FantagiornataModel(id: id, numero: 1, stato: StatoGiornata.calcolata);

/// Crashlytics finto: registra solo cio' che serve a questa prova.
class _CrashlyticsFinto implements FirebaseCrashlytics {
  _CrashlyticsFinto({this.guasto = false});

  /// Il canale della piattaforma che non risponde: `recordError` restituisce
  /// un Future fallito, esattamente come una `MissingPluginException` vera.
  final bool guasto;

  final List<Object> errori = <Object>[];
  int nonFatali = 0;

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async {}

  @override
  Future<void> deleteUnsentReports() async {}

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails,
    bool fatal = false,
  }) async {
    errori.add(exception as Object);
    if (!fatal) nonFatali++;
    if (guasto) throw MissingPluginException('crashlytics non risponde');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreferenzaFinta implements PreferenzaRapportiCrash {
  _PreferenzaFinta({this.spenti = false});

  bool spenti;

  @override
  Future<bool> leggiSpenti() async => spenti;

  @override
  Future<void> scriviSpenti(bool valore) async => spenti = valore;
}
