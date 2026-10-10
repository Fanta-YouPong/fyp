import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:fyp/core/constants/legal_urls.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/documenti_service.dart';
import 'package:fyp/core/widgets/legal_links.dart';
import 'package:fyp/core/widgets/support_dialog.dart';
import 'package:fyp/features/profile/documento_page.dart';
import 'package:fyp/features/profile/widgets/modifica_profilo_dialog.dart';

const _utente = UserModel(
  id: 'u1',
  email: 'tester@example.com',
  username: 'marco',
  teamName: 'I Topspinners',
);

Future<FakeFirebaseFirestore> _conDocumenti(Map<String, dynamic> dati) async {
  final db = FakeFirebaseFirestore();
  await db.collection('config').doc('documenti').set(dati);
  return db;
}

/// Un servizio che non risponde: il dialogo di supporto non deve restare vuoto.
class _DocumentiGuasti extends DocumentiService {
  _DocumentiGuasti() : super(firestore: FakeFirebaseFirestore());

  @override
  Future<String> emailSupporto() async =>
      throw StateError('Firestore non risponde');
}

void main() {
  group('DocumentiService', () {
    test('documento pubblicato: testo, versione e data', () async {
      final db = await _conDocumenti({
        'privacy': {
          'titolo': 'Informativa privacy',
          'testo': 'Trattiamo i dati così.',
          'versione': '1.2',
          'aggiornatoAl': DateTime(2026, 7, 1),
        },
      });
      final doc = await DocumentiService(
        firestore: db,
      ).documento(TipoDocumento.privacy);

      expect(doc.pubblicato, isTrue);
      expect(doc.testo, 'Trattiamo i dati così.');
      expect(doc.versione, '1.2');
      expect(doc.aggiornatoAl, DateTime(2026, 7, 1));
    });

    // Il caso che conta: finché il testo legale non esiste, la voce deve
    // saperlo. Un documento assente e uno con testo vuoto sono la stessa cosa
    // per chi legge, e devono comportarsi allo stesso modo.
    test('documento assente o vuoto ⇒ non pubblicato', () async {
      final vuoto = await DocumentiService(
        firestore: await _conDocumenti({
          'termini': {'testo': '   '},
        }),
      ).documento(TipoDocumento.termini);
      expect(vuoto.pubblicato, isFalse);

      final assente = await DocumentiService(
        firestore: await _conDocumenti({}),
      ).documento(TipoDocumento.regolamento);
      expect(assente.pubblicato, isFalse);
      expect(
        assente.titolo,
        'Regolamento',
        reason: 'titolo di ripiego dal tipo',
      );
    });

    test('voce di forma inattesa non fa esplodere la lettura', () async {
      final db = await _conDocumenti({'privacy': 'una stringa, non una mappa'});
      final doc = await DocumentiService(
        firestore: db,
      ).documento(TipoDocumento.privacy);
      expect(doc.pubblicato, isFalse);
    });

    test('email di supporto: presente e assente', () async {
      expect(
        await DocumentiService(
          firestore: await _conDocumenti({'supportEmail': 'aiuto@fyp.it'}),
        ).emailSupporto(),
        'aiuto@fyp.it',
      );
      expect(
        await DocumentiService(
          firestore: await _conDocumenti({}),
        ).emailSupporto(),
        '',
      );
    });
  });

  group('DocumentoPage', () {
    testWidgets('mostra il testo pubblicato', (tester) async {
      final db = await _conDocumenti({
        'regolamento': {'testo': 'Articolo 1: si gioca.', 'versione': '1.0'},
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DocumentoPage(
            tipo: TipoDocumento.regolamento,
            service: DocumentiService(firestore: db),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Il regolamento si apre con la spiegazione interattiva delle fasce;
      // il testo viene subito dopo.
      expect(find.byKey(const Key('fasce-explorer')), findsOneWidget);
      expect(find.textContaining('Versione 1.0'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Articolo 1: si gioca.'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Articolo 1: si gioca.'), findsOneWidget);
    });

    testWidgets('la spiegazione delle fasce sta solo nel regolamento', (
      tester,
    ) async {
      final db = await _conDocumenti({
        'privacy': {'testo': 'Informativa.', 'versione': '1.0'},
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DocumentoPage(
            tipo: TipoDocumento.privacy,
            service: DocumentiService(firestore: db),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Informativa.'), findsOneWidget);
      expect(find.byKey(const Key('fasce-explorer')), findsNothing);
    });

    // Una pagina bianca sembra un guasto: qui deve esserci una frase che
    // spiega che il documento non c'è ancora, non l'assenza di contenuto.
    testWidgets('documento non pubblicato: lo dice invece di restare vuoto', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DocumentoPage(
            tipo: TipoDocumento.privacy,
            service: DocumentiService(firestore: await _conDocumenti({})),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('non è ancora disponibile nell\'app'),
        findsOneWidget,
      );
      // In produzione `config/documenti` è mancato fino alla 2.0.1: la
      // pagina non deve finire su una frase senza via d'uscita.
      final link = tester.widget<ApriSulSito>(find.byType(ApriSulSito));
      expect(link.url, kUrlPrivacy);
    });
  });

  group('Supporto — mai senza un indirizzo', () {
    test('usa quello pubblicato su Firestore, quando c\'è', () async {
      expect(
        await indirizzoSupporto(
          DocumentiService(
            firestore: await _conDocumenti({'supportEmail': ' aiuto@fyp.it '}),
          ),
        ),
        'aiuto@fyp.it',
      );
    });

    test(
      'documento assente: il recapito deciso, non «non pubblicato»',
      () async {
        expect(
          await indirizzoSupporto(
            DocumentiService(firestore: FakeFirebaseFirestore()),
          ),
          kEmailSupporto,
        );
        expect(kEmailSupporto, 'support@fantayoupong.it');
      },
    );

    test('lettura fallita: il recapito deciso', () async {
      expect(await indirizzoSupporto(_DocumentiGuasti()), kEmailSupporto);
    });
  });

  group('Release 2.0.1 — cosa l\'utente vede, e cosa no', () {
    String codice(String path) => File(path)
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
        .replaceAll(RegExp(r'//[^\n]*'), '');

    test('la privacy apre l\'informativa DELL\'APP', () {
      expect(kUrlPrivacy, 'https://fantayoupong.it/privacy/app');
    });

    test('i termini aprono quelli DELL\'APP, non quelli dell\'iscrizione', () {
      // I termini del sito parlano del contributo: l'app non può mostrarli.
      expect(kUrlTermini, 'https://fantayoupong.it/termini/app');
    });

    test('anche la segnalazione non resta senza indirizzo di supporto', () {
      final foglio = codice('lib/core/widgets/report_sheet.dart');
      expect(foglio.contains('indirizzoSupporto('), isTrue);
      expect(foglio.contains('.emailSupporto()'), isFalse);
    });

    test(
      'la versione non apre dati tecnici e il piede non nomina l\'ambiente',
      () {
        final profilo = codice('lib/features/profile/profile_page.dart');
        for (final vietato in [
          'Dettagli tecnici',
          'projectId',
          'gitShaLabel',
          'kFypEnv',
          'FANTAYOUPONG ·',
        ]) {
          expect(profilo.contains(vietato), isFalse, reason: vietato);
        }
      },
    );
  });

  group('ModificaProfiloDialog', () {
    Future<void> apri(WidgetTester tester, FakeFirebaseFirestore db) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => mostraModificaProfilo(
                  context,
                  user: _utente,
                  firestore: db,
                ),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
    }

    ButtonStyleButton salva(WidgetTester tester) =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Salva'));

    // Senza questo, aprire e chiudere il dialog scriverebbe su Firestore un
    // documento identico a quello già presente: una write inutile che nelle
    // rules conta come modifica del profilo.
    testWidgets('Salva è disabilitato se non è cambiato niente', (
      tester,
    ) async {
      await apri(tester, FakeFirebaseFirestore());
      expect(salva(tester).onPressed, isNull);
    });

    testWidgets('Salva è disabilitato con un campo vuoto', (tester) async {
      await apri(tester, FakeFirebaseFirestore());
      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.pump();
      expect(salva(tester).onPressed, isNull);
    });

    testWidgets('scrive entrambi i campi ripuliti', (tester) async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('u1').set({
        'username': 'marco',
        'teamName': 'I Topspinners',
        'email': 'tester@example.com',
      });

      await apri(tester, db);
      await tester.enterText(find.byType(TextField).at(0), '  marco2  ');
      await tester.enterText(find.byType(TextField).at(1), 'Nuovo Nome');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
      await tester.pumpAndSettle();

      final dati = (await db.collection('users').doc('u1').get()).data()!;
      expect(dati['username'], 'marco2');
      expect(dati['teamName'], 'Nuovo Nome');
      // L'email non viene toccata: le rules la rendono immutabile e il dialog
      // non la espone affatto.
      expect(dati['email'], 'tester@example.com');
    });
  });
}
