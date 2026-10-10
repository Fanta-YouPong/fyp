import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/bloc/lineup_bloc.dart';
import 'package:fyp/features/team/bloc/lineup_event.dart';
import 'package:fyp/features/team/bloc/lineup_state.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/lineup_service.dart';
import 'package:fyp/features/team/team_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// #126 — integrazione su TeamPage: l'avviso sugli atleti tolti compare
/// all'apertura, una volta sola, solo a calendario noto, e «Completa la
/// formazione» apre l'editor solo se la rosa è pronta.
PlayerModel _p(String id, int cat) => PlayerModel(
  id: id,
  nome: 'ATLETA $id',
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

/// Rosa da 25 (3/7/10/5): l'atleta uscito è già stato sostituito.
final _rosa = [
  for (var i = 0; i < 3; i++) _p('a$i', 1),
  for (var i = 0; i < 7; i++) _p('b$i', 2),
  for (var i = 0; i < 10; i++) _p('c$i', 3),
  for (var i = 0; i < 5; i++) _p('d$i', 4),
];

/// Formazione salvata prima che `fuori` uscisse dalla rosa.
final _formazione = FormazioneCorrente(
  titolari: [
    'a0',
    'a1',
    'a2',
    'b0',
    'b1',
    'c0',
    'c1',
    'c2',
    'c3',
    'd0',
    'fuori',
  ],
  panchina: ['b2', 'b3', 'b4', 'c4', 'c5'],
);

class _User implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthService {
  _Auth({required this.rosaConfermata});

  final bool rosaConfermata;

  @override
  User? get currentUser => _User();

  /// Uno stream che riemette il profilo a OGNI ascoltatore, come quello di
  /// Firestore: la pagina lo riascolta passando dal riepilogo all'editor.
  @override
  Stream<UserModel?> getUserProfile() => Stream.multi(
    (c) => c.add(
      UserModel(
        id: 'u1',
        email: 'u1@example.test',
        username: 'u1',
        roster: [for (final p in _rosa) p.id],
        rosterCompletato: rosaConfermata,
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lineup implements LineupService {
  /// Se valorizzato, la rosa arriva solo quando il test lo decide.
  Completer<void>? cancello;

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async {
    await cancello?.future;
    return _rosa;
  }

  @override
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async => _formazione;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => [
    _p('fuori', 3),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Giornata fra tre giorni: finestra di schieramento aperta.
List<FantagiornataModel> _calendarioAperto() => [
  FantagiornataModel(
    id: 'g8',
    numero: 8,
    stato: StatoGiornata.programmata,
    dataInizio: DateTime.now().add(const Duration(days: 3)),
    dataFine: DateTime.now().add(const Duration(days: 3, hours: 6)),
  ),
];

Future<void> _monta(
  WidgetTester tester, {
  required _Lineup lineup,
  bool rosaConfermata = true,
  Stream<List<FantagiornataModel>>? giornate,
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    AuthServiceScope(
      service: _Auth(rosaConfermata: rosaConfermata),
      child: MaterialApp(
        theme: buildAppTheme(),
        home: TeamPage(
          lineupService: lineup,
          giornateStream: giornate ?? Stream.value(_calendarioAperto()),
          statoBetaStream: Stream.value(StatoBeta.assente),
          loadGiornate: () async => const <FantagiornataModel>[],
        ),
      ),
    ),
  );
}

Future<void> _posa(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final _titoloAvviso = find.text('Formazione aggiornata');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('all\'apertura compare l\'avviso e «Completa la formazione» '
      'apre l\'editor', (tester) async {
    await _monta(tester, lineup: _Lineup());
    await _posa(tester);

    expect(_titoloAvviso, findsOneWidget);
    expect(find.text('ATLETA fuori'), findsOneWidget);
    expect(find.text('La tua squadra'), findsOneWidget);

    await tester.tap(find.text('Completa la formazione'));
    await _posa(tester);

    expect(_titoloAvviso, findsNothing);
    expect(find.text('Modifica la formazione'), findsOneWidget);
  });

  testWidgets('due caricamenti ravvicinati non aprono due avvisi', (
    tester,
  ) async {
    final lineup = _Lineup()..cancello = Completer<void>();
    await _monta(tester, lineup: lineup);
    await _posa(tester); // calendario noto, rosa ancora in arrivo

    // Un secondo caricamento parte appena arriva il primo avviso: i due
    // avvisi cadono nello stesso fotogramma, prima che il «già visto» sia
    // scritto. È la corsa che la guardia della pagina deve chiudere.
    final bloc = BlocProvider.of<LineupBloc>(
      tester.element(find.text('La tua squadra')),
    );
    final avvisi = <LineupActive>[];
    final sub = bloc.stream.listen((s) {
      if (s is LineupActive && s.avvisoRimossi != null) {
        avvisi.add(s);
        if (avvisi.length == 1) bloc.add(const LoadLineup('u1'));
      }
    });
    addTearDown(sub.cancel);
    lineup.cancello!.complete();
    await _posa(tester);

    expect(avvisi, hasLength(2));
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('calendario lento: niente avviso finché la finestra non è '
      'nota, poi l\'avviso giusto', (tester) async {
    final giornate = StreamController<List<FantagiornataModel>>();
    addTearDown(giornate.close);
    await _monta(tester, lineup: _Lineup(), giornate: giornate.stream);
    await _posa(tester);

    expect(_titoloAvviso, findsNothing);

    giornate.add(_calendarioAperto());
    await _posa(tester);

    expect(_titoloAvviso, findsOneWidget);
    expect(find.text('Completa la formazione'), findsOneWidget);
    expect(find.text('Ho capito'), findsNothing);
  });

  testWidgets('rosa non confermata: «Completa la formazione» resta sul '
      'riepilogo', (tester) async {
    await _monta(tester, lineup: _Lineup(), rosaConfermata: false);
    await _posa(tester);

    await tester.tap(find.text('Completa la formazione'));
    await _posa(tester);

    expect(find.text('Modifica la formazione'), findsNothing);
    expect(find.text('La tua squadra'), findsOneWidget);
  });
}
