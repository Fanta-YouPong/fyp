// MODELLI DELLA SCHEDA PRONOSTICI — FYP-CONTRACT-TP-001 (fyp #58).
//
// Le costanti di [PronosticiRules] sono uno SPECCHIO di
// `gestfyp/functions/predictions.js`: se il contratto cambia da una parte e
// non dall'altra, la scheda mostra al giocatore una struttura che il server
// non applica. Queste prove esistono per far fallire quel disallineamento
// qui, invece che davanti a chi sta compilando.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/pronostici_models.dart';

Future<DomandaPronostico> _domanda(
  FakeFirebaseFirestore db,
  String id,
  Map<String, dynamic> dati,
) async {
  await db.collection('domande').doc(id).set(dati);
  return DomandaPronostico.fromFirestore(
    await db.collection('domande').doc(id).get(),
  );
}

void main() {
  group('PronosticiRules — struttura del contratto', () {
    test('3 Standard + 4 Intermedi + 3 Premium, dieci in tutto', () {
      expect(PronosticiRules.domandePerTier[TierPronostico.standard], 3);
      expect(PronosticiRules.domandePerTier[TierPronostico.intermediate], 4);
      expect(PronosticiRules.domandePerTier[TierPronostico.premium], 3);
      final totale = PronosticiRules.domandePerTier.values.reduce(
        (a, b) => a + b,
      );
      expect(totale, PronosticiRules.numDomande);
      expect(PronosticiRules.numDomande, 10);
    });

    test('valori 1 / 3 / 5', () {
      expect(TierPronostico.standard.punti, 1);
      expect(TierPronostico.intermediate.punti, 3);
      expect(TierPronostico.premium.punti, 5);
    });

    test('base 60, massimo 90, 44 d\'ufficio', () {
      expect(PronosticiRules.base, 60);
      expect(PronosticiRules.massimo, 90);
      expect(PronosticiRules.ufficio, 44);
    });

    test('il massimo è la base più tutti i pronostici corretti', () {
      final massimoPossibile = PronosticiRules.domandePerTier.entries
          .map((e) => e.key.punti * e.value)
          .reduce((a, b) => a + b);
      expect(PronosticiRules.base + massimoPossibile, PronosticiRules.massimo);
    });
  });

  group('TierPronostico.fromString', () {
    test('riconosce i tre tier del contratto', () {
      expect(TierPronostico.fromString('standard'), TierPronostico.standard);
      expect(
        TierPronostico.fromString('intermediate'),
        TierPronostico.intermediate,
      );
      expect(TierPronostico.fromString('premium'), TierPronostico.premium);
    });

    test('un tier sconosciuto è null, NON standard', () {
      // Un fallback a `standard` mostrerebbe «vale 1 punto» su una domanda
      // che ne può valere 5: meglio non dichiarare la tipologia.
      expect(TierPronostico.fromString('bonus'), isNull);
      expect(TierPronostico.fromString(null), isNull);
    });
  });

  group('DomandaPronostico.fromFirestore', () {
    late FakeFirebaseFirestore db;
    setUp(() => db = FakeFirebaseFirestore());

    test('legge i campi scritti da adminSetDomandeTorneo', () async {
      final d = await _domanda(db, 'q1', {
        'tier': 'premium',
        'points': 5,
        'testo': 'Chi vince il singolare maschile?',
        'opzioni': ['Rossi', 'Bianchi'],
        'stato': 'published',
        'versione': 2,
      });
      expect(d.questionId, 'q1');
      expect(d.tier, TierPronostico.premium);
      expect(d.points, 5);
      expect(d.testo, 'Chi vince il singolare maschile?');
      expect(d.opzioni, ['Rossi', 'Bianchi']);
      expect(d.stato, StatoDomanda.published);
      expect(d.versione, 2);
      expect(d.accettaRisposte, isTrue);
    });

    test('solo `published` accetta risposte', () async {
      for (final stato in ['draft', 'locked', 'resolved', 'annulled']) {
        final d = await _domanda(db, 'q-$stato', {
          'tier': 'standard',
          'points': 1,
          'stato': stato,
        });
        expect(d.accettaRisposte, isFalse, reason: stato);
      }
    });

    test('senza `points` vale quello della tipologia', () async {
      final d = await _domanda(db, 'q2', {
        'tier': 'intermediate',
        'stato': 'published',
      });
      expect(d.points, 3);
    });

    test(
      'documento minimo: nessun campo obbligatorio manda in eccezione',
      () async {
        final d = await _domanda(db, 'q3', const {});
        expect(d.tier, isNull);
        expect(d.points, 0);
        expect(d.testo, '');
        expect(d.opzioni, isEmpty);
        expect(d.stato, StatoDomanda.draft);
      },
    );
  });

  group('ordinaDomande', () {
    test('ordina per tipologia e, a parità, per questionId', () {
      DomandaPronostico d(String id, TierPronostico? t) => DomandaPronostico(
        questionId: id,
        tier: t,
        points: t?.punti ?? 0,
        testo: '',
        opzioni: const [],
        stato: StatoDomanda.published,
      );
      final ordinate = ordinaDomande([
        d('z', TierPronostico.premium),
        d('b', TierPronostico.standard),
        d('a', TierPronostico.premium),
        d('m', TierPronostico.intermediate),
        d('a', TierPronostico.standard),
      ]);
      expect(ordinate.map((x) => '${x.tier?.name}/${x.questionId}').toList(), [
        'standard/a',
        'standard/b',
        'intermediate/m',
        'premium/a',
        'premium/z',
      ]);
    });

    test('una domanda senza tipologia finisce in fondo, non sparisce', () {
      final senzaTier = DomandaPronostico(
        questionId: 'x',
        tier: null,
        points: 0,
        testo: '',
        opzioni: const [],
        stato: StatoDomanda.published,
      );
      final premium = DomandaPronostico(
        questionId: 'a',
        tier: TierPronostico.premium,
        points: 5,
        testo: '',
        opzioni: const [],
        stato: StatoDomanda.published,
      );
      expect(ordinaDomande([senzaTier, premium]), [premium, senzaTier]);
    });
  });

  group('SchedaPronostici.fromFirestore', () {
    late FakeFirebaseFirestore db;
    setUp(() => db = FakeFirebaseFirestore());

    test('legge risposte, versione e validità', () async {
      await db.collection('predictions').doc('g11').set({
        'risposte': {'q1': 'Rossi', 'q2': 'Sì'},
        'versione': 3,
        'valida': true,
      });
      final s = SchedaPronostici.fromFirestore(
        await db.collection('predictions').doc('g11').get(),
      );
      expect(s.giornataId, 'g11');
      expect(s.risposte, {'q1': 'Rossi', 'q2': 'Sì'});
      expect(s.versione, 3);
      expect(s.valida, isTrue);
      expect(s.esiste, isTrue);
    });

    test('senza versione la scheda non esiste ancora', () async {
      await db.collection('predictions').doc('g11').set(const {});
      final s = SchedaPronostici.fromFirestore(
        await db.collection('predictions').doc('g11').get(),
      );
      expect(s.versione, 0);
      expect(s.esiste, isFalse);
      expect(s.risposte, isEmpty);
    });
  });
}
