import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/widgets/player_avatar_circle.dart';
import 'package:fyp/core/widgets/vote_badge.dart';
import 'package:fyp/features/team/models/roster_filter.dart';
import 'package:fyp/features/team/team_roster_section.dart';
import 'package:fyp/core/widgets/player_detail_sheet.dart';

PlayerModel player({
  required String id,
  required String name,
  required int category,
  required int rank,
  required String gender,
  double? average,
  DateTime? birthDate,
}) {
  return PlayerModel(
    id: id,
    nome: name,
    categoria: category,
    rank: rank,
    prezzo: 17 + rank,
    punteggioMedio: 99,
    sesso: gender,
    dataNascita: birthDate ?? DateTime(2000, 8, 20),
    avatarUrl: '',
    fascia: '$category.2',
    ordineFascia: 2,
    media: average,
  );
}

final roster = <PlayerModel>[
  player(
    id: 'f4',
    name: 'Anna Maria Rossi',
    category: 2,
    rank: 4,
    gender: 'F',
    average: 7.4,
  ),
  player(
    id: 'm2',
    name: 'Zeno Rossi',
    category: 2,
    rank: 2,
    gender: 'M',
    average: 5.5,
  ),
  player(id: 'f1', name: 'Beatrice Rossi', category: 2, rank: 1, gender: 'F'),
  player(
    id: 'a3',
    name: 'Alberto Bianchi',
    category: 1,
    rank: 3,
    gender: 'M',
    average: 8.2,
  ),
  player(
    id: 'b3',
    name: 'Bruno Verdi',
    category: 1,
    rank: 3,
    gender: 'M',
    average: 6.1,
  ),
];

Widget app(
  Widget child, {
  Size size = const Size(800, 900),
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: textScaler),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  test('name, category and gender filters combine without mutating source', () {
    final source = List<PlayerModel>.from(roster);

    final result = filterRoster(
      source,
      const RosterFilter(query: '  ROSSI ', category: 2, gender: 'F'),
    );

    expect(result.map((p) => p.rank), orderedEquals([1, 4]));
    expect(source.map((p) => p.id), orderedEquals(roster.map((p) => p.id)));
  });

  test('results always sort by ascending rank then case-insensitive name', () {
    final result = filterRoster(roster, const RosterFilter());

    expect(
      result.map((p) => p.nome),
      orderedEquals([
        'Beatrice Rossi',
        'Zeno Rossi',
        'Alberto Bianchi',
        'Bruno Verdi',
        'Anna Maria Rossi',
      ]),
    );
  });

  testWidgets('Tutte groups compact rows and shows only public roster data', (
    tester,
  ) async {
    await tester.pumpWidget(app(TeamRosterSection(players: roster)));

    // Sentence case: il maiuscoletto e' riservato allo slot `label`, e
    // «1ª Categoria» era un titolo con la maiuscola in mezzo alla frase.
    expect(find.text('1ª categoria'), findsOneWidget);
    expect(find.text('2ª categoria'), findsOneWidget);
    expect(find.text('Anna Maria Rossi'), findsOneWidget);
    // La riga di contesto e' una sola stringa unita dal puntino medio, il
    // separatore di casa del sistema.
    expect(find.text('2ª · F · 21 CR'), findsOneWidget);
    // La media passa dalla PASTIGLIA DEL VOTO condivisa: numeri all'italiana e
    // scala colori unica, invece di un Text colorato a mano con `7.4`.
    expect(find.text('7,4'), findsOneWidget);
    expect(find.text('7.4'), findsNothing);
    expect(find.text('S.V.'), findsOneWidget);
    expect(
      tester
          .widget<VoteBadge>(find.byKey(const Key('roster-average-f4')))
          .value,
      7.4,
    );
    expect(
      tester
          .widget<VoteBadge>(find.byKey(const Key('roster-average-f1')))
          .value,
      isNull,
    );
    expect(find.textContaining('rank'), findsNothing);
    // La fascia ufficiale si vede in ogni riga che la porta, nella pastiglia
    // colorata (decisione del titolare, 10/10/2026).
    for (final p in roster.where((p) => p.fascia != null)) {
      expect(find.text('Fascia ${p.fascia}'), findsWidgets);
    }
  });

  testWidgets('selected category adds larger avatar, rank and correct age', (
    tester,
  ) async {
    final dated = player(
      id: 'dated',
      name: 'Daria Età',
      category: 2,
      rank: 7,
      gender: 'F',
      birthDate: DateTime(2000, 8, 20),
    );
    await tester.pumpWidget(
      app(
        TeamRosterSection(players: [dated], now: () => DateTime(2026, 7, 18)),
      ),
    );

    await tester.tap(find.byKey(const Key('roster-category-2')));
    await tester.pump();

    // Rank ed eta' entrano nella stessa riga di contesto, dopo categoria,
    // sesso e prezzo. Erano tre `Text` nudi dentro un `Wrap`, senza alcun
    // ruolo tipografico dichiarato.
    expect(find.text('2ª · F · 24 CR · rank 7 · 25 anni'), findsOneWidget);
    // L'avatar NON cambia piu' misura fra vista compatta e dettagliata: nel
    // design la riga atleta ha un solo diametro, e due misure per lo stesso
    // componente facevano sembrare due elenchi diversi la stessa rosa.
    expect(find.byType(PlayerAvatarCircle), findsOneWidget);
  });

  testWidgets('selected category hides invalid or future ages', (tester) async {
    final referenceDate = DateTime(2026, 7, 18);
    await tester.pumpWidget(
      app(
        TeamRosterSection(
          players: [
            player(
              id: 'missing-date',
              name: 'Data Mancante',
              category: 2,
              rank: 1,
              gender: 'F',
              birthDate: referenceDate,
            ),
            player(
              id: 'future-date',
              name: 'Data Futura',
              category: 2,
              rank: 2,
              gender: 'F',
              birthDate: DateTime(2027, 1, 1),
            ),
          ],
          now: () => referenceDate,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('roster-category-2')));
    await tester.pump();

    // Un'eta' non plausibile ora NON compare affatto: «Non disponibile» era
    // l'unica parola lunga della riga e annunciava un dato mancante che
    // l'utente non puo' comunque fornire.
    expect(find.textContaining('Non disponibile'), findsNothing);
    expect(find.textContaining('anni'), findsNothing);
    expect(find.text('2ª · F · 18 CR · rank 1'), findsOneWidget);
    expect(find.text('2ª · F · 19 CR · rank 2'), findsOneWidget);
  });

  testWidgets(
    'search accepts only name characters and combines with controls',
    (tester) async {
      await tester.pumpWidget(app(TeamRosterSection(players: roster)));

      final search = find.byKey(const Key('roster-name-filter'));
      await tester.enterText(search, "Anna 2@-D'Arco!");
      await tester.pump();
      final editable = tester.widget<EditableText>(
        find.descendant(of: search, matching: find.byType(EditableText)),
      );
      expect(editable.controller.text, "Anna -D'Arco");

      await tester.enterText(search, 'rossi');
      await tester.tap(find.byKey(const Key('roster-category-2')));
      await tester.tap(find.byKey(const Key('roster-gender-f')));
      await tester.pump();

      expect(find.text('Anna Maria Rossi'), findsOneWidget);
      expect(find.text('Beatrice Rossi'), findsOneWidget);
      expect(find.text('Zeno Rossi'), findsNothing);
      expect(find.text('Alberto Bianchi'), findsNothing);
    },
  );

  testWidgets('empty results retain all filters', (tester) async {
    await tester.pumpWidget(app(TeamRosterSection(players: roster)));

    await tester.enterText(
      find.byKey(const Key('roster-name-filter')),
      'Nessuno',
    );
    await tester.pump();

    expect(find.text('Nessun atleta con questi filtri.'), findsOneWidget);
    expect(find.byKey(const Key('roster-name-filter')), findsOneWidget);
    expect(find.byKey(const Key('roster-category-filter')), findsOneWidget);
    expect(find.byKey(const Key('roster-gender-filter')), findsOneWidget);
  });

  testWidgets('reset appears only with active filters and clears them all', (
    tester,
  ) async {
    await tester.pumpWidget(app(TeamRosterSection(players: roster)));

    // A filtri spenti "Azzera" non c'è: sarebbe un pulsante inerte.
    expect(find.byKey(const Key('roster-filters-reset')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('roster-name-filter')),
      'rossi',
    );
    await tester.tap(find.byKey(const Key('roster-category-2')));
    await tester.tap(find.byKey(const Key('roster-gender-f')));
    await tester.pump();

    expect(find.text('Zeno Rossi'), findsNothing); // filtri attivi
    expect(find.byKey(const Key('roster-filters-reset')), findsOneWidget);

    await tester.tap(find.byKey(const Key('roster-filters-reset')));
    await tester.pump();

    // Tutti i filtri spenti: torna l'intera rosa e il reset sparisce.
    expect(find.text('Zeno Rossi'), findsOneWidget);
    expect(find.text('Alberto Bianchi'), findsOneWidget);
    expect(find.byKey(const Key('roster-filters-reset')), findsNothing);
  });

  testWidgets('tapping the active category toggles it off', (tester) async {
    await tester.pumpWidget(app(TeamRosterSection(players: roster)));

    // Prima categoria: resta solo la 1ª.
    await tester.tap(find.byKey(const Key('roster-category-1')));
    await tester.pump();
    expect(find.text('Anna Maria Rossi'), findsNothing); // è di 2ª

    // Ritocco la stessa chip: si deseleziona, senza bisogno di una "Tutte".
    await tester.tap(find.byKey(const Key('roster-category-1')));
    await tester.pump();
    expect(find.text('Anna Maria Rossi'), findsOneWidget);
  });

  testWidgets('long names wrap at 320 px and text scale 2 without overflow', (
    tester,
  ) async {
    const longName = 'Alessandra Maria Della Valle-D’Angelo Lunghissima';
    await tester.pumpWidget(
      app(
        TeamRosterSection(
          players: [
            player(
              id: 'long',
              name: longName,
              category: 1,
              rank: 1,
              gender: 'F',
            ),
          ],
        ),
        size: const Size(320, 640),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pump();

    // ACCESSIBILITA' SOPRA IL DESIGN: il design tronca il nome con l'ellissi
    // su una riga sola, ma a corpo ingrandito l'ellissi *cancella* il nome, e
    // perdere contenuto quando si ingrandisce il testo e' ciò che
    // l'accessibilita' vieta. Sopra il 130% il nome va a capo quanto serve
    // (audit UI del 15/10/2026, intervento 8: con due righe soltanto il nome
    // lungo finiva comunque con «…»).
    final name = tester.widget<Text>(find.text(longName));
    expect(name.maxLines, isNull);
    expect(name.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsWidgets);
  });

  testWidgets('player tap is exposed without opening detail UI', (
    tester,
  ) async {
    PlayerModel? tapped;
    await tester.pumpWidget(
      app(
        TeamRosterSection(
          players: [roster.first],
          onPlayerTap: (value) => tapped = value,
        ),
      ),
    );

    await tester.tap(find.byKey(Key('roster-player-${roster.first.id}')));
    await tester.pump();

    expect(tapped, same(roster.first));
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('roster callback can open the common player detail sheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TeamRosterSection(
            players: [roster.first],
            onPlayerTap: (player) => showPlayerDetailSheet(context, player),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(Key('roster-player-${roster.first.id}')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('player-detail-sheet')), findsOneWidget);
  });

  testWidgets('«Azzera filtri» si tocca su almeno 48 dp (#33)', (tester) async {
    // Il pulsante e' basso di proposito (36 dp), ma `shrinkWrap` riduceva
    // anche l'area di tocco a 36: sotto i 48 dp di Material e le linee guida
    // di accessibilita', proprio sul comando che rimette a posto i filtri.
    await tester.pumpWidget(app(TeamRosterSection(players: roster)));
    await tester.tap(find.byKey(const Key('roster-category-2')));
    await tester.pump();

    final reset = find.byKey(const Key('roster-filters-reset'));
    expect(reset, findsOneWidget);
    expect(tester.getSize(reset).height, greaterThanOrEqualTo(48));
  });
}
