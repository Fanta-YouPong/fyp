import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/services/scores_repository.dart';
import 'package:fyp/features/scores/pagelle_logic.dart';

void main() {
  test(
    'un documento di sola correzione non equivale a uno score zero',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = ScoresRepository(firestore: db);
      final ref = db.collection('users/u1/scores').doc('g01');
      await ref.set({'correzioneAdmin': 2});
      expect(await repo.scoreFor('u1', 'g01'), isNull);

      await ref.set({'punti': 0});
      expect((await repo.scoreFor('u1', 'g01'))?.punti, 0);
    },
  );

  test('usa il finale ufficiale e legge solo le motivazioni valide', () async {
    final db = FakeFirebaseFirestore();
    final repo = ScoresRepository(firestore: db);
    final ref = db.collection('users/u1/scores').doc('g01');
    await ref.set({
      'punteggioFinale': 63.5,
      'punti': 61,
      'punteggioCalcolato': 65,
      'correzioneAdmin': -1.5,
      'panchinaAudit': [
        {'playerId': 'p1', 'motivo': 'senzaVoto'},
        {'playerId': 'p2', 'motivo': 4},
      ],
    });
    final score = (await repo.scoreFor('u1', 'g01'))!;
    expect(score.punti, 63.5);
    expect(score.punteggioCalcolato, 65);
    expect(score.correzioneAdmin, -1.5);
    expect(score.motiviPanchina, {'p1': 'senzaVoto'});
  });

  test('il macrobonus proviene dalla proiezione ufficiale separata', () async {
    final db = FakeFirebaseFirestore();
    final repo = ScoresRepository(firestore: db);
    await db.collection('classifiche/generale/entries').doc('u1').set({
      'punti': 35,
      'generalTotal': 35,
      'macrobonusTotal': 4.5,
    });
    expect(await repo.macrobonusInClassifica('u1'), 4.5);
    expect(await repo.macrobonusInClassifica('u2'), isNull);
  });

  test(
    'il ricalcolo più recente resta provvisorio finché non pubblicato',
    () async {
      final db = FakeFirebaseFirestore();
      final ref = db.collection('fantagiornate').doc('g01');
      final iniziale = DateTime(2026, 10, 5);
      final ricalcolo = DateTime(2026, 11, 5);
      final score = GiornataScoreModel(
        giornataId: 'g01',
        punti: 66,
        calcolatoAt: iniziale,
        calcoloEseguitoAt: ricalcolo,
      );
      await ref.set({
        'stato': 'calcolata',
        'statoPipeline': 'published',
        'pubblicataAt': Timestamp.fromDate(iniziale),
      });
      expect(
        statoPunteggioDa(
          score,
          FantagiornataModel.fromFirestore(await ref.get()),
        ),
        StatoPunteggio.provvisorio,
      );
      await ref.update({'pubblicataAt': Timestamp.fromDate(ricalcolo)});
      expect(
        statoPunteggioDa(
          score,
          FantagiornataModel.fromFirestore(await ref.get()),
        ),
        StatoPunteggio.rettificato,
      );
    },
  );
}
