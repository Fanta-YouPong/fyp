import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/calendar/formazione_giornata_view.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';
import 'package:fyp/features/team/pagelle_squadra_view.dart';

/// La formazione di una giornata CALCOLATA deve mostrare i voti e i subentri:
/// prima elencava solo nome e categoria, e proprio nella schermata dove i
/// punteggi contano di piu' non ce n'era traccia (beta del 25/07/2026).
void main() {
  final titolari = List.generate(11, (i) => 't$i');
  final panchina = List.generate(5, (i) => 'b$i');

  testWidgets('giornata calcolata: pagella con voti e subentri', (
    tester,
  ) async {
    // Il titolare t0 e' S.V. e al suo posto e' subentrato il panchinaro b0.
    final score = GiornataScoreModel(
      giornataId: 'g01',
      punti: 71.5,
      dettaglio: [
        ScoreDetail(
          playerId: 'b0',
          titolareId: 't0',
          votoFinale: 7.5,
          sostituito: true,
        ),
        for (final id in titolari.skip(1))
          ScoreDetail(playerId: id, titolareId: id, votoFinale: 6.4),
      ],
    );

    // Viewport alto: la pagella è una ListView e con lo schermo di default
    // gli slot in fondo (fra cui il subentro) non verrebbero costruiti.
    await tester.binding.setSurfaceSize(const Size(500, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: FormazioneGiornataView(
          uid: 'u1',
          giornata: _giornata(StatoGiornata.calcolata),
          pagelleDataSource: _FakeSource(
            score: score,
            snapshot: (titolari: titolari, panchina: panchina),
            players: [
              for (final id in [...titolari, ...panchina]) _player(id),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pagella · giornata 1'), findsOneWidget);
    // Il totale sta sulla SUPERFICIE DI COMANDO, nello slot del totale di
    // giornata: era una terza card navy con un terzo valore di blu, e il
    // numero era scritto `71.5` col punto invece che all'italiana.
    expect(find.text('TOTALE GIORNATA'), findsOneWidget);
    expect(find.text('71,5'), findsOneWidget);
    expect(find.text('71.5'), findsNothing);
    expect(find.byType(PagellaSlotCard), findsNWidgets(11));
    // Il subentro e' dichiarato da entrambi i lati, non lasciato indovinare:
    // lo slot titolare dice CHI e' entrato al posto di chi, e la riga di
    // panchina dice che quel giocatore e' subentrato.
    expect(find.text('Subentrato'), findsOneWidget);
    expect(find.text('Uscito · Giocatore t0 · S.V.'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    expect(find.textContaining('Panchina · Subentrato'), findsOneWidget);
  });

  testWidgets('il calendario apre l’anteprima dalla formazione chiusa', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FormazioneGiornataView(
          uid: 'u1',
          giornata: _giornata(StatoGiornata.chiusa),
          pagelleDataSource: _FakeSource(
            score: null,
            snapshot: (titolari: titolari, panchina: panchina),
            players: [
              for (final id in [...titolari, ...panchina]) _player(id),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anteprima sostituzioni'));
    await tester.pumpAndSettle();

    expect(find.byType(PagelleSquadraView), findsOneWidget);
    expect(
      find.text('Il motore non ha ancora calcolato questa giornata.'),
      findsOneWidget,
    );
  });
}

FantagiornataModel _giornata(StatoGiornata stato) => FantagiornataModel(
  id: 'g01',
  numero: 1,
  stato: stato,
  dataInizio: DateTime(2026, 7, 25, 20, 30),
  deadline: DateTime(2026, 7, 25, 20, 15),
);

PlayerModel _player(String id) => PlayerModel(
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

class _FakeSource implements PagelleSquadraDataSource {
  _FakeSource({required this.score, required this.snapshot, this.players});

  final GiornataScoreModel? score;
  final ({List<String> titolari, List<String> panchina})? snapshot;
  final List<PlayerModel>? players;

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async => score;

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async => snapshot;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async =>
      players ?? const [];

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> ids,
  ) async => {for (final id in ids) id: null};
}
