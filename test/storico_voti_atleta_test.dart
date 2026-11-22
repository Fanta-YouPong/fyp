import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/storico_voto_atleta.dart';
import 'package:fyp/core/services/scores_repository.dart';

void main() {
  late FakeFirebaseFirestore db;
  late ScoresRepository repository;

  setUp(() {
    db = FakeFirebaseFirestore();
    repository = ScoresRepository(firestore: db);
  });

  Future<void> giornata(
    int n, {
    String stato = 'calcolata',
    String tipo = 'campionato',
    String? pipeline,
  }) => db.doc('fantagiornate/g$n').set({
    'numero': n,
    'tipo': tipo,
    'stato': stato,
    'dataInizio': Timestamp.fromDate(DateTime(2026, 10, n)),
    if (pipeline != null) 'statoPipeline': pipeline,
  });

  Future<void> voto(int n, bool presente, num? valore) => db
      .doc('fantagiornate/g$n/results/p1')
      .set({'presente': presente, 'votoFinale': valore});

  test(
    'distingue zero, S.V., assenza, torneo e pubblicazione pendente',
    () async {
      await giornata(1);
      await giornata(2);
      await giornata(3);
      await giornata(4, tipo: 'torneo');
      await giornata(5, stato: 'chiusa');
      await giornata(6, pipeline: 'revised');
      await giornata(7, stato: 'programmata');
      await voto(1, true, 0);
      await voto(2, false, null);
      await voto(4, true, 8);
      await voto(5, true, 9);
      await voto(6, true, 10);

      final giorni = await repository.calendarioStoricoAtleta();
      final storico = await repository.storicoVotiAtleta(
        'p1',
        giorni,
        ora: DateTime(2026, 10, 6, 18),
      );

      expect(storico.map((r) => r.giornata.numero), [7, 6, 5, 4, 3, 2, 1]);
      expect(storico.map((r) => r.stato), [
        StatoVotoAtleta.daDisputare,
        StatoVotoAtleta.inAttesa,
        StatoVotoAtleta.inAttesa,
        StatoVotoAtleta.nonPrevisto,
        StatoVotoAtleta.nonDisponibile,
        StatoVotoAtleta.senzaVoto,
        StatoVotoAtleta.pubblicato,
      ]);
      expect(storico.map((r) => r.voto), [
        null,
        null,
        null,
        null,
        null,
        null,
        0,
      ]);
    },
  );

  test(
    'ignora voti incoerenti e usa solo un breakdown privato compatibile',
    () async {
      await giornata(1);
      await giornata(2);
      await voto(1, true, null);
      await voto(2, true, 7.5);
      final giorni = await repository.calendarioStoricoAtleta();
      final storico = await repository.storicoVotiAtleta(
        'p1',
        giorni,
        ora: DateTime(2026, 10, 3),
      );
      expect(storico.last.stato, StatoVotoAtleta.nonDisponibile);
      final pubblicato = storico.first;
      final ref = db.doc('users/u1/scores/g2');
      Future<void> score({bool override = false, double voto = 7.5}) =>
          ref.set({
            'punti': 80,
            'calcolatoAt': Timestamp.fromDate(DateTime(2026, 10, 2)),
            'dettaglio': [
              {
                'playerId': 'p1',
                'votoFinale': voto,
                'override': override,
                'breakdown': {
                  'base': 7.5,
                  'eventi': [],
                  'preArrotondamento': 7.5,
                  'delta': 0,
                },
              },
            ],
          });

      await score(override: true);
      expect(
        (await repository.dettaglioVotoPubblico(
          'p1',
          pubblicato,
          uid: 'u1',
        )).breakdown,
        isNull,
      );
      await score(voto: 8);
      expect(
        (await repository.dettaglioVotoPubblico(
          'p1',
          pubblicato,
          uid: 'u1',
        )).votoFinale,
        7.5,
      );
      await score();
      expect(
        (await repository.dettaglioVotoPubblico(
          'p1',
          pubblicato,
          uid: 'u1',
        )).breakdown?.base,
        7.5,
      );
    },
  );

  test(
    'una rettifica successiva al calendario non mostra il nuovo voto',
    () async {
      await giornata(1, pipeline: 'published');
      await voto(1, true, 6);
      final calendario = await repository.calendarioStoricoAtleta();
      await db.doc('fantagiornate/g1').update({'statoPipeline': 'finalized'});
      await voto(1, true, 10);

      final righe = await repository.storicoVotiAtleta(
        'p1',
        calendario,
        ora: DateTime(2026, 10, 3),
      );
      expect(righe.single.stato, StatoVotoAtleta.inAttesa);
      expect(righe.single.voto, isNull);
    },
  );
}
