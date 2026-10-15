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

/// Formazione divisa per blocco (opzione B, scelta dal titolare il
/// 14/10/2026): ogni blocco porta i suoi titolari e sotto i SUOI cambi, perché
/// un titolare S.V. lo sostituisce solo il primo panchinaro dello stesso
/// blocco. Su telefono (390) i blocchi sono impilati, da 600 px (800)
/// affiancati; anche col testo al 200% non deve rompersi niente.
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

/// Formazione valida, panchina mista e intrecciata.
const _mista = FormazioneCorrente(
  titolari: ['a0', 'a1', 'a2', 'b0', 'b1', 'c0', 'c1', 'c2', 'c3', 'd0', 'd1'],
  panchina: ['c4', 'b2', 'c5', 'b3', 'd2'],
);

/// Formazione valida, ma tutti i cambi nel blocco basso.
const _soloBasso = FormazioneCorrente(
  titolari: ['a0', 'a1', 'a2', 'b0', 'b1', 'c0', 'c1', 'c2', 'c3', 'd0', 'd1'],
  panchina: ['c4', 'c5', 'c6', 'd2', 'd3'],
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

/// Schermo alto apposta: qui si guarda la disposizione dei blocchi, la
/// raggiungibilità col testo grande è in team_page_testo_grande_test.dart.
Future<void> _monta(
  WidgetTester tester, {
  required double larghezza,
  required double scala,
  FormazioneCorrente formazione = _mista,
}) async {
  tester.view.physicalSize = Size(larghezza * 2, 2400 * scala * 2);
  tester.view.devicePixelRatio = 2;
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

const _alto = Key('blocco-alto');
const _basso = Key('blocco-basso');

/// Impilati: il basso comincia sotto l'alto. Affiancati: stessa riga, il
/// basso a destra.
void _verificaDisposizione(WidgetTester tester, {required bool affiancati}) {
  final alto = tester.getRect(find.byKey(_alto));
  final basso = tester.getRect(find.byKey(_basso));
  if (affiancati) {
    expect(basso.top, alto.top);
    expect(basso.left, greaterThan(alto.right));
  } else {
    expect(basso.top, greaterThan(alto.bottom));
    expect(basso.left, alto.left);
  }
}

/// [testo] compare dentro la sezione del blocco [blocco].
void _dentro(String testo, Key blocco) {
  expect(
    find.descendant(
      of: find.byKey(blocco),
      matching: find.textContaining(testo, findRichText: true),
    ),
    findsWidgets,
    reason: '«$testo» dovrebbe stare nel blocco $blocco',
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final larghezza in const [390.0, 800.0]) {
    final affiancati = larghezza >= 600;
    for (final scala in const [1.0, 2.0]) {
      group('Formazione a ${larghezza.toInt()} px, testo ${scala}x', () {
        testWidgets('riepilogo: ogni cambio sta nel suo blocco, numerato', (
          tester,
        ) async {
          await _monta(tester, larghezza: larghezza, scala: scala);
          expect(find.text('La tua squadra'), findsOneWidget);
          _verificaDisposizione(tester, affiancati: affiancati);

          _dentro('Cambi del blocco alto', _alto);
          _dentro('Cambi del blocco basso', _basso);
          // Panchina salvata c4, b2, c5, b3, d2: alto b2 1º, b3 2º;
          // basso c4 1º, c5 2º, d2 3º.
          _dentro('b2 Atleta', _alto);
          _dentro('b3 Atleta', _alto);
          _dentro('c4 Atleta', _basso);
          _dentro('d2 Atleta', _basso);
          _dentro('2º', _alto);
          _dentro('3º', _basso);
          expect(
            find.descendant(of: find.byKey(_alto), matching: find.text('3º')),
            findsNothing,
          );
          expect(find.byKey(const Key('avviso-cambi-alto')), findsNothing);
          expect(find.byKey(const Key('avviso-cambi-basso')), findsNothing);
          expect(tester.takeException(), isNull);
        });

        testWidgets('riepilogo: cambi tutti nel basso → avviso e '
            'suggerimento nel blocco alto', (tester) async {
          await _monta(
            tester,
            larghezza: larghezza,
            scala: scala,
            formazione: _soloBasso,
          );
          final avviso = find.byKey(const Key('avviso-cambi-alto'));
          expect(
            find.descendant(of: find.byKey(_alto), matching: avviso),
            findsOneWidget,
          );
          expect(find.text('Nessun cambio per il blocco alto'), findsOneWidget);
          expect(
            find.textContaining('Tutti i panchinari sono del blocco basso'),
            findsOneWidget,
          );
          expect(find.byKey(const Key('avviso-cambi-basso')), findsNothing);
          expect(tester.takeException(), isNull);
        });

        testWidgets('modifica: scheda Formazione divisa per blocco, i cambi '
            'si riordinano nel blocco', (tester) async {
          await _monta(tester, larghezza: larghezza, scala: scala);
          await tester.tap(find.text('Modifica formazione'));
          await _posa(tester);
          expect(find.text('Modifica la formazione'), findsOneWidget);
          expect(find.widgetWithText(Tab, 'Formazione'), findsOneWidget);
          expect(find.widgetWithText(Tab, 'Disponibili'), findsOneWidget);
          expect(find.widgetWithText(Tab, 'Panchina'), findsNothing);

          _verificaDisposizione(tester, affiancati: affiancati);
          _dentro('b2 Atleta', _alto);
          _dentro('c4 Atleta', _basso);
          // Una maniglia di riordino per cambio, dentro il suo blocco.
          expect(
            find.descendant(
              of: find.byKey(_alto),
              matching: find.byType(ReorderableDragStartListener),
            ),
            findsNWidgets(2),
          );
          expect(
            find.descendant(
              of: find.byKey(_basso),
              matching: find.byType(ReorderableDragStartListener),
            ),
            findsNWidgets(3),
          );
          expect(tester.takeException(), isNull);
        });
      });
    }
  }
}
