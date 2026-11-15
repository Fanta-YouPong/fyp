import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/utils/date_format_it.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/lineup_service.dart';
import 'package:fyp/features/team/team_page.dart';
import 'package:fyp/features/team/widgets/rosa_vuota_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Audit UI del 15/10/2026, intervento 3: a chi non ha ancora atleti la Rosa
/// diceva «Nessun atleta con questi filtri · Azzera i filtri».
class _User implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthService {
  _Auth(this.roster);

  final List<PlayerModel> roster;

  @override
  User? get currentUser => _User();

  @override
  Stream<UserModel?> getUserProfile() => Stream.multi(
    (c) => c.add(
      UserModel(
        id: 'u1',
        email: 'u1@example.test',
        username: 'u1',
        roster: [for (final p in roster) p.id],
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lineup implements LineupService {
  _Lineup(this.roster);

  final List<PlayerModel> roster;

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => roster;

  @override
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async => null;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _scadenza = DateTime.now().add(const Duration(days: 2, hours: 3));

List<FantagiornataModel> _calendario() => [
  FantagiornataModel(
    id: 'g2',
    numero: 2,
    stato: StatoGiornata.programmata,
    dataInizio: _scadenza.add(const Duration(hours: 1)),
    dataFine: _scadenza.add(const Duration(hours: 8)),
    deadline: _scadenza,
  ),
];

Future<void> _monta(
  WidgetTester tester, {
  double scala = 1.0,
  List<PlayerModel> roster = const [],
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 a 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scala;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    AuthServiceScope(
      service: _Auth(roster),
      child: MaterialApp(
        theme: buildAppTheme(),
        home: TeamPage(
          lineupService: _Lineup(roster),
          giornateStream: Stream.value(_calendario()),
          statoBetaStream: Stream.value(StatoBeta.assente),
          loadGiornate: () async => const <FantagiornataModel>[],
        ),
      ),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.tap(find.byKey(const Key('team-section-roster')));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('la composizione arriva dalle regole di gioco', () {
    expect(
      RosaVuotaView.composizione,
      'Hai 350 Fantapalline per 25 atleti: 3 di 1ª categoria, 7 di 2ª, 10 di 3ª '
      'e 5 di 4ª.',
    );
  });

  test('senza giornata in calendario nessuna nota di scadenza', () {
    expect(
      RosaVuotaView.notaScadenza(const FinestraSchieramento(aperta: false)),
      isNull,
    );
  });

  test('la scadenza breve si scrive «sab 17/10 alle 12:00»', () {
    expect(
      formatScadenzaBreveIt(DateTime(2026, 10, 17, 12)),
      'sab 17/10 alle 12:00',
    );
  });

  for (final scala in const [1.0, 2.0]) {
    group('390 px, testo ${scala}x', () {
      testWidgets('rosa vuota: messaggio giusto, niente filtri', (
        tester,
      ) async {
        await _monta(tester, scala: scala);

        expect(find.text('La tua rosa è ancora vuota'), findsOneWidget);
        expect(find.text(RosaVuotaView.composizione), findsOneWidget);
        for (final quota in const ['0/3', '0/7', '0/10', '0/5']) {
          expect(find.text(quota), findsOneWidget);
        }
        expect(
          find.text(
            'Senza rosa completa la giornata 2 '
            '(${formatScadenzaBreveIt(_scadenza)}) non ti dà punti.',
          ),
          findsOneWidget,
        );
        expect(find.text('Nessun atleta con questi filtri.'), findsNothing);
        expect(find.text('Azzera i filtri'), findsNothing);
        expect(find.byKey(const Key('roster-filters')), findsNothing);

        // «Vai al mercato» si raggiunge, anche al 200%.
        final mercato = find.byKey(const Key('rosa-vuota-mercato'));
        await tester.ensureVisible(mercato);
        await tester.pump();
        expect(mercato.hitTestable(), findsOneWidget);
        expect(tester.getRect(mercato).right, lessThanOrEqualTo(390));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('con almeno un atleta tornano filtri ed elenco', (tester) async {
    await _monta(
      tester,
      roster: [
        PlayerModel(
          id: 'a1',
          nome: 'Mario Rossi',
          categoria: 1,
          rank: 1,
          prezzo: 10,
          punteggioMedio: 6,
          sesso: 'M',
          dataNascita: DateTime(2000),
          avatarUrl: '',
        ),
      ],
    );
    expect(find.text('La tua rosa è ancora vuota'), findsNothing);
    expect(find.byKey(const Key('roster-filters')), findsOneWidget);
    expect(find.text('Mario Rossi'), findsOneWidget);
  });
}
