import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/features/team/models/lineup_draft.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';
import 'package:fyp/core/widgets/player_detail_sheet.dart';

final _player = PlayerModel(
  id: 'public-player',
  nome: 'Alessandra Maria Della Valle-D’Angelo Lunghissima',
  categoria: 2,
  rank: 3,
  prezzo: 21,
  punteggioMedio: 99,
  sesso: 'F',
  dataNascita: DateTime(2000, 8, 20),
  isActive: false,
  avatarUrl: '',
  fascia: '2.3',
  ordineFascia: 4,
  media: null,
  presenzeAVoto: 7,
);

/// Lo stesso giocatore, con una media: `PlayerModel` non ha `copyWith`.
PlayerModel _playerConMedia(double media) => PlayerModel(
  id: _player.id,
  nome: _player.nome,
  categoria: _player.categoria,
  rank: _player.rank,
  prezzo: _player.prezzo,
  punteggioMedio: _player.punteggioMedio,
  sesso: _player.sesso,
  dataNascita: _player.dataNascita,
  isActive: _player.isActive,
  avatarUrl: _player.avatarUrl,
  fascia: _player.fascia,
  ordineFascia: _player.ordineFascia,
  media: media,
  presenzeAVoto: _player.presenzeAVoto,
);

void main() {
  test('playerAge handles the birthday boundary', () {
    expect(playerAge(DateTime(2000, 8, 20), DateTime(2026, 8, 19)), 25);
    expect(playerAge(DateTime(2000, 8, 20), DateTime(2026, 8, 20)), 26);
  });

  test('birth labels reject same-year and future fallback dates', () {
    final now = DateTime(2026, 7, 18);

    expect(playerBirthDateLabel(DateTime(2026, 1, 1), now), 'Non disponibile');
    expect(playerAgeLabel(DateTime(2026, 1, 1), now), 'Non disponibile');
    expect(playerBirthDateLabel(DateTime(2027, 1, 1), now), 'Non disponibile');
    expect(playerAgeLabel(DateTime(2027, 1, 1), now), 'Non disponibile');
    expect(playerBirthDateLabel(DateTime(2000, 8, 20), now), '20/08/2000');
    expect(playerAgeLabel(DateTime(2000, 8, 20), now), '25 anni');
  });

  testWidgets('sheet shows approved public data and hides internal fields', (
    tester,
  ) async {
    await tester.pumpWidget(_launcher());

    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('player-detail-sheet')), findsOneWidget);
    expect(find.text(_player.nome), findsOneWidget);
    expect(find.text('Genere'), findsOneWidget);
    expect(find.text('F'), findsOneWidget);
    expect(find.text('Categoria'), findsOneWidget);
    expect(find.text('2ª'), findsOneWidget);
    expect(find.text('Rank'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Prezzo'), findsOneWidget);
    expect(find.text('21 crediti'), findsOneWidget);
    expect(find.text('Data di nascita'), findsOneWidget);
    expect(find.text('20/08/2000'), findsOneWidget);
    expect(find.text('Età'), findsOneWidget);
    expect(find.text('25 anni'), findsOneWidget);
    expect(find.text('Media'), findsOneWidget);
    expect(find.text('S.V.'), findsOneWidget);
    expect(find.text('Presenze a voto'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    // La fascia si mostra: pastiglia grande sotto il nome e riga per esteso.
    expect(find.byKey(const Key('player-detail-fascia')), findsOneWidget);
    expect(find.text('2.3'), findsOneWidget);
    expect(find.text('Fascia'), findsOneWidget);
    expect(find.textContaining('2.3 · terza fascia della'), findsOneWidget);
    expect(
      find.textContaining('public-player', findRichText: true),
      findsNothing,
    );
    expect(find.textContaining('isActive', findRichText: true), findsNothing);
    expect(find.textContaining('W/D/L', findRichText: true), findsNothing);
    expect(
      find.textContaining('Punteggio medio', findRichText: true),
      findsNothing,
    );
  });

  testWidgets('la media è scritta con la virgola, come ogni voto', (
    tester,
  ) async {
    // Una media è un VOTO: la pastiglia, il mercato e la formazione la
    // scrivono già `7,4`. Qui usciva `7.4`, lo stesso valore in un'altra
    // lingua a seconda di dove lo si guardava.
    await tester.pumpWidget(_launcher(player: _playerConMedia(7.4)));
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    expect(find.text('7,4'), findsOneWidget);
    expect(find.text('7.4'), findsNothing);
  });

  testWidgets('sheet marks fallback and future birth dates unavailable', (
    tester,
  ) async {
    final now = DateTime(2026, 7, 18);
    for (final birthDate in [now, DateTime(2027, 1, 1)]) {
      await tester.pumpWidget(
        _launcher(player: _playerWithBirthDate(birthDate), now: now),
      );
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      expect(find.text('Non disponibile'), findsNWidgets(2));
      expect(find.text('0 anni'), findsNothing);
      expect(find.textContaining('-1 anni'), findsNothing);

      await tester.tap(find.byTooltip('Chiudi dettaglio giocatore'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('sheet scrolls at 320 px and text scale 2 without clipping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_launcher(textScaler: const TextScaler.linear(2)));
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();

    final name = tester.widget<Text>(find.text(_player.nome));
    expect(name.overflow, isNot(TextOverflow.ellipsis));
    expect(
      find.descendant(
        of: find.byKey(const Key('player-detail-sheet')),
        matching: find.byType(Scrollable),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('current formation forwards player taps', (tester) async {
    PlayerModel? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LineupSummaryView(
            draft: LineupDraft(
              roster: [_player],
              titolari: [_player],
              panchina: const [],
            ),
            finestra: const FinestraSchieramento(aperta: false),
            onPlayerTap: (player) => tapped = player,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('lineup-player-public-player')));
    expect(tapped, same(_player));
  });
}

PlayerModel _playerWithBirthDate(DateTime birthDate) => PlayerModel(
  id: _player.id,
  nome: _player.nome,
  categoria: _player.categoria,
  rank: _player.rank,
  prezzo: _player.prezzo,
  punteggioMedio: _player.punteggioMedio,
  sesso: _player.sesso,
  dataNascita: birthDate,
  avatarUrl: _player.avatarUrl,
  fascia: _player.fascia,
  ordineFascia: _player.ordineFascia,
  media: _player.media,
  presenzeAVoto: _player.presenzeAVoto,
);

Widget _launcher({
  TextScaler textScaler = TextScaler.noScaling,
  PlayerModel? player,
  DateTime? now,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: child!,
  ),
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => showPlayerDetailSheet(
            context,
            player ?? _player,
            now: now ?? DateTime(2026, 7, 18),
          ),
          child: const Text('Apri'),
        ),
      ),
    ),
  ),
);
