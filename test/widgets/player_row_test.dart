import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/theme/app_colors.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/player_avatar_circle.dart';
import 'package:fyp/core/widgets/player_row_card.dart';
import 'package:fyp/core/widgets/vote_badge.dart';
import 'package:fyp/features/team/widgets/player_row.dart';

import 'test_helpers.dart';

/// Contratto di [PlayerRow] DOPO il redesign.
///
/// La suite precedente era un tripwire dichiarato: congelava il
/// comportamento *prima* dello spostamento del widget in `lib/core/widgets/`
/// e della riverniciatura, «cosi' che la riverniciatura debba dichiarare cosa
/// cambia invece di cambiarlo in silenzio». Questa e' la dichiarazione.
///
/// COSA E' CAMBIATO E PERCHE'
///
/// 1. **La riga e' il componente condiviso.** `PlayerRow` e' ora un adattatore
///    di [PlayerRowCard]: la superficie bianca, il raggio, l'ombra e la
///    pastiglia della media non sono piu' riscritti qui. Erano quattro scelte
///    che il design system prende gia', duplicate in un solo punto dell'app.
///
/// 2. **Dorso di categoria.** La riga porta a sinistra il tratto di 3px nella
///    tinta della categoria: e' il dispositivo visivo del redesign, e la riga
///    atleta e' uno dei tre posti in cui e' ammesso.
///
/// 3. **`Cat: 1ª M` → `1ª · M`.** Il puntino medio e' il separatore del
///    sistema; «Cat:» era rumore. L'ordinale resta femminile per la categoria
///    («terza categoria») e maschile per l'indice di panchina («2º»).
///
/// 4. **La media esce dalla riga di metadati.** Il design la mette IN CODA
///    come elemento a se', in `VoteBadge` variante `riga` (48×36) — che e'
///    esattamente il contesto che il design system chiama «riga d'elenco:
///    selettore formazione, rosa». Di conseguenza si scrive `7,5` con la
///    virgola: prima era `7.5` col punto, contro la regola dei numeri
///    all'italiana.
///
/// 5. **Avatar con le iniziali, non un'icona.** `CircleAvatar` con
///    `person_outline` mostrava lo stesso disegno per tutti; ora il ripiego
///    sono le iniziali su fondo tenue della categoria.
///
/// 6. **Selezionata parla «owned», non «riuscito».** `ownedSoft` /
///    `ownedBorder` invece di `selectedSoft` / `selected@40%`: «ce l'hai gia'»
///    e' uno stato permanente, non l'esito di un'azione appena compiuta.
///
/// 7. **Nessun divieto muto.** `disabledReason` spegne la riga E scrive il
///    motivo, che resta pienamente leggibile mentre l'avatar sbiadisce.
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
    avatarUrl: '',
    media: media,
  );
}

Widget _host(Widget child) => testApp(child, theme: buildAppTheme());

/// Superficie della riga: fondo e bordo vivono sul `Material`, non su una
/// `BoxDecoration`. E' quel `Material` a ospitare l'`InkWell` che avvolge il
/// contenuto — con l'InkWell in overlay i bottoni in coda non ricevevano piu'
/// i tocchi (il «Rimuovi dal roster» del Mercato smetteva di funzionare).
({Color fondo, Color bordo}) _superficie(WidgetTester tester) {
  final material = tester.widget<Material>(
    find
        .descendant(of: find.byType(PlayerRow), matching: find.byType(Material))
        .first,
  );
  final forma = material.shape! as RoundedSuperellipseBorder;
  return (fondo: material.color!, bordo: forma.side.color);
}

void main() {
  group('contenuto', () {
    testWidgets('mostra nome e riga categoria/sesso', (tester) async {
      await tester.pumpWidget(_host(PlayerRow(player: _player())));

      expect(find.text('Marco Sereni'), findsOneWidget);
      expect(find.text('1ª · M'), findsOneWidget);
      expect(find.text('Cat: 1ª M'), findsNothing);
    });

    testWidgets('la categoria usa l ordinale femminile della lingua', (
      tester,
    ) async {
      // "3ª" e non "3º": in italiano si legge "terza categoria". L'indice di
      // panchina invece e' maschile ("2º posto"), ed e' testato sotto.
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(categoria: 3, sesso: 'F'))),
      );

      expect(find.text('3ª · F'), findsOneWidget);
    });

    testWidgets('senza avatarUrl mostra le iniziali, non la rete', (
      tester,
    ) async {
      await tester.pumpWidget(_host(PlayerRow(player: _player())));

      expect(find.byType(PlayerAvatarCircle), findsOneWidget);
      expect(find.text('MS'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('il dorso porta la tinta della categoria', (tester) async {
      await tester.pumpWidget(_host(PlayerRow(player: _player(categoria: 3))));

      final dorso = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(PlayerRow),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(dorso.color, AppColors.categoria(3));
    });

    testWidgets('orderIndex mostra l ordinale maschile della panchina', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(), orderIndex: 2)),
      );

      expect(find.text('2º'), findsOneWidget);
    });

    testWidgets('senza orderIndex la casella dell indice non c e', (
      tester,
    ) async {
      await tester.pumpWidget(_host(PlayerRow(player: _player())));

      expect(find.text('1º'), findsNothing);
      expect(find.text('2º'), findsNothing);
    });

    testWidgets('le actions passate arrivano in coda alla riga', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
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
      await tester.pumpWidget(_host(PlayerRow(player: _player(media: 7.5))));

      expect(find.byType(VoteBadge), findsNothing);
      expect(find.text('7,5'), findsNothing);
      expect(find.text('S.V.'), findsNothing);
    });

    testWidgets('showMedia true mostra la media, all italiana', (tester) async {
      // Virgola decimale: `7.5` col punto sembrava scritto da un'altra app.
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(media: 7.5), showMedia: true)),
      );

      expect(find.text('7,5'), findsOneWidget);
      expect(find.text('7.5'), findsNothing);
    });

    testWidgets('media assente si scrive S.V., mai 0', (tester) async {
      // REGOLAMENTO: un voto assente non e' uno zero. Lo zero vero e' un voto
      // negativo e resta rosso.
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(media: null), showMedia: true)),
      );

      expect(find.text('S.V.'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('0,0'), findsNothing);
    });

    testWidgets('la media sta IN CODA, non nella riga di metadati', (
      tester,
    ) async {
      // Era il tripwire della suite precedente, ora soddisfatto: il design
      // mette il voto in coda alla riga, come elemento a se'.
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(media: 7.5), showMedia: true)),
      );

      final meta = tester.getTopLeft(find.text('1ª · M'));
      final voto = tester.getTopLeft(find.text('7,5'));
      expect(
        voto.dx,
        greaterThan(meta.dx),
        reason: 'la pastiglia del voto sta a destra dei metadati',
      );
      expect(find.byType(VoteBadge), findsOneWidget);
      expect(
        tester.widget<VoteBadge>(find.byType(VoteBadge)).variant,
        VoteBadgeVariant.riga,
        reason: 'e la variante e quella della riga d elenco',
      );
    });
  });

  group('interazione', () {
    testWidgets('la chiave della riga porta l id del giocatore', (
      tester,
    ) async {
      // Ci contano `player_detail_sheet_test.dart` e il selettore formazione.
      await tester.pumpWidget(
        _host(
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
        _host(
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
      await tester.pumpWidget(_host(PlayerRow(player: _player())));

      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('i bottoni in coda ricevono il tocco, non la riga', (
      tester,
    ) async {
      // REGRESSIONE. Con l'`InkWell` della riga montato come overlay SOPRA il
      // contenuto, ogni tocco finiva alla riga: nel Mercato il «Rimuovi dal
      // roster» smetteva di funzionare, e guardando lo schermo non si vedeva
      // nulla di strano. L'InkWell e' il GENITORE del contenuto, quindi il
      // bottone e' un suo discendente e vince la contesa del gesto.
      var riga = 0;
      var bottone = 0;
      await tester.pumpWidget(
        _host(
          PlayerRow(
            player: _player(),
            onTap: () => riga++,
            actions: [
              IconButton(
                tooltip: 'Togli',
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: () => bottone++,
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.byTooltip('Togli'));
      await tester.pump();
      expect(bottone, 1);
      expect(riga, 0, reason: 'il tocco non deve arrivare anche alla riga');

      await tester.tap(find.text('Marco Sereni'));
      await tester.pump();
      expect(riga, 1);
    });

    testWidgets('bloccata: niente tap, ma il motivo e la scheda restano', (
      tester,
    ) async {
      // Un divieto muto e' un difetto. E la scheda dell'atleta deve restare
      // consultabile anche quando non lo si puo' schierare.
      var tap = 0;
      var longPress = 0;
      await tester.pumpWidget(
        _host(
          PlayerRow(
            player: _player(),
            disabledReason: 'Blocco alto già completo · 5 su 5',
            onTap: () => tap++,
            onLongPress: () => longPress++,
          ),
        ),
      );

      expect(find.text('Blocco alto già completo · 5 su 5'), findsOneWidget);
      // Il motivo prende il posto dei metadati: due righe di contesto in una
      // riga alta 60 non ci stanno, e il motivo e' quella che conta.
      expect(find.text('1ª · M'), findsNothing);

      await tester.tap(find.byType(PlayerRow));
      await tester.pump();
      expect(tap, 0);

      await tester.longPress(find.byType(PlayerRow));
      await tester.pump();
      expect(longPress, 1);
    });
  });

  group('stato selezionato', () {
    // Le asserzioni sono SIMBOLICHE (token, non esadecimali).
    testWidgets('non selezionata: superficie e bordo neutri', (tester) async {
      await tester.pumpWidget(_host(PlayerRow(player: _player())));

      final s = _superficie(tester);
      expect(s.fondo, AppColors.surface);
      expect(s.bordo, AppColors.border);
    });

    testWidgets('selezionata: parla il linguaggio «gia in rosa»', (
      tester,
    ) async {
      // NON il verde di riuscita: `ownedSoft`/`ownedBorder` sono lo stato
      // permanente «ce l'hai gia'», e tenerli uguali all'esito faceva leggere
      // ogni riga della rosa come una conferma appena avvenuta.
      await tester.pumpWidget(
        _host(PlayerRow(player: _player(), selected: true)),
      );

      final s = _superficie(tester);
      expect(s.fondo, AppColors.ownedSoft);
      expect(s.bordo, AppColors.ownedBorder);
    });
  });
}
