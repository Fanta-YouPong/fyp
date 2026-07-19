import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/market_service.dart';
import 'package:fyp/features/market/bloc/market_bloc.dart';
import 'package:fyp/features/market/bloc/market_state.dart';
import 'package:fyp/features/market/market_players_page.dart';
import 'package:fyp/features/market/models/market_draft.dart';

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
}) => PlayerModel(
  id: id,
  nome: name,
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6,
  sesso: 'F',
  dataNascita: DateTime(2000),
  avatarUrl: '',
  media: media,
  presenzeAVoto: presenze,
);

Future<MarketBloc> _showPlayers(
  WidgetTester tester, {
  required List<PlayerModel> catalog,
  List<PlayerModel> roster = const [],
}) async {
  final bloc = _SeededMarketBloc(
    MarketState(
      allPlayers: catalog,
      draft: MarketDraft(players: roster),
      status: MarketStatus.initial,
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
  testWidgets('card giocatore mostra media viva e presenze a voto', (
    tester,
  ) async {
    final player = _player('media', 'Media Presente', media: 7.4, presenze: 5);

    await _showPlayers(tester, catalog: [player]);

    expect(find.text('Media Presente'), findsOneWidget);
    expect(find.text('media 7.4 · 5 pres.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('card giocatore senza voti mostra media assente', (tester) async {
    final player = _player('no-media', 'Senza Media');

    await _showPlayers(tester, catalog: [player]);

    expect(find.text('Senza Media'), findsOneWidget);
    expect(find.text('media S.V.'), findsOneWidget);
    expect(find.textContaining('pres.'), findsNothing);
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
}
