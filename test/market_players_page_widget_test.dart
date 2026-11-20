import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/core/widgets/fascia_badge.dart';
import 'package:fyp/core/widgets/skeletons.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/market_players_page.dart';
import 'package:fyp/features/market/models/market_draft.dart';
import 'package:fyp/features/market/widgets/crediti_widgets.dart';

class _NoNetworkMarketService implements MarketService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoNetworkAuthService implements AuthService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeededMarketBloc extends MarketBloc {
  _SeededMarketBloc(MarketState seededState)
    : super(
        marketService: _NoNetworkMarketService(),
        authService: _NoNetworkAuthService(),
      ) {
    emit(seededState);
  }
}

PlayerModel _player(
  String id,
  String name, {
  double? media,
  int presenze = 0,
  String? fascia,
  int prezzo = 10,
}) => PlayerModel(
  id: id,
  nome: name,
  categoria: 1,
  rank: 1,
  prezzo: prezzo,
  punteggioMedio: 6,
  sesso: 'F',
  dataNascita: DateTime(2000),
  avatarUrl: '',
  media: media,
  presenzeAVoto: presenze,
  fascia: fascia,
);

Future<MarketBloc> _showPlayers(
  WidgetTester tester, {
  required List<PlayerModel> catalog,
  List<PlayerModel> roster = const [],
  MarketStatus status = MarketStatus.initial,
}) async {
  final bloc = _SeededMarketBloc(
    MarketState(
      allPlayers: catalog,
      draft: MarketDraft(players: roster),
      status: status,
    ),
  );
  addTearDown(bloc.close);
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<MarketBloc>.value(
        value: bloc,
        child: const MarketPlayersPage(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 20));
  return bloc;
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 20,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    if (condition()) return;
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue);
}

void main() {
  testWidgets('ricerca con più parole e accenti dopo il debounce', (
    tester,
  ) async {
    await _showPlayers(
      tester,
      catalog: [
        _player('a', 'André De Luca', prezzo: 15),
        _player('b', 'Andrea Bianchi'),
      ],
    );
    await tester.enterText(find.byType(TextField), 'luca andre');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Andrea Bianchi'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('André De Luca'), findsOneWidget);
    expect(find.text('Andrea Bianchi'), findsNothing);
  });

  testWidgets(
    'mostra una pagina successiva senza perdere gli atleti visibili',
    (tester) async {
      await _showPlayers(
        tester,
        catalog: [
          for (var i = 0; i < 35; i++)
            _player('p$i', 'Atleta $i', prezzo: 50 - i),
        ],
      );
      final avanti = find.text('Mostra altri atleti');
      for (var i = 0; i < 30 && avanti.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -250));
        await tester.pump();
      }
      expect(avanti.hitTestable(), findsOneWidget);
      await tester.tap(avanti);
      await tester.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -180));
        await tester.pump();
      }
      expect(find.text('Atleta 34').hitTestable(), findsOneWidget);
      expect(avanti, findsNothing);
    },
  );

  group('caricamento del listino', () {
    testWidgets('mentre carica mostra lo scheletro, non «nessun giocatore»', (
      tester,
    ) async {
      // «Nessun giocatore disponibile» e' un FATTO, e mentre si sta ancora
      // leggendo non e' ancora vero: su rete lenta chi apriva il foglietto
      // leggeva che la categoria era vuota, e solo dopo vedeva comparire i
      // giocatori.
      await _showPlayers(
        tester,
        catalog: const [],
        status: MarketStatus.loading,
      );

      expect(find.byType(SkeletonList), findsOneWidget);
      expect(
        find.text('Nessun giocatore disponibile in questa categoria.'),
        findsNothing,
      );
    });

    testWidgets('la chrome resta a schermo mentre il listino carica', (
      tester,
    ) async {
      // Ricerca, filtri e contatori non dipendono da quella lettura: toglierli
      // per rimetterli un istante dopo farebbe saltare la pagina.
      await _showPlayers(
        tester,
        catalog: const [],
        status: MarketStatus.loading,
      );

      expect(find.text('Scegli un atleta'), findsOneWidget);
      expect(find.text('Cerca per nome...'), findsOneWidget);
    });

    testWidgets('a lettura conclusa, una categoria vuota lo dice davvero', (
      tester,
    ) async {
      await _showPlayers(tester, catalog: const []);

      expect(
        find.text('Nessun giocatore disponibile in questa categoria.'),
        findsOneWidget,
      );
      expect(find.byType(SkeletonList), findsNothing);
    });
  });

  // Mentre si compone la rosa la media NON va mostrata: la scelta deve
  // reggersi su categoria, genere e prezzo. La media resta visibile nel
  // riepilogo della Rosa e nel listino in consultazione, che sono altre viste.
  testWidgets('componendo la rosa la card non mostra la media', (tester) async {
    final player = _player('media', 'Media Presente', media: 7.4, presenze: 5);

    await _showPlayers(tester, catalog: [player]);

    expect(find.text('Media Presente'), findsOneWidget);
    // Categoria, genere e prezzo stanno in UNA riga di contesto unita dal
    // puntino medio: erano tre `Text` impilati dentro il sottotitolo.
    expect(find.textContaining('10 FP'), findsOneWidget);
    expect(find.textContaining('media'), findsNothing);
    expect(find.textContaining('pres.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('componendo la rosa non compare "media S.V." senza voti', (
    tester,
  ) async {
    final player = _player('no-media', 'Senza Media');

    await _showPlayers(tester, catalog: [player]);

    expect(find.text('Senza Media'), findsOneWidget);
    expect(find.textContaining('media'), findsNothing);
    expect(find.textContaining('S.V.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // La fascia ufficiale si mostra su ogni riga del mercato, nella pastiglia
  // colorata della sua categoria (decisione del titolare, 10/10/2026: prima
  // era un dato tecnico nascosto).
  testWidgets('la card mostra la fascia del giocatore', (tester) async {
    final player = _player('con-fascia', 'Con Fascia', fascia: '1.1');

    await _showPlayers(tester, catalog: [player]);

    expect(find.text('Con Fascia'), findsOneWidget);
    expect(find.text('Fascia 1.1'), findsOneWidget);
    expect(tester.widget<FasciaBadge>(find.byType(FasciaBadge)).fascia, '1.1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('senza fascia nel documento la card non inventa la pastiglia', (
    tester,
  ) async {
    await _showPlayers(tester, catalog: [_player('senza', 'Senza Fascia')]);

    expect(find.text('Senza Fascia'), findsOneWidget);
    expect(find.textContaining('Fascia '), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('giocatore già in rosa espone rimuovi e aggiorna il BLoC', (
    tester,
  ) async {
    final selected = _player(
      'selected',
      'Già in Rosa',
      media: 6.8,
      presenze: 3,
    );
    final bloc = await _showPlayers(
      tester,
      catalog: [selected],
      roster: [selected],
    );

    final remove = find.byTooltip('Rimuovi dal roster');
    expect(remove, findsOneWidget);
    await tester.tap(remove);
    await _pumpUntil(
      tester,
      () =>
          bloc.state.draft.players.isEmpty &&
          find.byTooltip('Rimuovi dal roster').evaluate().isEmpty,
    );

    expect(bloc.state.isDirty, isTrue);
    expect(find.byTooltip('Rimuovi dal roster'), findsNothing);
    expect(find.byIcon(Icons.add_circle_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('crediti nella scelta', () {
    testWidgets('i crediti residui sono la cifra più grande della testata', (
      tester,
    ) async {
      await _showPlayers(tester, catalog: [_player('a', 'Atleta A')]);

      final cifra = find.byKey(const ValueKey('crediti-residui-cifra'));
      expect(cifra, findsOneWidget);
      expect(tester.widget<Text>(cifra).data, '350');
      expect(find.text('FANTAPALLINE RESIDUE'), findsOneWidget);
      expect(find.text('FP su 350'), findsOneWidget);

      // Le altre due quote restano, ma più piccole.
      final dimCrediti = tester.widget<Text>(cifra).style!.fontSize!;
      final dimRosa = tester
          .widget<Text>(find.text('0').first)
          .style!
          .fontSize!;
      expect(dimCrediti, greaterThan(dimRosa));
      expect(tester.takeException(), isNull);
    });

    testWidgets('il prezzo ha la sua pastiglia, barrata se fuori portata', (
      tester,
    ) async {
      final caro = _player('caro', 'Atleta Caro', prezzo: 400);
      final economico = _player('eco', 'Atleta Economico', prezzo: 12);

      await _showPlayers(tester, catalog: [caro, economico]);

      final pastiglie = tester
          .widgetList<PrezzoCrediti>(find.byType(PrezzoCrediti))
          .toList();
      final perPrezzo = {for (final p in pastiglie) p.prezzo: p.stato};
      expect(perPrezzo[400], PrezzoStato.fuoriPortata);
      expect(perPrezzo[12], PrezzoStato.allaPortata);

      final testoCaro = tester.widget<Text>(find.text('400 FP'));
      expect(testoCaro.style!.decoration, TextDecoration.lineThrough);
      expect(find.text('Ti mancano 50 FP per prenderlo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // Stesso schermo della segnalazione del 13/10/2026 (360×640, testo grande):
  // la pagina «Scegli un atleta» ha testate fisse sopra l'elenco come la
  // Mercato, e l'elenco deve restare raggiungibile anche coi filtri aperti.
  group('schermo piccolo e testo grande', () {
    for (final scala in const [1.3, 1.6, 2.0]) {
      for (final filtri in const [false, true]) {
        testWidgets('360×640 a ${scala}x${filtri ? ', filtri aperti' : ''}: '
            'atleta raggiungibile', (tester) async {
          tester.view.physicalSize = const Size(1080, 1920);
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = scala;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final bloc = await _showPlayers(
            tester,
            catalog: [
              for (var i = 0; i < 6; i++)
                _player('p$i', 'Atleta $i', prezzo: 10 + i),
            ],
          );
          if (filtri) {
            await tester.tap(find.byTooltip('Mostra/Nascondi Filtri'));
            await tester.pumpAndSettle();
          }

          final aggiungi = find.byIcon(Icons.add_circle_rounded);
          for (
            var i = 0;
            i < 40 && aggiungi.hitTestable().evaluate().isEmpty;
            i++
          ) {
            await tester.drag(
              find.byType(NestedScrollView),
              const Offset(0, -60),
            );
            await tester.pump();
          }
          await tester.tap(aggiungi.hitTestable().first);
          await _pumpUntil(tester, () => bloc.state.draft.players.isNotEmpty);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
