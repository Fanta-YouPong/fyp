import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/moderation/blocked_users_store.dart';
import 'package:fyp/core/services/documenti_service.dart';
import 'package:fyp/core/widgets/report_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('conferma segnalazione', () {
    for (final azione in ['Chiudi', 'Copia e blocca']) {
      testWidgets(azione, (tester) async {
        String? appunti;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            appunti = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        SharedPreferences.setMockInitialValues({});
        final store = BlockedUsersStore();
        addTearDown(store.dispose);
        final documenti = DocumentiService(firestore: FakeFirebaseFirestore());
        await tester.pumpWidget(
          BlockedUsersScope(
            store: store,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showReportSheet(
                      context,
                      target: const ReportTarget(
                        tipo: ReportTargetType.utente,
                        id: 'u1',
                        nomeVisibile: 'Squadra Rossa',
                      ),
                      documenti: documenti,
                    ),
                    child: const Text('Apri segnalazione'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Apri segnalazione'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nome o squadra offensivi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(azione));
        await tester.pumpAndSettle();
        if (azione == 'Chiudi') {
          expect(appunti, isNull);
          expect(store.bloccato('u1'), isFalse);
          expect(find.text('Segnalazione pronta negli appunti.'), findsNothing);
        } else {
          expect(appunti, contains('Identificativo: u1'));
          expect(store.bloccato('u1'), isTrue);
          expect(
            find.text('Segnalazione pronta negli appunti.'),
            findsOneWidget,
          );
        }
      });
    }
  });

  group('elenco locale degli utenti bloccati', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('parte vuoto e mostra tutto', () async {
      final store = BlockedUsersStore(
        prefs: await SharedPreferences.getInstance(),
      );
      await store.carica();
      expect(store.quanti, 0);
      expect(store.bloccato('u1'), isFalse);
      // Prima del caricamento l'elenco e' vuoto: si mostra tutto. E' il solo
      // comportamento che non nasconde qualcuno per sbaglio.
      expect(BlockedUsersStore().bloccato('u1'), isFalse);
    });

    test('bloccare e sbloccare sopravvivono alla rilettura', () async {
      final prefs = await SharedPreferences.getInstance();
      final store = BlockedUsersStore(prefs: prefs);
      await store.carica();
      await store.blocca('u1');
      expect(store.bloccato('u1'), isTrue);

      final riletto = BlockedUsersStore(prefs: prefs);
      await riletto.carica();
      expect(riletto.bloccato('u1'), isTrue, reason: 'il blocco persiste');

      await riletto.sblocca('u1');
      final terzo = BlockedUsersStore(prefs: prefs);
      await terzo.carica();
      expect(terzo.bloccato('u1'), isFalse, reason: 'lo sblocco persiste');
    });

    test('un uid vuoto non entra nell\'elenco', () async {
      final store = BlockedUsersStore(
        prefs: await SharedPreferences.getInstance(),
      );
      await store.carica();
      await store.blocca('');
      expect(store.quanti, 0);
    });

    test('bloccare due volte non duplica', () async {
      final store = BlockedUsersStore(
        prefs: await SharedPreferences.getInstance(),
      );
      await store.carica();
      await store.blocca('u1');
      await store.blocca('u1');
      expect(store.quanti, 1);
    });
  });

  group('mascheramento', () {
    testWidgets('senza scope non maschera nulla', (t) async {
      late BuildContext ctx;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(nomeMascherato(ctx, 'u1', 'Squadra Rossa'), 'Squadra Rossa');
      expect(urlMascherato(ctx, 'u1', 'http://x/y.png'), 'http://x/y.png');
    });

    testWidgets('con utente bloccato nome e immagine spariscono', (t) async {
      SharedPreferences.setMockInitialValues({});
      final store = BlockedUsersStore(
        prefs: await SharedPreferences.getInstance(),
      );
      await store.carica();
      await store.blocca('u1');

      late BuildContext ctx;
      await t.pumpWidget(
        BlockedUsersScope(
          store: store,
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                ctx = c;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(nomeMascherato(ctx, 'u1', 'Squadra Rossa'), 'Utente bloccato');
      expect(urlMascherato(ctx, 'u1', 'http://x/y.png'), '');
      // Chi non e' bloccato resta intatto: il blocco e' puntuale.
      expect(nomeMascherato(ctx, 'u2', 'Squadra Blu'), 'Squadra Blu');
    });
  });

  group('testo della segnalazione', () {
    test('porta identificativo, motivo e build', () {
      final testo = componiSegnalazione(
        target: const ReportTarget(
          tipo: ReportTargetType.utente,
          id: 'uid-123',
          nomeVisibile: 'Squadra Rossa',
        ),
        motivo: ReportReason.nomeOffensivo,
      );
      // L'identificativo tecnico e' cio' che rende la segnalazione utile a chi
      // la riceve: senza, va cercato il contenuto per nome.
      expect(testo, contains('uid-123'));
      expect(testo, contains('Squadra Rossa'));
      expect(testo, contains('Nome o squadra offensivi'));
      expect(testo, contains('Tipo: utente'));
      expect(testo, contains('Ambiente:'));
      expect(testo, contains('Build:'));
    });

    test('distingue una lega da un utente', () {
      final testo = componiSegnalazione(
        target: const ReportTarget(
          tipo: ReportTargetType.lega,
          id: 'lega-9',
          nomeVisibile: 'Amici del ping pong',
        ),
        motivo: ReportReason.spam,
      );
      expect(testo, contains('Tipo: lega'));
      expect(testo, contains('lega-9'));
    });

    test('i motivi sono un elenco chiuso, senza testo libero', () {
      // Un campo libero sarebbe contenuto generato dagli utenti dentro lo
      // strumento nato per gestirlo.
      expect(ReportReason.values.length, 5);
      for (final r in ReportReason.values) {
        expect(r.etichetta.trim(), isNotEmpty);
      }
    });
  });
}
