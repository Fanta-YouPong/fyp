import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/scores_repository.dart';

/// Scheda atleta, sezione «Ultima giornata» (audit UI del 15/10/2026,
/// intervento 6): l'ultima giornata calcolata CON voti atleta, il voto
/// pubblico e, se l'atleta era fra i propri slot, la scomposizione.
void main() {
  late FakeFirebaseFirestore db;
  late ScoresRepository repo;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = ScoresRepository(firestore: db);
    Future<void> giornata(String id, int n, String tipo, DateTime d) =>
        db.collection('fantagiornate').doc(id).set({
          'numero': n,
          'tipo': tipo,
          'stato': 'calcolata',
          'dataInizio': Timestamp.fromDate(d),
        });
    await giornata('g1', 1, 'campionato', DateTime(2026, 10, 3));
    await giornata('g2', 2, 'campionato', DateTime(2026, 10, 10));
    // Giornata a pronostici: nessun voto atleta, non conta come «ultima».
    await giornata('g3', 3, 'torneo', DateTime(2026, 10, 12));
    await db
        .collection('fantagiornate')
        .doc('g2')
        .collection('results')
        .doc('p1')
        .set({'presente': true, 'votoFinale': 10.0});
  });

  test('nessuna giornata calcolata: null', () async {
    final vuoto = ScoresRepository(firestore: FakeFirebaseFirestore());
    expect(await vuoto.ultimoVotoAtleta('p1'), isNull);
  });

  test('salta le giornate a pronostici e legge il voto pubblico', () async {
    final u = await repo.ultimoVotoAtleta('p1');
    expect(u!.giornata.id, 'g2');
    expect(u.voto, 10.0);
    expect(u.dettaglio, isNull);
  });

  test('atleta assente: S.V.', () async {
    final u = await repo.ultimoVotoAtleta('p9');
    expect(u!.giornata.id, 'g2');
    expect(u.voto, isNull);
  });

  test('con la propria pagella porta la scomposizione dello slot', () async {
    await db.collection('users').doc('u1').collection('scores').doc('g2').set({
      'punti': 83,
      'dettaglio': [
        {
          'playerId': 'p1',
          'votoFinale': 10.0,
          'breakdown': {
            'base': 6,
            'eventi': [
              {'codice': 'V', 'label': 'Vittoria', 'valore': 2},
            ],
            'preArrotondamento': 9.8,
            'delta': 0.2,
          },
        },
        {'playerId': 'p2', 'votoFinale': 6.0},
      ],
    });
    final u = await repo.ultimoVotoAtleta('p1', uid: 'u1');
    expect(u!.dettaglio!.playerId, 'p1');
    expect(u.dettaglio!.breakdown!.eventi.single.label, 'Vittoria');

    final altro = await repo.ultimoVotoAtleta('p9', uid: 'u1');
    expect(altro!.dettaglio, isNull);
  });
}
