import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';
import 'package:fyp/features/team/pagelle_squadra_view.dart';

void main() {
  testWidgets('missing historical snapshot never falls back to score detail', (
    tester,
  ) async {
    await tester.pumpWidget(_view(_FakeSource(snapshot: null)));
    await tester.pumpAndSettle();

    expect(find.text('Formazione storica non disponibile.'), findsOneWidget);
    expect(find.byType(PagellaSlotCard), findsNothing);
    expect(find.byType(PagellaRosterRow), findsNothing);
  });

  testWidgets('incomplete historical snapshot renders no player cards', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(_FakeSource(snapshot: (titolari: ['p1'], panchina: const []))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Formazione storica non disponibile.'), findsOneWidget);
    expect(find.byType(PagellaSlotCard), findsNothing);
    expect(find.byType(PagellaRosterRow), findsNothing);
  });

  testWidgets('ufficio score remains an explicit report', (tester) async {
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: const GiornataScoreModel(
            giornataId: 'g01',
            punti: 44,
            ufficio: true,
          ),
          snapshot: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('44'), findsWidgets);
    expect(find.text('Formazione storica non disponibile.'), findsNothing);
  });

  testWidgets('snapshot starter missing from score rejects the whole report', (
    tester,
  ) async {
    final titolari = List.generate(11, (i) => 't$i');
    final panchina = List.generate(5, (i) => 'b$i');
    final players = [
      for (final id in [...titolari, ...panchina]) _player(id),
    ];
    final score = GiornataScoreModel(
      giornataId: 'g01',
      punti: 60,
      dettaglio: [
        for (final id in titolari.take(10))
          ScoreDetail(playerId: id, titolareId: id, votoFinale: 6),
      ],
    );

    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: score,
          snapshot: (titolari: titolari, panchina: panchina),
          players: players,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Formazione storica non disponibile.'), findsOneWidget);
    expect(find.byType(PagellaSlotCard), findsNothing);
    expect(find.byType(PagellaRosterRow), findsNothing);
  });
}

Widget _view(PagelleSquadraDataSource source) => MaterialApp(
      home: Scaffold(
        body: PagelleSquadraView(
          uid: 'u1',
          giornate: const [
            FantagiornataModel(
              id: 'g01',
              numero: 1,
              stato: StatoGiornata.calcolata,
            ),
          ],
          selectedGid: 'g01',
          showSelector: false,
          dataSource: source,
        ),
      ),
    );

class _FakeSource implements PagelleSquadraDataSource {
  _FakeSource({
    this.score = const GiornataScoreModel(
      giornataId: 'g01',
      punti: 6,
      dettaglio: [ScoreDetail(playerId: 'p1', votoFinale: 6)],
    ),
    required this.snapshot,
    this.players,
  });

  final GiornataScoreModel? score;
  final ({List<String> titolari, List<String> panchina})? snapshot;
  final List<PlayerModel>? players;

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async => score;

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async =>
      snapshot;

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => players ?? [
        PlayerModel(
          id: 'p1',
          nome: 'Player one',
          categoria: 1,
          rank: 1,
          prezzo: 1,
          punteggioMedio: 6,
          sesso: 'M',
          dataNascita: DateTime(2000),
          avatarUrl: '',
        ),
      ];

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> playerIds,
  ) async =>
      const {};
}

PlayerModel _player(String id) => PlayerModel(
      id: id,
      nome: id,
      categoria: 1,
      rank: 1,
      prezzo: 1,
      punteggioMedio: 6,
      sesso: 'M',
      dataNascita: DateTime(2000),
      avatarUrl: '',
    );
