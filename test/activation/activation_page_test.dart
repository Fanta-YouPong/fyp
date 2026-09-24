import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/legal_urls.dart';
import 'package:fyp/core/models/activation_errors.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/core/widgets/legal_links.dart';
import 'package:fyp/features/activation/activation_page.dart';
import 'package:fyp/features/activation/foto_profilo.dart';
import 'package:fyp/features/activation/paid_activation_service.dart';

/// Caricatore finto della foto: registra i byte ricevuti e l'ordine
/// rispetto all'attivazione.
class _FakeUploader implements ProfileImageUploader {
  _FakeUploader(this.diario);

  final List<String> diario;
  final List<Uint8List> caricate = [];
  Object? errore;

  @override
  Future<void> updateProfileImage(Uint8List imageBytes) async {
    diario.add('foto');
    caricate.add(imageBytes);
    if (errore != null) throw errore!;
  }
}

/// Servizio finto: registra COSA è stato chiesto, così le prove possono
/// verificare non solo la schermata ma anche il payload che ne esce.
class _FakeAttivazione implements PaidActivationApi {
  _FakeAttivazione({this.esitoSonda});

  EsitoAttivazione? esitoSonda;

  /// Gli errori si impostano con la cascata dopo la costruzione: metterli
  /// anche nel costruttore lascerebbe un parametro che nessuno usa.
  Object? erroreSonda;

  /// Se valorizzato, la sonda resta appesa finché il test non lo completa:
  /// è l'unico modo deterministico di osservare lo stato di caricamento.
  Completer<void>? cancelloSonda;
  EsitoAttivazione? esitoAttiva;
  Object? erroreAttiva;

  int sonde = 0;
  int attivazioni = 0;
  final List<Map<String, dynamic>> payloadInviati = [];

  /// Diario condiviso con il caricatore della foto, per l'ordine.
  final List<String> diario = [];

  @override
  Future<EsitoAttivazione> sonda() async {
    sonde++;
    payloadInviati.add(const ArgomentiAttivazione.sonda().payload);
    if (cancelloSonda != null) await cancelloSonda!.future;
    if (erroreSonda != null) throw erroreSonda!;
    return esitoSonda ?? _esito('needs_profile');
  }

  @override
  Future<EsitoAttivazione> attiva({
    required String username,
    required String teamName,
  }) async {
    attivazioni++;
    diario.add('attiva');
    payloadInviati.add(
      ArgomentiAttivazione.conNomi(
        username: username,
        teamName: teamName,
      ).payload,
    );
    if (erroreAttiva != null) throw erroreAttiva!;
    return esitoAttiva ?? _esito('activated');
  }
}

EsitoAttivazione _esito(String status, {bool needsOnboarding = true}) =>
    EsitoAttivazione.fromMap({
      'status': status,
      'season': '2026-27',
      'needsOnboarding': needsOnboarding,
    });

/// Monta la pagina sotto un [AuthScope] vero: la rilettura del profilo passa
/// da lì, ed è la parte che non si può falsificare senza perdere il senso
/// della prova.
Future<AuthNotifier> _monta(
  WidgetTester tester,
  _FakeAttivazione fake, {
  ProfileStateReader? profilo,
  ProfileImageUploader? uploader,
  FotoPicker? fotoPicker,
  ApriIndirizzo? apri,
}) async {
  final notifier = AuthNotifier(
    uidStream: Stream.value('utente-1'),
    readProfileState: profilo ?? (_) async => StatoProfilo.assente,
    readAdminClaim: ({required forza}) async => false,
  );
  await tester.pumpWidget(
    AuthScope(
      notifier: notifier,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ActivationPage(
          service: fake,
          uploader: uploader,
          fotoPicker: fotoPicker,
          apri: apri ?? (_) async => true,
        ),
      ),
    ),
  );
  return notifier;
}

/// Avanza il tempo del test a passi finiti.
///
/// `pumpAndSettle` qui NON si può usare: la pagina mostra un
/// [CircularProgressIndicator] durante la sonda, l'invio e la rilettura, e
/// quell'animazione non finisce mai — `pumpAndSettle` aspetterebbe per sempre
/// uno stato di quiete che non arriva. Con l'esito riuscito, poi, la pagina
/// RESTA sullo spinner di proposito: è la guardia del router a portare
/// altrove, e in questa prova il router non c'è.
Future<void> _avanza(WidgetTester tester, {int passi = 16}) async {
  for (var i = 0; i < passi; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Tocca un testo dopo averlo portato in vista: con la foto in cima, il
/// pulsante del modulo sta sotto il bordo della superficie di prova, e un
/// tocco fuori schermo non arriva a nessuno.
Future<void> _tocca(WidgetTester tester, String testo) async {
  await tester.ensureVisible(find.text(testo));
  await tester.tap(find.text(testo));
}

void main() {
  group('sonda iniziale', () {
    testWidgets('mostra un caricamento mentre chiede al server', (
      tester,
    ) async {
      // La sonda resta appesa al cancello: senza, si risolverebbe prima del
      // primo fotogramma e lo stato di caricamento non sarebbe osservabile.
      final cancello = Completer<void>();
      final fake = _FakeAttivazione()..cancelloSonda = cancello;
      final n = await _monta(tester, fake);

      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Un istante'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsNothing);

      cancello.complete();
      await _avanza(tester);

      // Il caricamento ha lasciato il posto al modulo.
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsOneWidget);
      n.dispose();
    });

    testWidgets('la sonda parte una sola volta e con payload VUOTO', (
      tester,
    ) async {
      final fake = _FakeAttivazione();
      final n = await _monta(tester, fake);
      await _avanza(tester);

      expect(fake.sonde, 1);
      expect(fake.payloadInviati.first, isEmpty);
      expect(fake.attivazioni, 0, reason: 'la sonda non attiva niente');
      n.dispose();
    });
  });

  group('needs_profile — il modulo dei nomi', () {
    testWidgets('chiede nome allenatore e nome squadra', (tester) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(tester, fake);
      await _avanza(tester);

      expect(find.text('Iscrizione confermata'), findsOneWidget);
      expect(find.text('Foto profilo (facoltativa)'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Nome squadra'), findsOneWidget);
      n.dispose();
    });

    testWidgets('i campi vuoti non chiamano il server', (tester) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(tester, fake);
      await _avanza(tester);

      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(fake.attivazioni, 0);
      expect(find.text('Compila tutti i campi obbligatori.'), findsOneWidget);
      n.dispose();
    });

    testWidgets('invia SOLO username e teamName, niente altro', (tester) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(tester, fake);
      await _avanza(tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        '  Gabriele  ',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette Volanti',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(fake.attivazioni, 1);
      final payload = fake.payloadInviati.last;
      expect(payload.keys.toSet(), {'username', 'teamName'});
      expect(payload['username'], 'Gabriele', reason: 'trim applicato');
      for (final vietato in [
        'email',
        'claimId',
        'orderRef',
        'season',
        'firebaseUid',
        'entitlement',
      ]) {
        expect(payload.containsKey(vietato), isFalse, reason: vietato);
      }
      n.dispose();
    });
  });

  group('attivazione riuscita — convergenza sullo stato autorevole', () {
    testWidgets('activated: rilegge il profilo invece di navigare da sé', (
      tester,
    ) async {
      var letture = 0;
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(
        tester,
        fake,
        // Prima assente (siamo su /attivazione), poi presente: è la scrittura
        // della callable che diventa visibile.
        profilo: (_) async {
          letture++;
          return letture <= 1
              ? StatoProfilo.assente
              : StatoProfilo.daOnboarding;
        },
      );
      await _avanza(tester);
      expect(n.profiloAssente, isTrue);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        'Gabriele',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      // Lo stato autorevole è cambiato: la guardia (fuori da questa prova)
      // porterà a /onboarding. La pagina non ha navigato da sola.
      expect(n.profiloAssente, isFalse);
      expect(n.needsOnboarding, isTrue);
      n.dispose();
    });

    testWidgets('already_active dalla sonda converge allo stesso modo', (
      tester,
    ) async {
      var letture = 0;
      final fake = _FakeAttivazione(esitoSonda: _esito('already_active'));
      final n = await _monta(
        tester,
        fake,
        profilo: (_) async {
          letture++;
          return letture <= 1 ? StatoProfilo.assente : StatoProfilo.pronto;
        },
      );
      await _avanza(tester);

      expect(fake.attivazioni, 0, reason: 'non serve inviare nomi');
      expect(n.profiloAssente, isFalse);
      expect(n.needsOnboarding, isFalse);
      n.dispose();
    });

    testWidgets(
      'se il profilo non compare offre una ricarica MANUALE, non un ciclo',
      (tester) async {
        final fake = _FakeAttivazione(esitoSonda: _esito('already_active'));
        final n = await _monta(
          tester,
          fake,
          profilo: (_) async => StatoProfilo.assente,
        );
        await _avanza(tester);

        expect(find.text('Attivazione registrata'), findsOneWidget);
        expect(find.text('Ricarica'), findsOneWidget);
        // Il punto: si è fermata. Nessun riprova automatico senza fine.
        expect(fake.sonde, 1);
        n.dispose();
      },
    );
  });

  group('la foto profilo — facoltativa, e DOPO il profilo', () {
    // Un PNG 1x1 vero: l'anteprima usa `MemoryImage`, e tre byte a caso
    // farebbero fallire la decodifica con un'eccezione asincrona che il
    // tester attribuisce alla prova in corso.
    final foto = Uint8List.fromList([
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
      0x00,
      0x00,
      0x00,
      0x0d,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1f,
      0x15,
      0xc4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0d,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9c,
      0x63,
      0x60,
      0x60,
      0x60,
      0xf8,
      0x0f,
      0x00,
      0x01,
      0x04,
      0x01,
      0x00,
      0x5f,
      0xe5,
      0xc3,
      0x4b,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4e,
      0x44,
      0xae,
      0x42,
      0x60,
      0x82,
    ]);

    testWidgets('senza foto l\'attivazione non tocca il caricatore', (
      tester,
    ) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final uploader = _FakeUploader(fake.diario);
      final n = await _monta(tester, fake, uploader: uploader);
      await _avanza(tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        'Gabriele',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(fake.attivazioni, 1);
      expect(uploader.caricate, isEmpty);
      n.dispose();
    });

    testWidgets('con la foto: attivazione PRIMA, poi il caricamento', (
      tester,
    ) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final uploader = _FakeUploader(fake.diario);
      final n = await _monta(
        tester,
        fake,
        uploader: uploader,
        fotoPicker: (_) async => foto,
      );
      await _avanza(tester);

      await tester.tap(
        find.bySemanticsLabel('Aggiungi foto profilo (facoltativa)'),
      );
      await _avanza(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        'Gabriele',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(uploader.caricate, [foto]);
      // `users/{uid}` deve esistere quando si scrive `profileImageUrl`: la
      // foto non viaggia nella callable e non la precede.
      expect(fake.diario, ['attiva', 'foto']);
      expect(
        fake.payloadInviati.last.keys.toSet(),
        {'username', 'teamName'},
        reason: 'la foto NON entra nel payload della callable',
      );
      n.dispose();
    });

    testWidgets('una foto che non si carica non blocca l\'attivazione', (
      tester,
    ) async {
      var letture = 0;
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final uploader = _FakeUploader(fake.diario)
        ..errore = StateError('storage giu\u2019');
      final n = await _monta(
        tester,
        fake,
        uploader: uploader,
        fotoPicker: (_) async => foto,
        profilo: (_) async {
          letture++;
          return letture <= 1
              ? StatoProfilo.assente
              : StatoProfilo.daOnboarding;
        },
      );
      await _avanza(tester);

      await tester.tap(
        find.bySemanticsLabel('Aggiungi foto profilo (facoltativa)'),
      );
      await _avanza(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        'Gabriele',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(uploader.caricate, [foto]);
      expect(
        n.profiloAssente,
        isFalse,
        reason: 'l\'attivazione e\u2019 riuscita',
      );
      expect(find.textContaining('Foto non caricata'), findsOneWidget);
      n.dispose();
    });

    testWidgets('annullare la scelta lascia tutto com\u2019era', (
      tester,
    ) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final uploader = _FakeUploader(fake.diario);
      final n = await _monta(
        tester,
        fake,
        uploader: uploader,
        fotoPicker: (_) async => null,
      );
      await _avanza(tester);
      await tester.tap(
        find.bySemanticsLabel('Aggiungi foto profilo (facoltativa)'),
      );
      await _avanza(tester);
      expect(find.byIcon(Icons.add_a_photo_rounded), findsOneWidget);
      n.dispose();
    });
  });

  group('NAME_INVALID — si corregge, non si ricomincia', () {
    testWidgets('torna al modulo con i valori ancora scritti', (tester) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'))
        ..erroreAttiva = const ActivationException(
          'Nome allenatore e nome squadra devono avere da 1 a 40 caratteri.',
          codice: ActivationErrorCodes.nameInvalid,
        );
      final n = await _monta(tester, fake);
      await _avanza(tester);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nome allenatore'),
        'un nome lunghissimo oltre ogni limite ragionevole davvero',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome squadra'),
        'Racchette',
      );
      await _tocca(tester, 'Attiva il mio account');
      await _avanza(tester);

      expect(find.text('Attiva il mio account'), findsOneWidget);
      expect(find.textContaining('da 1 a 40 caratteri'), findsOneWidget);
      expect(
        find.text('Racchette'),
        findsOneWidget,
        reason: 'l\'altro campo non si deve riscrivere',
      );
      n.dispose();
    });
  });

  group('NO_PAID_CLAIM — ambiguo, e con uscite oneste', () {
    Future<AuthNotifier> montaRifiuto(WidgetTester tester) async {
      final fake = _FakeAttivazione()
        ..erroreSonda = ActivationException(
          activationErrorMessage('not-found', null, const {
            'codice': ActivationErrorCodes.noPaidClaim,
          }),
          codice: ActivationErrorCodes.noPaidClaim,
        );
      final n = await _monta(tester, fake);
      await _avanza(tester);
      return n;
    }

    testWidgets('non chiede i nomi a chi non ha nulla da attivare', (
      tester,
    ) async {
      final n = await montaRifiuto(tester);
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsNothing);
      expect(find.text('Non possiamo attivarti'), findsOneWidget);
      n.dispose();
    });

    testWidgets('non offre "Riprova": riprovare non cambierebbe niente', (
      tester,
    ) async {
      final n = await montaRifiuto(tester);
      expect(find.text('Riprova'), findsNothing);
      expect(find.text('Contatta il supporto'), findsOneWidget);
      n.dispose();
    });

    testWidgets('offre di uscire e usare un altro account', (tester) async {
      final n = await montaRifiuto(tester);
      expect(find.text('Esci e usa un altro account'), findsOneWidget);
      n.dispose();
    });

    testWidgets('nessun testo suggerisce di provare un\'altra email', (
      tester,
    ) async {
      // È l'oracolo che l'ambiguità di NO_PAID_CLAIM esiste per impedire: un
      // invito a «provare un altro indirizzo» trasformerebbe la schermata in
      // un modo per scoprire quali email sono iscritte.
      await montaRifiuto(tester);
      final testi = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' | ');
      for (final vietato in [
        'prova un\'altra email',
        'prova un altro indirizzo',
        'questa email non',
        'indirizzo non registrato',
        'non risulta registrat',
      ]) {
        expect(testi.contains(vietato), isFalse, reason: 'contiene "$vietato"');
      }
    });
  });

  group('lessico (#56)', () {
    testWidgets('modulo e rifiuto non nominano acquisti o pagamenti', (
      tester,
    ) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(tester, fake);
      await _avanza(tester);
      final testi = <String>[];
      testi.addAll(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
      );
      n.dispose();

      await tester.pumpWidget(const SizedBox.shrink());
      final rifiuto = _FakeAttivazione()
        ..erroreSonda = ActivationException(
          activationErrorMessage('not-found', null, const {
            'codice': ActivationErrorCodes.noPaidClaim,
          }),
          codice: ActivationErrorCodes.noPaidClaim,
        );
      final n2 = await _monta(tester, rifiuto);
      await _avanza(tester);
      testi.addAll(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
      );
      n2.dispose();

      final tutto = testi.join(' | ').toLowerCase();
      for (final vietato in ['acquist', 'pagat', 'pagament', 'abbonament']) {
        expect(tutto.contains(vietato), isFalse, reason: vietato);
      }
    });
  });

  group('guasti transitori', () {
    testWidgets('un errore di rete offre Riprova, e Riprova risonda', (
      tester,
    ) async {
      final fake = _FakeAttivazione()
        ..erroreSonda = const ActivationException(
          'Server non raggiungibile. Controlla la connessione e riprova.',
        );
      final n = await _monta(tester, fake);
      await _avanza(tester);

      expect(find.text('Riprova'), findsOneWidget);
      expect(fake.sonde, 1);

      // La seconda volta funziona.
      fake
        ..erroreSonda = null
        ..esitoSonda = _esito('needs_profile');
      await tester.tap(find.text('Riprova'));
      await _avanza(tester);

      expect(fake.sonde, 2);
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsOneWidget);
      n.dispose();
    });

    testWidgets('un\'eccezione non prevista non lascia la pagina in bianco', (
      tester,
    ) async {
      final fake = _FakeAttivazione()..erroreSonda = StateError('imprevisto');
      final n = await _monta(tester, fake);
      await _avanza(tester);

      expect(find.text('Non possiamo attivarti'), findsOneWidget);
      expect(find.text('Riprova'), findsOneWidget);
      n.dispose();
    });
  });

  group('USER_BLOCKED', () {
    testWidgets('mostra il blocco senza dire che l\'iscrizione è stata usata', (
      tester,
    ) async {
      final fake = _FakeAttivazione()
        ..erroreSonda = ActivationException(
          activationErrorMessage('failed-precondition', null, const {
            'codice': ActivationErrorCodes.userBlocked,
          }),
          codice: ActivationErrorCodes.userBlocked,
        );
      final n = await _monta(tester, fake);
      await _avanza(tester);

      final testi = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' | ');
      expect(testi, contains('sospeso'));
      for (final parola in ['consumat', 'pagamento è stato usato']) {
        expect(testi.contains(parola), isFalse, reason: parola);
      }
      n.dispose();
    });
  });

  group('il richiamo al consenso (#54)', () {
    // Chi attiva l'account ha accettato Termini e Privacy sul sito. Il modulo
    // non chiede una seconda accettazione: dice cosa e' stato accettato e
    // dove rileggerlo, e lo dice PRIMA del pulsante.
    testWidgets('Termini e Privacy stanno nel modulo, prima del pulsante', (
      tester,
    ) async {
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(tester, fake);
      await _avanza(tester);

      expect(find.byType(RichiamoConsenso), findsOneWidget);
      expect(find.textRange.ofSubstring('Termini di servizio'), findsOneWidget);
      expect(find.textRange.ofSubstring('Informativa privacy'), findsOneWidget);
      final richiamo = tester.getTopLeft(find.byType(RichiamoConsenso)).dy;
      final pulsante = tester.getTopLeft(find.text('Attiva il mio account')).dy;
      expect(richiamo, lessThan(pulsante));
      n.dispose();
    });

    testWidgets('toccare «Informativa privacy» apre la pagina pubblica', (
      tester,
    ) async {
      final aperti = <String>[];
      final fake = _FakeAttivazione(esitoSonda: _esito('needs_profile'));
      final n = await _monta(
        tester,
        fake,
        apri: (url) async {
          aperti.add(url);
          return true;
        },
      );
      await _avanza(tester);

      await tester.ensureVisible(find.byType(RichiamoConsenso));
      await tester.tapOnText(find.textRange.ofSubstring('Informativa privacy'));
      await _avanza(tester, passi: 2);

      expect(aperti, [kUrlPrivacy]);
      expect(fake.attivazioni, 0, reason: 'aprire un link non attiva nulla');
      n.dispose();
    });
  });

  group('profilo presente, iscrizione non attiva (#121)', () {
    // Dal 24/09/2026 la guardia porta qui anche chi HA `users/{uid}` ma non
    // un'iscrizione attiva. Per lui la sonda non risponde mai
    // `needs_profile` (il server lo dice solo a documento assente): o ripara
    // l'iscrizione, o rifiuta. I nomi di gioco non si richiedono.

    testWidgets('la sonda ripara: niente nomi, si rilegge e si converge', (
      tester,
    ) async {
      var letture = 0;
      final fake = _FakeAttivazione(esitoSonda: _esito('activated'));
      final n = await _monta(
        tester,
        fake,
        profilo: (_) async {
          letture++;
          return letture <= 1 ? StatoProfilo.nonIscritto : StatoProfilo.pronto;
        },
      );
      await _avanza(tester);

      expect(fake.sonde, 1);
      expect(fake.attivazioni, 0, reason: "il profilo c'è già");
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsNothing);
      expect(n.iscrizioneNonAttiva, isFalse);
      n.dispose();
    });

    testWidgets('nessuna iscrizione da riattivare: testo chiaro e uscita', (
      tester,
    ) async {
      final fake = _FakeAttivazione()
        ..erroreSonda = ActivationException(
          activationErrorMessage('not-found', null, const {
            'codice': ActivationErrorCodes.noPaidClaim,
          }),
          codice: ActivationErrorCodes.noPaidClaim,
        );
      final n = await _monta(
        tester,
        fake,
        profilo: (_) async => StatoProfilo.nonIscritto,
      );
      await _avanza(tester);

      expect(find.text('La tua iscrizione non risulta attiva'), findsOneWidget);
      expect(find.text('Non possiamo attivarti'), findsNothing);
      expect(find.widgetWithText(TextField, 'Nome allenatore'), findsNothing);
      expect(find.text('Esci e usa un altro account'), findsOneWidget);
      expect(find.text('Contatta il supporto'), findsOneWidget);

      final tutto = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' | ');
      for (final vietato in ['acquist', 'pagat', 'pagament', 'abbonament']) {
        expect(tutto.contains(vietato), isFalse, reason: vietato);
      }
      n.dispose();
    });
  });
}
