import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/giornata_score_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/pagelle_squadra_view.dart';
import 'package:fyp/features/team/widgets/giornata_torneo_view.dart';

/// Le altre due viste della scheda Formazione (fyp#139): la pagella di una
/// giornata gia' calcolata (dalla Home, «Ultima Giornata») e la giornata a
/// pronostici. Stesso schermo da 360×640 e stesse scale di testo della
/// pagina Squadra: niente overflow, e quello che c'e' si raggiunge.

final _titolari = List.generate(11, (i) => 't$i');
final _panchina = List.generate(5, (i) => 'b$i');

PlayerModel _player(String id) => PlayerModel(
  id: id,
  nome: '$id Atleta',
  categoria: 1,
  rank: 1,
  prezzo: 1,
  punteggioMedio: 6,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

final _score = GiornataScoreModel(
  giornataId: 'g01',
  punti: 66.5,
  dettaglio: [
    for (final id in _titolari)
      ScoreDetail(playerId: id, titolareId: id, votoFinale: 6),
  ],
);

class _Fonte implements PagelleSquadraDataSource {
  _Fonte({this.score, this.snapshot, this.errore = false});

  final GiornataScoreModel? score;
  final ({List<String> titolari, List<String> panchina})? snapshot;
  final bool errore;

  @override
  Future<GiornataScoreModel?> scoreFor(String uid, String gid) async {
    if (errore) throw StateError('rete');
    return score;
  }

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async => snapshot;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => [
    for (final id in ids) _player(id),
  ];

  @override
  Future<Map<String, double?>> votiResults(
    String gid,
    List<String> playerIds,
  ) async => const {};
}

const _giornate = [
  FantagiornataModel(id: 'g01', numero: 1, stato: StatoGiornata.calcolata),
  FantagiornataModel(id: 'g02', numero: 2, stato: StatoGiornata.calcolata),
];

void _schermoPiccolo(WidgetTester tester, double scala) {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// La forma della pagina Squadra: barra in alto, selettore di sezione alto
/// 48, e la vista nello spazio che resta.
Future<void> _monta(WidgetTester tester, Widget vista) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        appBar: AppBar(title: const Text('La tua squadra')),
        body: Column(
          children: [
            const SizedBox(height: 48),
            Expanded(child: vista),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _pagelle(_Fonte fonte, {bool selettore = false}) => PagelleSquadraView(
  uid: 'u1',
  giornate: _giornate,
  selectedGid: 'g01',
  showSelector: selettore,
  dataSource: fonte,
);

Future<void> _scorriFino(WidgetTester tester, Finder bersaglio) async {
  for (var i = 0; i < 100 && bersaglio.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(
      // L'elenco verticale, non la fila orizzontale delle giornate.
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable()
          .first,
      const Offset(0, -150),
    );
    await tester.pump();
  }
  expect(
    bersaglio.hitTestable(),
    findsWidgets,
    reason: 'non si raggiunge trascinando',
  );
}

void main() {
  for (final scala in const [1.3, 1.6, 2.0]) {
    group('360×640 a testo ${scala}x', () {
      testWidgets('pagella: l\'ultimo panchinaro si raggiunge e il totale '
          'resta in vista', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(
          tester,
          _pagelle(
            _Fonte(
              score: _score,
              snapshot: (titolari: _titolari, panchina: _panchina),
            ),
          ),
        );

        await _scorriFino(tester, find.text('b4 Atleta'));
        expect(find.text('TOTALE GIORNATA').hitTestable(), findsOneWidget);
        expect(find.text('66,5').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('pagella con il selettore delle giornate', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(
          tester,
          _pagelle(
            _Fonte(
              score: _score,
              snapshot: (titolari: _titolari, panchina: _panchina),
            ),
            selettore: true,
          ),
        );

        expect(find.textContaining('ultima').hitTestable(), findsOneWidget);
        await _scorriFino(tester, find.text('b4 Atleta'));
        expect(tester.takeException(), isNull);
      });

      testWidgets('formazione storica mancante: lo stato vuoto sta nello '
          'schermo', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(tester, _pagelle(_Fonte(score: _score)));

        expect(
          find.text('Formazione storica non disponibile.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('errore di rete: «Riprova» si raggiunge', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(tester, _pagelle(_Fonte(errore: true)));

        await _scorriFino(tester, find.text('Riprova'));
        expect(tester.takeException(), isNull);
      });

      testWidgets('punteggio d\'ufficio', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(
          tester,
          _pagelle(
            _Fonte(
              score: const GiornataScoreModel(
                giornataId: 'g01',
                punti: 44,
                ufficio: true,
                ufficioMotivo: 'formazioneMancante',
              ),
            ),
          ),
        );

        await _scorriFino(tester, find.textContaining("punti d'ufficio"));
        expect(tester.takeException(), isNull);
      });

      testWidgets('giornata torneo calcolata', (tester) async {
        _schermoPiccolo(tester, scala);
        await _monta(
          tester,
          _pagelle(
            _Fonte(
              score: const GiornataScoreModel(
                giornataId: 'g01',
                punti: 72,
                tipo: TipoGiornata.torneo,
              ),
            ),
          ),
        );

        expect(find.text('72').hitTestable(), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('giornata a pronostici: «Vai ai pronostici» si raggiunge', (
        tester,
      ) async {
        _schermoPiccolo(tester, scala);
        final adesso = DateTime.now();
        await _monta(
          tester,
          GiornataTorneoView(
            finestra: FinestraSchieramento(
              aperta: true,
              motivo: MotivoFinestraSchieramento.disponibile,
              giornataTarget: FantagiornataModel(
                id: 'g11',
                numero: 11,
                tipo: TipoGiornata.torneo,
                evento: 'Torneo regionale di Natale',
                nota: 'Valido per la classifica di dicembre',
                dataInizio: adesso.add(const Duration(days: 1)),
                deadline: adesso.add(const Duration(hours: 5)),
              ),
              termine: adesso.add(const Duration(hours: 5)),
            ),
          ),
        );

        await _scorriFino(tester, find.text('Vai ai pronostici'));
        expect(tester.takeException(), isNull);
      });
    });
  }
}
