import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/fyp_rules.dart';
import 'package:fyp/core/services/regole_sentinella.dart';
import 'package:fyp/core/widgets/regole_disallineate_banner.dart';

void main() {
  setUp(() => RegoleSentinella.istanza.reimposta());
  tearDown(() => RegoleSentinella.istanza.reimposta());

  group('FypRules.firma', () {
    test('è quella che il server si aspetta', () {
      // SPECCHIO di `firmaRegole()` in gestfyp/functions/validators.js, dove
      // esiste lo stesso identico assert. Se un vincolo cambia, falliscono
      // entrambi: è il promemoria che i due repo vanno aggiornati e
      // rilasciati INSIEME.
      expect(FypRules.firma, 'b350-r25-c3.7.10.5-t11-s5.6-p5');
    });

    test('descrive tutti i vincoli che l\'app mostra', () {
      // Non è ridondante col test sopra: quello fissa il valore, questo
      // verifica che il valore derivi davvero dalle costanti invece di
      // essere una stringa scritta a mano che nessuno aggiornerebbe.
      expect(FypRules.firma, contains('b${FypRules.maxBudget}'));
      expect(FypRules.firma, contains('r${FypRules.totalRosterSize}'));
      expect(FypRules.firma, contains('t${FypRules.totalTitolari}'));
      expect(FypRules.firma, contains('p${FypRules.maxPanchina}'));
    });
  });

  group('firmaDisallineata', () {
    test('una firma uguale non è un disallineamento', () {
      expect(FypRules.firmaDisallineata(FypRules.firma), isFalse);
    });

    test('una firma diversa lo è', () {
      expect(
        FypRules.firmaDisallineata('b400-r25-c3.7.10.5-t11-s5.6-p5'),
        isTrue,
      );
    });

    test('una firma assente NON è un disallineamento', () {
      // «Non lo so» e «è rotto» sono cose diverse. Un backend precedente a
      // X-03 non manda la firma: trattarlo come guasto accenderebbe l'avviso
      // per tutti, sempre — e un avviso permanente viene ignorato, incluso
      // il giorno in cui è vero.
      for (final v in [null, '', 42, <String>[], false]) {
        expect(
          FypRules.firmaDisallineata(v),
          isFalse,
          reason: 'con ${v.runtimeType} non si deve allarmare',
        );
      }
    });
  });

  group('RegoleSentinella', () {
    test('parte senza allarmi', () {
      expect(RegoleSentinella.istanza.disallineato, isFalse);
      expect(RegoleSentinella.istanza.avviso, isNull);
    });

    test('registra solo le firme divergenti', () {
      final s = RegoleSentinella.istanza;
      s.registra(FypRules.firma);
      expect(s.disallineato, isFalse);

      s.registra('b999-r25-c3.7.10.5-t11-s5.6-p5');
      expect(s.disallineato, isTrue);
      expect(s.firmaServerDivergente.value, 'b999-r25-c3.7.10.5-t11-s5.6-p5');
    });

    test('un salvataggio allineato spegne un allarme precedente', () {
      // Scenario reale: l'utente aggiorna l'app mentre è aperta la sessione.
      // L'avviso deve sparire da solo, senza un riavvio.
      final s = RegoleSentinella.istanza;
      s.registra('b999-r25-c3.7.10.5-t11-s5.6-p5');
      s.registra(FypRules.firma);
      expect(s.disallineato, isFalse);
    });

    test('non notifica quando nulla è cambiato', () {
      // Senza il controllo, ogni salvataggio ricostruirebbe il banner.
      final s = RegoleSentinella.istanza;
      var notifiche = 0;
      void ascolta() => notifiche++;
      s.firmaServerDivergente.addListener(ascolta);
      addTearDown(() => s.firmaServerDivergente.removeListener(ascolta));

      s.registra(FypRules.firma);
      s.registra(FypRules.firma);
      s.registra(null);
      expect(notifiche, 0);
    });
  });

  group('RegoleDisallineateBanner', () {
    testWidgets('non occupa spazio quando tutto combacia', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RegoleDisallineateBanner())),
      );
      expect(find.byType(Material), findsOneWidget); // solo quello dell'app
      expect(find.textContaining('aggiornala'), findsNothing);
    });

    testWidgets('compare quando la firma diverge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RegoleDisallineateBanner())),
      );
      RegoleSentinella.istanza.registra('b999-r25-c3.7.10.5-t11-s5.6-p5');
      await tester.pump();

      expect(find.textContaining('regole di gioco diverse'), findsOneWidget);
    });

    testWidgets('sparisce quando il disallineamento rientra', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RegoleDisallineateBanner())),
      );
      RegoleSentinella.istanza.registra('b999-r25-c3.7.10.5-t11-s5.6-p5');
      await tester.pump();
      RegoleSentinella.istanza.registra(FypRules.firma);
      await tester.pump();

      expect(find.textContaining('regole di gioco diverse'), findsNothing);
    });
  });
}
