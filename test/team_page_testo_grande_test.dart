import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/lineup_service.dart';
import 'package:fyp/features/team/team_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Segnalazione del 13/10/2026 sul Mercato (fyp#138): con il testo grande le
/// testate fisse sopra un `Expanded` lasciavano all'elenco altezza zero. La
/// pagina Squadra ha la stessa forma — selettore Formazione/Rosa, striscia di
/// scadenza o chip di avanzamento, elenco, barra di salvataggio — e qui si
/// verifica su uno schermo da 360×640 che ogni elenco resti raggiungibile.
PlayerModel _p(String id, int cat) => PlayerModel(
  id: id,
  nome: '$id Atleta',
  categoria: cat,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 6.0,
  sesso: 'M',
  dataNascita: DateTime(2000, 1, 1),
  avatarUrl: '',
);

/// Rosa da 25 (3/7/10/5).
final _rosa = [
  for (var i = 0; i < 3; i++) _p('a$i', 1),
  for (var i = 0; i < 7; i++) _p('b$i', 2),
  for (var i = 0; i < 10; i++) _p('c$i', 3),
  for (var i = 0; i < 5; i++) _p('d$i', 4),
];

/// Formazione valida e completa: 5 di 1ª/2ª, 6 di 3ª/4ª, 5 in panchina.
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
        roster: [for (final p in _rosa) p.id],
        rosterCompletato: true,
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lineup implements LineupService {
  _Lineup(this.formazione);

  final FormazioneCorrente? formazione;

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => _rosa;

  @override
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async => formazione;

  @override
  Future<List<PlayerModel>> getPlayersByIds(List<String> ids) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Giornata fra tre giorni: finestra di schieramento aperta, quindi compaiono
/// la striscia di scadenza, la fascia di stato e la barra d'azione.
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
  required double scala,
  FormazioneCorrente? formazione = _formazione,
}) async {
  tester.view.physicalSize = const Size(1080, 1920);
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
          lineupService: _Lineup(formazione),
          giornateStream: Stream.value(_calendarioAperto()),
          statoBetaStream: Stream.value(StatoBeta.assente),
          loadGiornate: () async => const <FantagiornataModel>[],
        ),
      ),
    ),
  );
  await _posa(tester);
}

Future<void> _posa(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Trascina [area] verso l'alto, come il dito, finché [bersaglio] non diventa
/// toccabile. Fallisce se non ci arriva: l'elenco è irraggiungibile.
Future<void> _scorriFino(
  WidgetTester tester,
  Finder bersaglio, {
  required Finder area,
}) async {
  for (var i = 0; i < 100 && bersaglio.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(area.first, const Offset(0, -150));
    await tester.pump();
  }
  expect(
    bersaglio.hitTestable(),
    findsWidgets,
    reason: 'la riga non si raggiunge trascinando',
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final scala in const [1.3, 1.6, 2.0]) {
    group('Squadra su 360×640 a testo ${scala}x', () {
      testWidgets('Rosa: l\'ultimo atleta si raggiunge', (tester) async {
        await _monta(tester, scala: scala);
        await tester.tap(find.byKey(const Key('team-section-roster')));
        await _posa(tester);

        await _scorriFino(
          tester,
          find.text('d4 Atleta'),
          area: find.byType(NestedScrollView),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('Formazione (riepilogo): «Modifica formazione» si tocca '
          'subito e la panchina si raggiunge', (tester) async {
        await _monta(tester, scala: scala);
        expect(find.text('La tua squadra'), findsOneWidget);

        // Il comando sta in testa, sotto la fascia di stato: niente barra
        // fissa in fondo (audit UI, intervento 8).
        expect(find.text('Modifica formazione').hitTestable(), findsOneWidget);

        // L'ultimo cambio del blocco basso, in fondo alla pagina.
        await _scorriFino(
          tester,
          find.text('c5 Atleta'),
          area: find.byType(NestedScrollView),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('Modifica: ogni scheda si scorre fino in fondo e «Salva» '
          'resta toccabile', (tester) async {
        await _monta(tester, scala: scala);
        await tester.tap(find.text('Modifica formazione'));
        await _posa(tester);
        expect(find.text('Modifica la formazione'), findsOneWidget);

        // Scheda Formazione: titolari e cambi per blocco, l'ultimo cambio
        // del blocco basso sta in fondo.
        final area = find.byType(NestedScrollView);
        await _scorriFino(tester, find.text('c5 Atleta'), area: area);

        await tester.tap(find.text('Disponibili'));
        await _posa(tester);
        await _scorriFino(tester, find.text('d4 Atleta'), area: area);

        expect(find.text('Salva formazione').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Composizione: «Aggiungi panchinari» si raggiunge e «Salva» '
          'resta toccabile', (tester) async {
        await _monta(tester, scala: scala, formazione: null);
        // Senza formazione salvata la pagina apre sulla Rosa.
        await tester.tap(find.byKey(const Key('team-section-formation')));
        await _posa(tester);
        await _scorriFino(
          tester,
          find.text('Inserisci la formazione'),
          area: find.byType(NestedScrollView),
        );
        await tester.tap(find.text('Inserisci la formazione').hitTestable());
        await _posa(tester);
        expect(find.text('Componi la squadra'), findsOneWidget);

        await _scorriFino(
          tester,
          find.text('Aggiungi panchinari'),
          area: find.byType(NestedScrollView),
        );
        expect(find.text('Salva formazione').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
