// LETTURE DEL SERVIZIO PRONOSTICI (fyp #58, TP-001).
//
// Le due letture sono quelle che le Security Rules di gestfyp consentono al
// client: `fantagiornate/{gid}/domande` (leggibile dai loggati, vanno
// compilate) e `users/{uid}/predictions/{gid}` (solo il proprietario). La
// SCRITTURA non è qui e non può esserci: passa dalla callable
// `savePronostici`, ed è provata dai test della pagina con un servizio finto.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/pronostici_models.dart';
import 'package:fyp/core/services/pronostici_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late PronosticiService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = PronosticiService(firestore: db);
  });

  Future<void> scriviDomanda(
    String gid,
    String qid,
    String tier,
    int points, {
    String stato = 'published',
  }) => db
      .collection('fantagiornate')
      .doc(gid)
      .collection('domande')
      .doc(qid)
      .set({
        'tier': tier,
        'points': points,
        'testo': 'Domanda $qid',
        'opzioni': ['A', 'B'],
        'stato': stato,
      });

  group('domandeStream', () {
    test('restituisce le domande nell\'ordine del contratto', () async {
      // Scritte in ordine sparso di proposito: l'ordine di Firestore è
      // quello degli id, che non ha niente a che vedere con 3 + 4 + 3.
      await scriviDomanda('g11', 'z1', 'premium', 5);
      await scriviDomanda('g11', 'a1', 'intermediate', 3);
      await scriviDomanda('g11', 'm1', 'standard', 1);

      final domande = await service.domandeStream('g11').first;
      expect(domande.map((d) => d.questionId).toList(), ['m1', 'a1', 'z1']);
      expect(domande.map((d) => d.points).toList(), [1, 3, 5]);
    });

    test('giornata senza domande: lista vuota, non un errore', () async {
      expect(await service.domandeStream('g11').first, isEmpty);
    });

    test('giornata non indicata: nessuna query', () async {
      expect(await service.domandeStream('').first, isEmpty);
    });

    test('legge la scheda completa 3 + 4 + 3', () async {
      var n = 0;
      for (final voce in PronosticiRules.domandePerTier.entries) {
        for (var i = 0; i < voce.value; i++) {
          await scriviDomanda('g11', 'q${n++}', voce.key.name, voce.key.punti);
        }
      }
      final domande = await service.domandeStream('g11').first;
      expect(domande, hasLength(PronosticiRules.numDomande));
      for (final voce in PronosticiRules.domandePerTier.entries) {
        expect(
          domande.where((d) => d.tier == voce.key).length,
          voce.value,
          reason: voce.key.name,
        );
      }
    });
  });

  test(
    'legge i testi per id anche dopo la risoluzione o l’annullamento',
    () async {
      await scriviDomanda('g11', 'q1', 'standard', 1, stato: 'resolved');
      await scriviDomanda('g11', 'q2', 'premium', 5, stato: 'annulled');
      await scriviDomanda('g12', 'q1', 'standard', 1);
      expect(await service.testiDomande('g11'), {
        'q1': 'Domanda q1',
        'q2': 'Domanda q2',
      });
    },
  );

  group('schedaStream', () {
    test('la scheda dell\'utente, quando esiste', () async {
      await db
          .collection('users')
          .doc('u1')
          .collection('predictions')
          .doc('g11')
          .set({
            'risposte': {'q0': 'A'},
            'versione': 2,
            'valida': true,
          });
      final scheda = await service.schedaStream('u1', 'g11').first;
      expect(scheda, isNotNull);
      expect(scheda!.versione, 2);
      expect(scheda.risposte, {'q0': 'A'});
    });

    test(
      'nessuna scheda salvata ⇒ null, che è il caso del 44 d\'ufficio',
      () async {
        expect(await service.schedaStream('u1', 'g11').first, isNull);
      },
    );

    test('uid o giornata vuoti ⇒ null senza query', () async {
      expect(await service.schedaStream('', 'g11').first, isNull);
      expect(await service.schedaStream('u1', '').first, isNull);
    });
  });

  test('il timeout della callable è quello dichiarato dall\'app', () {
    // Stesso valore di LeaguesService e di saveLineup: un backend
    // irraggiungibile deve fallire in fretta, non bloccare la UI ~70 s.
    expect(PronosticiService.callableTimeout, const Duration(seconds: 20));
  });
}
