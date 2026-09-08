// LA SCHERMATA DEI 10 PRONOSTICI (fyp #58, FYP-CONTRACT-TP-001).
//
// Cosa si prova qui: le dieci domande con tipologia e valore visibili, le
// risposte modificabili fino alla deadline, il salvataggio esplicito, lo
// stato «bloccata» dopo la deadline, il DOPPIO TOCCO che non manda due
// chiamate e l'errore del server mostrato invece di sparire.
//
// Il servizio è finto solo per la SCRITTURA: le letture passano da un
// Firestore finto, cioè dallo stesso codice che gira in produzione.

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/pronostici_errors.dart';
import 'package:fyp/core/models/pronostici_models.dart';
import 'package:fyp/core/models/schieramento_window.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/services/pronostici_service.dart';
import 'package:fyp/features/pronostici/pronostici_page.dart';

final _now = DateTime(2026, 12, 3, 10);
const _gid = 'g11';
const _uid = 'u1';

/// Servizio con la SOLA scrittura finta: conta le chiamate e può fallire.
class _ServizioFinto extends PronosticiService {
  _ServizioFinto(FakeFirebaseFirestore db, {this.errore})
    : super(firestore: db);

  final PronosticiException? errore;
  final List<Map<String, String>> chiamate = [];

  @override
  Future<EsitoSalvataggioScheda> salvaScheda({
    required String giornataId,
    required Map<String, String> risposte,
  }) async {
    chiamate.add({...risposte});
    // Un salvataggio reale attraversa la rete: senza un'attesa il doppio
    // tocco non avrebbe modo di sovrapporsi, e la prova non proverebbe nulla.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final e = errore;
    if (e != null) throw e;
    return EsitoSalvataggioScheda(
      versione: 1,
      domandeRisposte: risposte.length,
      totaleDomande: PronosticiRules.numDomande,
    );
  }
}

FantagiornataModel _giornata({TipoGiornata tipo = TipoGiornata.torneo}) =>
    FantagiornataModel(
      id: _gid,
      numero: 11,
      tipo: tipo,
      dataInizio: _now.add(const Duration(days: 1)),
      deadline: _now.add(const Duration(hours: 8)),
    );

FinestraSchieramento _finestra({
  bool aperta = true,
  TipoGiornata tipo = TipoGiornata.torneo,
  DateTime? termine,
}) => FinestraSchieramento(
  aperta: aperta,
  motivo: aperta
      ? MotivoFinestraSchieramento.disponibile
      : MotivoFinestraSchieramento.attesaCalcolo,
  giornataTarget: _giornata(tipo: tipo),
  termine: termine ?? _now.add(const Duration(hours: 8)),
);

/// Scrive la scheda completa 3 + 4 + 3, come farebbe `adminSetDomandeTorneo`.
Future<List<String>> _scriviScheda(
  FakeFirebaseFirestore db, {
  String stato = 'published',
}) async {
  final ids = <String>[];
  var n = 0;
  for (final voce in PronosticiRules.domandePerTier.entries) {
    for (var i = 0; i < voce.value; i++) {
      final qid = 'q${(n++).toString().padLeft(2, '0')}';
      ids.add(qid);
      await db
          .collection('fantagiornate')
          .doc(_gid)
          .collection('domande')
          .doc(qid)
          .set({
            'tier': voce.key.name,
            'points': voce.key.punti,
            'testo': 'Domanda $qid?',
            'opzioni': ['Sì', 'No'],
            'stato': stato,
          });
    }
  }
  return ids;
}

Future<void> _mostra(
  WidgetTester tester, {
  required PronosticiService service,
  FinestraSchieramento? finestra,
  DateTime Function()? now,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: PronosticiPage(
        uid: _uid,
        service: service,
        finestra: finestra ?? _finestra(),
        now: now ?? () => _now,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late FakeFirebaseFirestore db;
  late _ServizioFinto servizio;

  setUp(() {
    db = FakeFirebaseFirestore();
    servizio = _ServizioFinto(db);
  });

  group('la scheda', () {
    testWidgets('mostra le dieci domande con tipologia e valore', (
      tester,
    ) async {
      final ids = await _scriviScheda(db);
      await _mostra(tester, service: servizio);

      for (final qid in ids) {
        expect(
          find.byKey(ValueKey('domanda-$qid')),
          findsOneWidget,
          reason: qid,
        );
      }
      // Tipologia e valore: sono ciò che distingue una domanda da 1 punto da
      // una da 5, e senza il giocatore non sa dove concentrarsi.
      expect(find.textContaining('Standard · 1 punto'), findsNWidgets(3));
      expect(find.textContaining('Intermedio · 3 punti'), findsNWidgets(4));
      expect(find.textContaining('Premium · 5 punti'), findsNWidgets(3));
    });

    testWidgets('dice la base 60, il massimo 90 e il 44 d\'ufficio', (
      tester,
    ) async {
      await _scriviScheda(db);
      await _mostra(tester, service: servizio);
      expect(find.textContaining('60 punti'), findsWidgets);
      expect(find.textContaining('90'), findsWidgets);
      expect(find.textContaining('44 punti d\'ufficio'), findsOneWidget);
    });

    testWidgets('senza domande pubblicate mostra lo stato vuoto', (
      tester,
    ) async {
      await _mostra(tester, service: servizio);
      expect(
        find.text('Le domande non sono ancora pubblicate.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);
    });

    testWidgets('le bozze non si vedono: sono materiale non pubblicato', (
      tester,
    ) async {
      await _scriviScheda(db, stato: 'draft');
      await _mostra(tester, service: servizio);
      expect(
        find.text('Le domande non sono ancora pubblicate.'),
        findsOneWidget,
      );
    });

    testWidgets('la scheda già salvata riempie le risposte', (tester) async {
      final ids = await _scriviScheda(db);
      await db
          .collection('users')
          .doc(_uid)
          .collection('predictions')
          .doc(_gid)
          .set({
            'risposte': {ids.first: 'No'},
            'versione': 1,
            'valida': true,
          });
      await _mostra(tester, service: servizio);
      expect(find.textContaining('1/10'), findsOneWidget);
      // Niente da salvare: la bozza combacia con ciò che è già sul server.
      final bottone = tester.widget<FilledButton>(
        find.byKey(const ValueKey('pronostici-salva')),
      );
      expect(bottone.onPressed, isNull);
    });
  });

  group('modifica delle risposte', () {
    testWidgets('scegliere un\'opzione accende il salvataggio', (tester) async {
      final ids = await _scriviScheda(db);
      await _mostra(tester, service: servizio);

      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('pronostici-salva')),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();

      expect(find.textContaining('1/10'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('pronostici-salva')),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('ritoccare la stessa opzione la ritira (domanda in bianco)', (
      tester,
    ) async {
      final ids = await _scriviScheda(db);
      await _mostra(tester, service: servizio);
      final opzione = find.byKey(ValueKey('opzione-${ids.first}-Sì'));

      await tester.tap(opzione);
      await tester.pumpAndSettle();
      expect(find.textContaining('1/10'), findsOneWidget);

      await tester.tap(opzione);
      await tester.pumpAndSettle();
      expect(find.textContaining('0/10'), findsOneWidget);
    });
  });

  group('salvataggio', () {
    testWidgets('manda al server le risposte scelte', (tester) async {
      final ids = await _scriviScheda(db);
      await _mostra(tester, service: servizio);

      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pronostici-salva')));
      await tester.pumpAndSettle();

      expect(servizio.chiamate, [
        {ids.first: 'Sì'},
      ]);
      expect(find.text('Pronostici salvati.'), findsOneWidget);
    });

    testWidgets('DOPPIO TOCCO: una sola chiamata', (tester) async {
      final ids = await _scriviScheda(db);
      await _mostra(tester, service: servizio);

      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();

      final salva = find.byKey(const ValueKey('pronostici-salva'));
      // Due tocchi ravvicinati, senza lasciare il tempo al bottone di
      // spegnersi: è il caso reale, non uno di laboratorio. Ogni salvataggio
      // aggiunge una VERSIONE lato server, quindi due chiamate non sono
      // «innocue e idempotenti», sono due schede.
      await tester.tap(salva);
      await tester.tap(salva, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(servizio.chiamate, hasLength(1));
    });

    testWidgets('l\'errore del server viene mostrato', (tester) async {
      final ids = await _scriviScheda(db);
      final fallisce = _ServizioFinto(
        db,
        errore: const PronosticiException(
          'Risposta non ammessa.',
          codice: PronosticiErrorCodes.opzioneNonAmmessa,
        ),
      );
      await _mostra(tester, service: fallisce);

      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pronostici-salva')));
      await tester.pumpAndSettle();

      expect(find.text('Risposta non ammessa.'), findsOneWidget);
      // L'errore non è la fine: la scheda resta compilabile per il ritentativo.
      expect(find.byKey(const ValueKey('pronostici-salva')), findsOneWidget);
      expect(find.byKey(const ValueKey('pronostici-bloccati')), findsNothing);
    });

    testWidgets('il rifiuto per deadline blocca la scheda', (tester) async {
      final ids = await _scriviScheda(db);
      final scaduta = _ServizioFinto(
        db,
        errore: const PronosticiException(
          'La scheda è bloccata.',
          codice: PronosticiErrorCodes.deadlineSuperata,
        ),
      );
      await _mostra(tester, service: scaduta);

      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pronostici-salva')));
      await tester.pumpAndSettle();

      // Il server è l'unica autorità sulla deadline: se dice di no, la pagina
      // smette di offrire il salvataggio senza attendere l'orologio locale.
      expect(find.byKey(const ValueKey('pronostici-bloccati')), findsOneWidget);
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);
    });
  });

  group('deadline', () {
    testWidgets('finestra chiusa ⇒ scheda bloccata, nessun salvataggio', (
      tester,
    ) async {
      final ids = await _scriviScheda(db);
      await _mostra(
        tester,
        service: servizio,
        finestra: _finestra(aperta: false),
      );

      expect(find.byKey(const ValueKey('pronostici-bloccati')), findsOneWidget);
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);

      // Le domande restano leggibili — vale l'ultima scheda salvata, e chi
      // l'ha compilata deve poterla rivedere — ma non si tocca più niente.
      await tester.tap(find.byKey(ValueKey('opzione-${ids.first}-Sì')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);
      expect(servizio.chiamate, isEmpty);
    });

    testWidgets('termine già passato ⇒ bloccata anche a finestra «aperta»', (
      tester,
    ) async {
      // La finestra arriva calcolata, ma la pagina può restare a schermo
      // oltre la scadenza: il termine va rivalutato, non creduto una volta.
      await _scriviScheda(db);
      await _mostra(
        tester,
        service: servizio,
        finestra: _finestra(termine: _now.subtract(const Duration(minutes: 1))),
      );
      expect(find.byKey(const ValueKey('pronostici-bloccati')), findsOneWidget);
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);
    });
  });

  group('giornata sbagliata', () {
    testWidgets('giornata di CAMPIONATO: nessuna scheda, si rimanda alla '
        'formazione', (tester) async {
      await _scriviScheda(db);
      await _mostra(
        tester,
        service: servizio,
        finestra: _finestra(tipo: TipoGiornata.campionato),
      );
      expect(
        find.text('Questa giornata si gioca con la formazione.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('pronostici-salva')), findsNothing);
    });

    testWidgets('nessuna giornata a calendario ⇒ stato vuoto', (tester) async {
      await _mostra(
        tester,
        service: servizio,
        finestra: const FinestraSchieramento(
          aperta: false,
          motivo: MotivoFinestraSchieramento.indisponibile,
        ),
      );
      expect(find.text('Nessuna giornata in programma.'), findsOneWidget);
    });
  });
}
