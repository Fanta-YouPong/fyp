import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/models/stato_beta.dart';
import 'package:fyp/core/widgets/finestra_builder.dart';

/// Controlli beta lato client: lettura della proiezione pubblica e reazione
/// in tempo reale. La logica AUTOMATICA è testata in
/// `schieramento_window_test.dart`: qui si verifica solo cosa cambia quando
/// un amministratore interviene.

final _now = DateTime(2026, 7, 20, 15);
final _dopo = DateTime(2026, 7, 20, 16);
final _prima = DateTime(2026, 7, 20, 14);

FantagiornataModel _g({
  String id = 'g1',
  StatoGiornata stato = StatoGiornata.programmata,
  DateTime? inizio,
  DateTime? deadline,
}) => FantagiornataModel(
  id: id,
  numero: 1,
  stato: stato,
  dataInizio: inizio ?? _dopo,
  deadline: deadline ?? _dopo,
);

Map<String, dynamic> _doc({
  String lineupMode = 'automatic',
  String marketMode = 'automatic',
  String reason = 'AUTOMATIC_STATE',
  String? target = 'g1',
  int schema = 1,
}) => {
  'schemaVersion': schema,
  'marketMode': marketMode,
  'lineupMode': lineupMode,
  'marketEffectiveOpen': true,
  'lineupEffectiveOpen': lineupMode != 'forcedClosed',
  'targetGiornataId': target,
  'reasonCode': reason,
};

void main() {
  group('StatoBeta — lettura della proiezione', () {
    test('documento assente: nessun override, stato sicuro', () {
      expect(StatoBeta.assente.disponibile, isFalse);
      expect(StatoBeta.assente.lineupMode, BetaMode.automatic);
    });

    test('documento valido: campi letti', () {
      final s = StatoBeta.fromMap(
        _doc(lineupMode: 'forcedClosed', reason: 'MANUAL_LINEUP_CLOSED'),
      );
      expect(s.disponibile, isTrue);
      expect(s.lineupMode, BetaMode.forcedClosed);
      expect(s.reason, BetaReason.manualLineupClosed);
      expect(s.targetGiornataId, 'g1');
    });

    test('schema più recente del client: ignorato', () {
      // Interpretare campi che potrebbero aver cambiato significato sarebbe
      // peggio che comportarsi come se non ci fosse override.
      final s = StatoBeta.fromMap(_doc(schema: 99));
      expect(s.disponibile, isFalse);
    });

    test('documento malformato: non lancia, ripiega su assente', () {
      expect(
        StatoBeta.fromMap({'lineupMode': 42}).lineupMode,
        BetaMode.automatic,
      );
      expect(StatoBeta.fromMap(const {}).disponibile, isTrue);
      expect(StatoBeta.fromMap(const {}).reason, BetaReason.sconosciuto);
    });

    test('modalità e codice sconosciuti: fallback prevedibile', () {
      final s = StatoBeta.fromMap(
        _doc(lineupMode: 'qualcosaDiNuovo', reason: 'BOH'),
      );
      expect(s.lineupMode, BetaMode.automatic);
      expect(s.reason, BetaReason.sconosciuto);
      expect(s.reason.messaggio, isEmpty);
    });

    test('override scaduto: il client smette di mostrarlo', () {
      final s = StatoBeta.fromMap({
        ..._doc(lineupMode: 'forcedClosed'),
        'expiresAt': _prima.millisecondsSinceEpoch,
      });
      expect(s.scaduto(_now), isTrue);
    });

    test('i codici hanno un messaggio per l\'utente', () {
      expect(
        BetaReason.waitingForCalculation.messaggio,
        contains('punteggi sono in calcolo'),
      );
      expect(
        BetaReason.noAvailableMatchday.messaggio,
        contains('giornata in calendario'),
      );
      expect(
        BetaReason.manualLineupClosed.messaggio,
        contains('organizzazione'),
      );
      // Il testo vive nel client: cambiarlo non richiede un deploy delle
      // Functions.
      expect(BetaReason.automaticState.messaggio, isEmpty);
    });

    test('la proiezione non porta dati dell\'amministratore', () {
      // Se un giorno il backend li aggiungesse per errore, il modello non
      // li espone comunque: non ha campi dove metterli.
      final s = StatoBeta.fromMap({
        ..._doc(),
        'adminEmail': 'admin@test.it',
        'adminUid': 'abc',
        'reason': 'motivazione interna',
      });
      expect(
        s.props.map((e) => e.toString()).join(),
        isNot(contains('admin@test.it')),
      );
      expect(s.props.map((e) => e.toString()).join(), isNot(contains('abc')));
    });
  });

  group('finestraSchieramento — override', () {
    test('forcedOpen apre una giornata scaduta', () {
      final scaduta = _g(inizio: _prima, deadline: _prima);
      expect(finestraSchieramento([scaduta], _now).aperta, isFalse);
      final f = finestraSchieramento(
        [scaduta],
        _now,
        mode: BetaMode.forcedOpen,
        giornataForzataId: 'g1',
      );
      expect(f.aperta, isTrue);
      expect(f.motivo, MotivoFinestraSchieramento.apertaDaAdmin);
    });

    test('forcedOpen NON apre una giornata calcolata', () {
      final calcolata = _g(stato: StatoGiornata.calcolata);
      final f = finestraSchieramento(
        [calcolata],
        _now,
        mode: BetaMode.forcedOpen,
        giornataForzataId: 'g1',
      );
      expect(f.aperta, isFalse, reason: 'falserebbe risultati già pubblicati');
      expect(f.motivo, isNot(MotivoFinestraSchieramento.apertaDaAdmin));
    });

    test('forcedClosed chiude e dice quale giornata', () {
      final f = finestraSchieramento([_g()], _now, mode: BetaMode.forcedClosed);
      expect(f.aperta, isFalse);
      expect(f.motivo, MotivoFinestraSchieramento.chiusaDaAdmin);
      expect(f.giornataTarget?.id, 'g1');
      expect(f.messaggio, contains('organizzazione'));
    });
  });

  group('FinestraBuilder — reazione in tempo reale', () {
    Future<void> monta(
      WidgetTester tester,
      StreamController<StatoBeta> beta,
      StreamController<List<FantagiornataModel>> cal,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FinestraBuilder(
            giornateStream: cal.stream,
            statoBetaStream: beta.stream,
            now: () => _now,
            builder: (context, f) =>
                Text(f.aperta ? 'APERTA' : 'CHIUSA:${f.motivo.name}'),
          ),
        ),
      );
      cal.add([_g()]);
      beta.add(StatoBeta.assente);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('da automatico a forcedClosed senza riavviare', (tester) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await monta(tester, beta, cal);
      expect(find.text('APERTA'), findsOneWidget);

      // L'admin chiude mentre la pagina e' a schermo.
      beta.add(StatoBeta.fromMap(_doc(lineupMode: 'forcedClosed')));
      await tester.pump();
      await tester.pump();

      expect(find.text('CHIUSA:chiusaDaAdmin'), findsOneWidget);
    });

    testWidgets('ritorno all\'automatico riapre', (tester) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await monta(tester, beta, cal);
      beta.add(StatoBeta.fromMap(_doc(lineupMode: 'forcedClosed')));
      await tester.pump();
      await tester.pump();
      expect(find.text('APERTA'), findsNothing);

      beta.add(StatoBeta.fromMap(_doc()));
      await tester.pump();
      await tester.pump();
      expect(find.text('APERTA'), findsOneWidget);
    });

    testWidgets('forcedOpen apre una giornata scaduta in tempo reale', (
      tester,
    ) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await tester.pumpWidget(
        MaterialApp(
          home: FinestraBuilder(
            giornateStream: cal.stream,
            statoBetaStream: beta.stream,
            now: () => _now,
            builder: (context, f) =>
                Text(f.aperta ? 'APERTA' : 'CHIUSA:${f.motivo.name}'),
          ),
        ),
      );
      cal.add([_g(inizio: _prima, deadline: _prima)]);
      beta.add(StatoBeta.assente);
      await tester.pump();
      await tester.pump();
      expect(find.text('CHIUSA:attesaCalcolo'), findsOneWidget);

      beta.add(StatoBeta.fromMap(_doc(lineupMode: 'forcedOpen')));
      await tester.pump();
      await tester.pump();
      expect(find.text('APERTA'), findsOneWidget);
    });

    testWidgets('proiezione assente: si usa la regola automatica', (
      tester,
    ) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await monta(tester, beta, cal);
      // Nessun documento: la finestra resta quella automatica, e il server
      // resta comunque l'ultima parola sui salvataggi.
      expect(find.text('APERTA'), findsOneWidget);
    });

    testWidgets('errore sullo stream beta: non rompe la pagina', (
      tester,
    ) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await monta(tester, beta, cal);
      beta.addError(Exception('permission-denied'));
      await tester.pump();
      await tester.pump();

      expect(find.text('APERTA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('override scaduto: ignorato dal client', (tester) async {
      final beta = StreamController<StatoBeta>();
      final cal = StreamController<List<FantagiornataModel>>();
      addTearDown(beta.close);
      addTearDown(cal.close);

      await monta(tester, beta, cal);
      beta.add(
        StatoBeta.fromMap({
          ..._doc(lineupMode: 'forcedClosed'),
          'expiresAt': _prima.millisecondsSinceEpoch,
        }),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text('APERTA'),
        findsOneWidget,
        reason: 'un vincolo già finito non va mostrato',
      );
    });
  });
}
