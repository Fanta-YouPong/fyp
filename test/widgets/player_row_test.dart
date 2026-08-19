import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/features/team/widgets/player_row.dart';

import 'test_helpers.dart';

/// Regressione di comportamento di [PlayerRow].
///
/// Il widget e' condiviso da rosa, selettore formazione, riepilogo e foglietto
/// di scambio (nove chiamate in quattro file) e fino a qui non aveva ALCUN
/// test: l'unica asserzione che lo sfiorava era il forwarding del tap in
/// `player_detail_sheet_test.dart`. Questa suite congela il contratto PRIMA
/// dello spostamento in `lib/core/widgets/` e della riverniciatura previsti
/// dal redesign, cosi' che la riverniciatura debba dichiarare cosa cambia
/// invece di cambiarlo in silenzio.
///
/// Niente golden qui, di proposito: `docs/golden-test-plan.md` §4.1 stabilisce
/// che il golden della riga si scrive DOPO lo spostamento, sul widget gia'
/// riverniciato, perche' un riferimento fatto adesso sarebbe invalidato in
/// ogni suo pixel.
///
/// [PlayerModel] e' costruito qui a mano e non con `testPlayer()`: l'helper
/// non espone `media` (blocco aperto, `docs/golden-test-plan.md` §4.3) e
/// aggiungerglielo romperebbe `player_tile_test.dart`.
PlayerModel _player({
  String id = 'p1',
  String nome = 'Marco Sereni',
  int categoria = 1,
  String sesso = 'M',
  double? media,
}) {
  return PlayerModel(
    id: id,
    nome: nome,
    categoria: categoria,
    rank: 1,
    prezzo: 30,
    punteggioMedio: 0,
    sesso: sesso,
    dataNascita: DateTime(2000, 1, 1),
    // avatarUrl VUOTO: con un URL la riga costruisce una NetworkImage e il
    // test toccherebbe la rete.
    avatarUrl: '',
    media: media,
  );
}

BoxDecoration _decorazione(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(PlayerRow),
          matching: find.byType(Container),
        )
        .first,
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('contenuto', () {
    testWidgets('mostra nome e riga categoria/sesso', (tester) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player())));

      expect(find.text('Marco Sereni'), findsOneWidget);
      expect(find.text('Cat: 1ª M'), findsOneWidget);
    });

    testWidgets('la categoria usa l ordinale femminile della lingua', (
      tester,
    ) async {
      // "3ª" e non "3º": in italiano si legge "terza categoria". L'indice di
      // panchina invece e' maschile ("2º posto"), ed e' testato sotto.
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(categoria: 3, sesso: 'F'))),
      );

      expect(find.text('Cat: 3ª F'), findsOneWidget);
    });

    testWidgets('senza avatarUrl usa l icona di ripiego, non la rete', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player())));

      expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isNull);
    });

    testWidgets('orderIndex mostra l ordinale maschile della panchina', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(), orderIndex: 2)),
      );

      expect(find.text('2º'), findsOneWidget);
    });

    testWidgets('senza orderIndex la casella dell indice non c e', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player())));

      expect(find.text('1º'), findsNothing);
      expect(find.text('2º'), findsNothing);
    });

    testWidgets('le actions passate arrivano in coda alla riga', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(
          PlayerRow(
            player: _player(),
            actions: const [Icon(Icons.swap_horiz_rounded)],
          ),
        ),
      );

      expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);
    });
  });

  group('media', () {
    testWidgets('showMedia false non mostra alcuna media', (tester) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player(media: 7.5))));

      expect(find.text('7.5'), findsNothing);
      expect(find.text('S.V.'), findsNothing);
    });

    testWidgets('showMedia true mostra la media', (tester) async {
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(media: 7.5), showMedia: true)),
      );

      expect(find.text('7.5'), findsOneWidget);
    });

    testWidgets('media assente si scrive S.V., mai 0', (tester) async {
      // REGOLAMENTO: un voto assente non e' uno zero. Lo zero vero e' un voto
      // negativo e resta rosso.
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(media: null), showMedia: true)),
      );

      expect(find.text('S.V.'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('0.0'), findsNothing);
    });

    testWidgets('oggi la media sta INLINE nella riga di metadati', (
      tester,
    ) async {
      // TRIPWIRE VOLUTO, non una preferenza estetica.
      //
      // Il design approvato (screenshot 06/08/12, misurati: pastiglia 48×36)
      // mette la media IN CODA alla riga, come elemento a se', non dentro la
      // riga di metadati sotto il nome dov'e' oggi. Spostarla e' una
      // riverniciatura strutturale, rimandata insieme allo spostamento del
      // widget in `lib/core/widgets/`.
      //
      // Questo test fallisce nel momento in cui qualcuno la sposta: e' il
      // punto in cui la divergenza va DICHIARATA (report o
      // `docs/design-deviations.md`) invece di essere assorbita in silenzio.
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(media: 7.5), showMedia: true)),
      );

      final rigaMetadati = find
          .ancestor(of: find.text('Cat: 1ª M'), matching: find.byType(Row))
          .first;

      expect(
        find.descendant(of: rigaMetadati, matching: find.text('7.5')),
        findsOneWidget,
        reason: 'la media non e piu inline: aggiornare il report di redesign',
      );
    });
  });

  group('interazione', () {
    testWidgets('la chiave della riga porta l id del giocatore', (
      tester,
    ) async {
      // Ci contano `player_detail_sheet_test.dart` e il selettore formazione.
      await tester.pumpWidget(
        testApp(
          PlayerRow(
            player: _player(id: 'abc'),
            onTap: () {},
          ),
        ),
      );

      expect(find.byKey(const Key('lineup-player-abc')), findsOneWidget);
    });

    testWidgets('onTap e onLongPress restano azioni distinte', (tester) async {
      // Nel selettore il tap schiera/toglie, quindi la scheda giocatore DEVE
      // stare sul long press: se il tap la aprisse, schierare diventerebbe
      // impossibile.
      var tap = 0;
      var longPress = 0;
      await tester.pumpWidget(
        testApp(
          PlayerRow(
            player: _player(),
            onTap: () => tap++,
            onLongPress: () => longPress++,
          ),
        ),
      );

      await tester.tap(find.byType(PlayerRow));
      await tester.pump();
      expect(tap, 1);
      expect(longPress, 0);

      await tester.longPress(find.byType(PlayerRow));
      await tester.pump();
      expect(tap, 1);
      expect(longPress, 1);
    });

    testWidgets('senza onTap la riga non e azionabile', (tester) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player())));

      final inkWell = tester.widget<InkWell>(find.byType(InkWell));
      expect(inkWell.onTap, isNull);
      expect(inkWell.onLongPress, isNull);
    });
  });

  group('stato selezionato', () {
    // Le asserzioni sono SIMBOLICHE (token, non esadecimali): la fase colore
    // del redesign cambia il valore di `selectedSoft`, e un test scritto sul
    // codice esadecimale fallirebbe per una riverniciatura corretta.
    testWidgets('non selezionata: superficie e bordo neutri', (tester) async {
      await tester.pumpWidget(testApp(PlayerRow(player: _player())));

      final d = _decorazione(tester);
      expect(d.color, Colors.white);
      expect((d.border! as Border).top.color, AppColors.border);
    });

    testWidgets('selezionata: parla il linguaggio verde del mercato', (
      tester,
    ) async {
      await tester.pumpWidget(
        testApp(PlayerRow(player: _player(), selected: true)),
      );

      final d = _decorazione(tester);
      expect(d.color, AppColors.selectedSoft);
      expect(
        (d.border! as Border).top.color,
        AppColors.selected.withValues(alpha: 0.4),
      );
    });
  });
}
