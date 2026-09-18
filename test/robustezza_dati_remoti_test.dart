import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status.dart';
import 'package:fyp/core/models/classifica_entry.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/player_vote_model.dart';
import 'package:fyp/core/models/user_model.dart';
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
