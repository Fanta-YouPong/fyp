import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/scores/widgets/pagella_widgets.dart';
import 'package:fyp/features/team/pagelle_squadra_view.dart';

void main() {
  testWidgets('official score explains team subtotal and adjustment', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: const GiornataScoreModel(
            giornataId: 'g01',
            punti: 71.5,
            punteggioCalcolato: 70,
            correzioneAdmin: 1.5,
          ),
          snapshot: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Risultato rettificato'), findsOneWidget);
    expect(find.text('Totale calcolato'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('+1,5'), findsOneWidget);
    expect(find.text('71,5'), findsOneWidget);
    expect(find.text('Formazione storica non disponibile.'), findsOneWidget);
  });

  testWidgets('closed matchday shows bench decisions from provisional score', (
    tester,
  ) async {
    final starters = List.generate(11, (i) => 't$i');
    final bench = List.generate(5, (i) => 'b$i');
    final source = _FakeSource(
      score: _completeScore(starters, replacementId: 'b0'),
      snapshot: (titolari: starters, panchina: bench),
      players: [
        for (final id in [...starters, ...bench]) _player(id),
      ],
    );
    await tester.pumpWidget(_view(source, stato: StatoGiornata.chiusa));
    await tester.pumpAndSettle();

    expect(find.text('Risultato provvisorio'), findsOneWidget);
    expect(find.text('Regole delle sostituzioni'), findsOneWidget);
    expect(find.textContaining('Uscito ·'), findsOneWidget);
    expect(find.text('Sostituzioni previste'), findsNothing);
    expect(source.publicVoteReads, 0);
  });

  testWidgets(
    'closed matchday handles a short bench and shows audited reasons',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final starters = List.generate(11, (i) => 't$i');
      const bench = ['b0', 'b1'];
      final score = GiornataScoreModel(
        giornataId: 'g01',
        punti: 64,
        dettaglio: [
          const ScoreDetail(playerId: 't0', votoFinale: 4, votoPolitico: true),
          for (final id in starters.skip(1))
            ScoreDetail(playerId: id, votoFinale: 6),
        ],
        motiviPanchina: const {'b0': 'fuoriRosa', 'b1': 'senzaVoto'},
      );

      await tester.pumpWidget(
        _view(
          _FakeSource(
            score: score,
            snapshot: (titolari: starters, panchina: bench),
            players: [
              for (final id in [...starters, ...bench]) _player(id),
            ],
          ),
          stato: StatoGiornata.chiusa,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Voto politico · nessuna riserva idonea'),
        findsOneWidget,
      );
      await tester.fling(
        find.byType(ListView).last,
        const Offset(0, -1500),
        900,
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Fuori rosa alla scadenza'), findsOneWidget);
      expect(find.textContaining('Nessun voto utile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('closed matchday still waiting for data has a retry action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(
        _FakeSource(snapshot: null, score: null),
        stato: StatoGiornata.chiusa,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Il motore'), findsOneWidget);
    expect(find.text('Riprova'), findsOneWidget);
    expect(find.text('Risultato ufficiale'), findsNothing);
  });

  testWidgets(
    'legacy tournament total with missing details is not 44 d’ufficio',
    (tester) async {
      await tester.pumpWidget(
        _view(
          _FakeSource(
            score: const GiornataScoreModel(
              giornataId: 'g01',
              punti: 72,
              tipo: TipoGiornata.torneo,
            ),
            snapshot: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('72'), findsOneWidget);
      expect(
        find.text('Dettaglio storico dei pronostici non disponibile.'),
        findsOneWidget,
      );
      expect(find.textContaining('44 punti'), findsNothing);
    },
  );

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

  // #105: il motivo scritto dal motore arriva fino al riquadro d'ufficio.
  testWidgets('ufficio score shows the reason written by the engine', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: const GiornataScoreModel(
            giornataId: 'g01',
            punti: 44,
            ufficio: true,
            ufficioMotivo: 'iscrizioneTardiva',
          ),
          snapshot: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final view = tester.widget<UfficioView>(find.byType(UfficioView));
    expect(view.motivo, 'iscrizioneTardiva');
    expect(find.text('Rosa completata dopo la deadline'), findsOneWidget);
  });

  // #105: una giornata torneo va a PronosticiScoreView prima del controllo
  // d'ufficio. Con `iscrizioneTardiva` (gestfyp calcolo.js, esitoTardivo)
  // la vista diceva comunque «Scheda non compilata»: la Home diceva il
  // motivo vero e Squadra un altro.
  testWidgets('tournament ufficio for late roster shows the real reason', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: const GiornataScoreModel(
            giornataId: 'g01',
            punti: 44,
            ufficio: true,
            tipo: TipoGiornata.torneo,
            ufficioMotivo: 'iscrizioneTardiva',
          ),
          snapshot: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rosa completata dopo la deadline'), findsOneWidget);
    expect(
      find.textContaining('completata dopo la deadline di questa giornata'),
      findsOneWidget,
    );
    expect(find.text('Scheda non compilata'), findsNothing);
    expect(find.textContaining('Nessuna scheda'), findsNothing);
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

  testWidgets('historical report loads players by snapshot ids', (
    tester,
  ) async {
    final titolari = List.generate(11, (i) => 't$i');
    final panchina = List.generate(5, (i) => 'b$i');
    final snapshotIds = [...titolari, ...panchina];
    final source = _FakeSource(
      score: _completeScore(titolari),
      snapshot: (titolari: titolari, panchina: panchina),
      players: [for (final id in snapshotIds) _player(id)],
    );

    await tester.pumpWidget(_view(source));
    await tester.pumpAndSettle();

    expect(source.requestedPlayerIds, orderedEquals(snapshotIds));
    expect(find.text('t0'), findsOneWidget);
    expect(find.text('Formazione storica non disponibile.'), findsNothing);
  });

  testWidgets('missing referenced player rejects the historical report', (
    tester,
  ) async {
    final titolari = List.generate(11, (i) => 't$i');
    final panchina = List.generate(5, (i) => 'b$i');
    final ids = [...titolari, ...panchina];
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: _completeScore(titolari),
          snapshot: (titolari: titolari, panchina: panchina),
          players: [for (final id in ids.skip(1)) _player(id)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Formazione storica non disponibile.'), findsOneWidget);
    expect(find.byType(PagellaSlotCard), findsNothing);
  });

  testWidgets('le soluzioni compaiono solo per la revisione pubblicata', (
    tester,
  ) async {
    final calcolo = DateTime(2026, 12, 8, 12);
    final fonte = _FakeSource(
      snapshot: null,
      score: GiornataScoreModel(
        giornataId: 'g01',
        punti: 61,
        tipo: TipoGiornata.torneo,
        calcoloEseguitoAt: calcolo,
        pronostici: const PronosticiScore(
          base: 60,
          corrette: 1,
          puntiPronostici: 1,
          dettaglio: [
            DettaglioPronostico(
              questionId: 'q1',
              esito: EsitoPronostico.corretta,
              risposta: 'Sì',
              soluzioni: ['Sì'],
              puntiAssegnati: 1,
            ),
          ],
        ),
      ),
    );
    for (final (pipeline, pubblicataAt) in [
      ('ready', calcolo),
      ('published', calcolo.subtract(const Duration(minutes: 1))),
    ]) {
      await tester.pumpWidget(
        _view(fonte, pipeline: pipeline, pubblicataAt: pubblicataAt),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Le soluzioni saranno visibili dopo la pubblicazione.'),
        findsOneWidget,
      );
      expect(find.text('Domanda 1'), findsNothing);
    }

    await tester.pumpWidget(
      _view(
        fonte,
        pipeline: 'published',
        pubblicataAt: calcolo.add(const Duration(minutes: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Domanda 1'), findsOneWidget);
  });

  testWidgets('substituted bench row uses authoritative score vote', (
    tester,
  ) async {
    final titolari = List.generate(11, (i) => 't$i');
    final panchina = List.generate(5, (i) => 'b$i');
    await tester.pumpWidget(
      _view(
        _FakeSource(
          score: _completeScore(
            titolari,
            replacementId: 'b0',
            replacementVote: 7.5,
          ),
          snapshot: (titolari: titolari, panchina: panchina),
          players: [
            for (final id in [...titolari, ...panchina]) _player(id),
          ],
          publicVotes: const {'b0': null},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -2000),
      1000,
    );
    await tester.pumpAndSettle();

    final row = find.byKey(const Key('pagella-roster-player-b0'));
    // La pastiglia canonica scrive il voto all'italiana, con la virgola.
    expect(
      find.descendant(of: row, matching: find.text('7,5')),
      findsOneWidget,
    );
    // "SV" senza punti non deve MAI comparire: un voto assente si scrive
    // "S.V." e non e' uno zero.
    expect(find.descendant(of: row, matching: find.text('SV')), findsNothing);
  });
}

Widget _view(
  PagelleSquadraDataSource source, {
  StatoGiornata stato = StatoGiornata.calcolata,
  String? pipeline,
  DateTime? pubblicataAt,
}) => MaterialApp(
  home: Scaffold(
    body: PagelleSquadraView(
      uid: 'u1',
      giornate: [
        FantagiornataModel(
          id: 'g01',
          numero: 1,
          stato: stato,
          statoPipeline: pipeline,
          pubblicataAt: pubblicataAt,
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
    this.publicVotes = const {},
  });

  final GiornataScoreModel? score;
  final ({List<String> titolari, List<String> panchina})? snapshot;
  final List<PlayerModel>? players;
  final Map<String, double?> publicVotes;
  List<String>? requestedPlayerIds;
  int publicVoteReads = 0;

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async => score;

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async => snapshot;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> playerIds) async {
    requestedPlayerIds = List.of(playerIds);
    return players ??
        [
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
  }

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> playerIds,
  ) async {
    publicVoteReads++;
    return publicVotes;
  }
}

GiornataScoreModel _completeScore(
  List<String> titolari, {
  String? replacementId,
  double replacementVote = 6,
}) => GiornataScoreModel(
  giornataId: 'g01',
  punti: 66,
  dettaglio: [
    for (var i = 0; i < titolari.length; i++)
      ScoreDetail(
        playerId: i == 0 && replacementId != null ? replacementId : titolari[i],
        titolareId: titolari[i],
        votoFinale: i == 0 && replacementId != null ? replacementVote : 6,
        sostituito: i == 0 && replacementId != null,
      ),
  ],
);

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
