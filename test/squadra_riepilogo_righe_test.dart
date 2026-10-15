import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/player_avatar_circle.dart';
import 'package:fyp/core/widgets/player_row_card.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/lineup_service.dart';
import 'package:fyp/features/team/team_page.dart';
import 'package:fyp/features/team/widgets/lineup_summary_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Audit UI del 15/10/2026, interventi 8 e 10, sulla pagina Squadra:
/// righe a tutta larghezza col nome intero, voto con l'etichetta della sua
/// giornata, fascia di stato su una riga col testo grande, niente barra
/// «nessuna modifica da salvare», iniziali dell'avatar su una riga.
PlayerModel _p(String id, int cat, String nome) => PlayerModel(
  id: id,
  nome: nome,
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
  fascia: '$cat.1',
);

const _lungo = 'NACCA MARIOSIMONE Luca Giovanni';

final _rosa = [
  for (var i = 0; i < 3; i++) _p('a$i', 1, 'Primo $i'),
  _p('b0', 2, _lungo),
  for (var i = 1; i < 7; i++) _p('b$i', 2, 'Secondo $i'),
  for (var i = 0; i < 10; i++) _p('c$i', 3, 'Terzo $i'),
  for (var i = 0; i < 5; i++) _p('d$i', 4, 'Quarto $i'),
];

const _formazione = FormazioneCorrente(
  titolari: ['a0', 'a1', 'a2', 'b0', 'b1', 'c0', 'c1', 'c2', 'c3', 'd0', 'd1'],
  panchina: ['b2', 'b3', 'b4', 'c4', 'c5'],
);

class _User implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthService {
  @override
  User? get currentUser => _User();

  @override
  Stream<UserModel?> getUserProfile() => Stream.multi(
    (c) => c.add(
      UserModel(
        id: 'u1',
        email: 'u1@example.test',
        username: 'u1',
        teamName: 'Smash Club',
        roster: [for (final p in _rosa) p.id],
        rosterCompletato: true,
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lineup implements LineupService {
  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => _rosa;

  @override
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async => _formazione;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<FantagiornataModel> _calendario() => [
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.programmata,
    dataInizio: DateTime.now().add(const Duration(days: 3)),
    dataFine: DateTime.now().add(const Duration(days: 3, hours: 6)),
  ),
];

Future<void> _monta(
  WidgetTester tester, {
  double scala = 1.0,
  bool conVoti = true,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 a 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    AuthServiceScope(
      service: _Auth(),
      child: MaterialApp(
        theme: buildAppTheme(),
        home: TeamPage(
          lineupService: _Lineup(),
          giornateStream: Stream.value(_calendario()),
          statoBetaStream: Stream.value(StatoBeta.assente),
          loadGiornate: () async => conVoti
              ? [
                  FantagiornataModel(
                    id: 'g1',
                    numero: 1,
                    stato: StatoGiornata.calcolata,
                    dataInizio: DateTime(2026, 10, 10),
                  ),
                ]
              : const <FantagiornataModel>[],
          loadVoti: (gid, ids) async => {
            for (final id in ids) id: id == 'b0' ? 10.0 : 6.0,
          },
        ),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final scala in const [1.0, 2.0]) {
    group('riepilogo a 390 px, testo ${scala}x', () {
      testWidgets('righe con il nome intero, niente griglia', (tester) async {
        await _monta(tester, scala: scala);
        final nome = find.text(_lungo);
        expect(nome, findsOneWidget);
        final testo = tester.widget<Text>(nome);
        expect(testo.maxLines, isNull);
        expect(testo.overflow, isNot(TextOverflow.ellipsis));
        // A tutta larghezza: la riga occupa la colonna, non un terzo.
        final riga = tester.getRect(
          find.ancestor(of: nome, matching: find.byType(PlayerRowCard)),
        );
        expect(riga.width, greaterThan(300));
        expect(tester.takeException(), isNull);
      });

      testWidgets('il voto porta l\'etichetta della sua giornata', (
        tester,
      ) async {
        await _monta(tester, scala: scala);
        final riga = find.ancestor(
          of: find.text(_lungo),
          matching: find.byType(PlayerRowCard),
        );
        expect(
          find.descendant(of: riga, matching: find.text('G1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: riga, matching: find.text('10,0')),
          findsOneWidget,
        );
        expect(find.byType(VotoDiGiornata), findsWidgets);
      });

      testWidgets('niente barra «nessuna modifica da salvare»', (tester) async {
        await _monta(tester, scala: scala);
        expect(find.textContaining('nessuna modifica'), findsNothing);
        expect(find.text('Modifica formazione').hitTestable(), findsOneWidget);
      });

      testWidgets('le iniziali dell\'avatar in testata stanno su una riga', (
        tester,
      ) async {
        await _monta(tester, scala: scala);
        final cerchio = find.byType(PlayerAvatarCircle).first;
        final iniziali = find.descendant(
          of: cerchio,
          matching: find.byType(Text),
        );
        final t = tester.widget<Text>(iniziali);
        expect(t.maxLines, 1);
        expect(t.softWrap, isFalse);
        final dentro = tester.getRect(iniziali);
        final fuori = tester.getRect(cerchio);
        expect(dentro.height, lessThanOrEqualTo(fuori.height));
        expect(dentro.width, lessThanOrEqualTo(fuori.width));
      });
    });
  }

  testWidgets('senza giornate calcolate nessun voto né etichetta', (
    tester,
  ) async {
    await _monta(tester, conVoti: false);
    expect(find.byType(VotoDiGiornata), findsNothing);
    expect(find.text(_lungo), findsOneWidget);
  });

  testWidgets('al 100% la fascia di stato resta completa', (tester) async {
    await _monta(tester);
    expect(find.byKey(const Key('fascia-stato-breve')), findsNothing);
    expect(find.text('Formazione valida · si blocca tra'), findsOneWidget);
  });

  testWidgets('al 200% la fascia di stato sta su una riga e si apre', (
    tester,
  ) async {
    await _monta(tester, scala: 2.0);
    final breve = find.byKey(const Key('fascia-stato-breve'));
    expect(tester.widget<Text>(breve).data, 'Valida');
    // Una riga: alta quanto la cifra del conto alla rovescia, non mezzo
    // schermo.
    final fascia = tester.getRect(find.byKey(const Key('fascia-stato')));
    expect(fascia.height, lessThan(90));
    expect(find.byKey(const Key('fascia-stato-conto')), findsOneWidget);

    await tester.tap(breve);
    await tester.pump();
    expect(breve, findsNothing);
    expect(find.text('Formazione valida · si blocca tra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
