import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/services/invite_link.dart';
import 'package:fyp/core/services/pending_invite_coordinator.dart';

import 'fake_leagues_service.dart';

void main() {
  group('estrazione del token dall\'URI', () {
    test('link https condiviso nelle chat', () {
      expect(
        inviteIdFromUri(
          Uri.parse('https://fantayoupong.it/invito/$tokenValido'),
        ),
        tokenValido,
      );
    });

    test('anche in inglese e sotto un prefisso del sito', () {
      expect(
        inviteIdFromUri(
          Uri.parse('https://fantayoupong.it/invite/$tokenValido'),
        ),
        tokenValido,
      );
      // Il sito potrebbe servirlo sotto lingua o campagna: il token va trovato
      // comunque, altrimenti basterebbe un redirect a rompere gli inviti.
      expect(
        inviteIdFromUri(
          Uri.parse('https://fantayoupong.it/it/invito/$tokenValido'),
        ),
        tokenValido,
      );
    });

    test('schema custom fyp://invite/<token>', () {
      expect(
        inviteIdFromUri(Uri.parse('fyp://invite/$tokenValido')),
        tokenValido,
      );
    });

    test('parametro di query, per il ritorno dal sito dopo il pagamento', () {
      expect(
        inviteIdFromUri(
          Uri.parse('https://fantayoupong.it/?invite=$tokenValido'),
        ),
        tokenValido,
      );
      expect(
        inviteIdFromUri(
          Uri.parse('https://fantayoupong.it/grazie?inviteId=$tokenValido'),
        ),
        tokenValido,
      );
    });

    test('rotta interna dell\'app', () {
      expect(
        inviteIdFromUri(Uri.parse(leagueInviteLocation(tokenValido))),
        tokenValido,
      );
    });

    test('nessun token dove non ce n\'è', () {
      expect(inviteIdFromUri(Uri.parse('/home')), isNull);
      expect(inviteIdFromUri(Uri.parse('https://fantayoupong.it/')), isNull);
      expect(inviteIdFromUri(Uri.parse('/leghe/lega-1')), isNull);
    });

    test('token malformato: si scarta senza interrogare il server', () {
      // Troppo corto, troppo lungo, caratteri fuori alfabeto: sono tutti
      // certamente invalidi, e un giro di rete per scoprirlo è tempo rubato.
      expect(inviteIdFromUri(Uri.parse('/invito/abc')), isNull);
      expect(inviteIdFromUri(Uri.parse('/invito/${'a' * 65}')), isNull);
      expect(
        inviteIdFromUri(Uri.parse('/invito/ab%20cd%20ef%20gh%20ij%20kl')),
        isNull,
      );
    });

    test('forma del token: confini esatti', () {
      expect(inviteIdBenFormato('a' * 15), isFalse);
      expect(inviteIdBenFormato('a' * 16), isTrue);
      expect(inviteIdBenFormato('a' * 64), isTrue);
      expect(inviteIdBenFormato('a' * 65), isFalse);
      expect(inviteIdBenFormato('a_b-c1234567890123'), isTrue);
      expect(inviteIdBenFormato(null), isFalse);
    });
  });

  group('contesto d\'invito messo da parte', () {
    test('salva, rilegge e pulisce', () async {
      final store = MemoryInviteStore();
      await store.salva(tokenValido);
      expect((await store.leggi())?.inviteId, tokenValido);
      await store.pulisci();
      expect(await store.leggi(), isNull);
    });

    test('un token malformato non viene mai memorizzato', () async {
      final store = MemoryInviteStore();
      await store.salva('rotto');
      expect(await store.leggi(), isNull);
    });

    test('il coordinatore cattura il token dalla rotta osservata', () async {
      final store = MemoryInviteStore();
      final c = PendingInviteCoordinator(store: store);
      c.osservaRotta(Uri.parse('fyp://invite/$tokenValido'));
      expect(c.pendente, tokenValido);
      expect((await store.leggi())?.inviteId, tokenValido);
    });

    test('una rotta senza invito non cancella quello già in sospeso', () async {
      final c = PendingInviteCoordinator(store: MemoryInviteStore());
      c.osservaRotta(Uri.parse('/invito/$tokenValido'));
      // Il redirect verso /login passa di qui: se cancellasse il contesto,
      // l'invito sarebbe perso proprio nel caso che deve coprire.
      c.osservaRotta(Uri.parse('/login'));
      expect(c.pendente, tokenValido);
    });

    test(
      'eseguito il redirect resta il contesto su disco, non l\'intento',
      () async {
        final store = MemoryInviteStore();
        final c = PendingInviteCoordinator(store: store);
        c.osservaRotta(Uri.parse('/invito/$tokenValido'));
        c.redirectEseguito();
        // Niente più rimbalzi automatici...
        expect(c.pendente, isNull);
        // ...ma il giro dal sito per l'abbonamento non è finito, e al ritorno
        // il token deve esserci ancora.
        expect((await store.leggi())?.inviteId, tokenValido);
      },
    );

    test('consumato l\'invito sparisce anche dal disco', () async {
      final store = MemoryInviteStore();
      final c = PendingInviteCoordinator(store: store);
      c.osservaRotta(Uri.parse('/invito/$tokenValido'));
      await c.consuma();
      expect(c.pendente, isNull);
      expect(await store.leggi(), isNull);
    });

    test('il ripristino da disco riporta il token in memoria', () async {
      final store = MemoryInviteStore();
      await store.salva(tokenValido);
      // Processo nuovo: è il caso del ritorno dal sito dopo il pagamento.
      final c = PendingInviteCoordinator(store: store);
      expect(c.pendente, isNull);
      await c.ripristina();
      expect(c.pendente, tokenValido);
    });
  });

  group('guardia del router con un invito in sospeso', () {
    String? redirect({
      required bool isLoggedIn,
      required bool needsOnboarding,
      required String location,
      String? invito,
    }) => resolveRedirect(
      initialized: true,
      isLoggedIn: isLoggedIn,
      needsOnboarding: needsOnboarding,
      profileAbsent: false,
      profileCreationInProgress: false,
      accountBlocked: false,
      appMode: 'normal',
      location: location,
      pendingInviteId: invito,
    );

    test('dopo il login si va all\'invito, non in home', () {
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: false,
          location: '/login',
          invito: tokenValido,
        ),
        leagueInviteLocation(tokenValido),
      );
    });

    test('vale anche all\'uscita dall\'onboarding', () {
      // È il caso vero: chi riceve un invito spesso non ha ancora un account,
      // quindi si registra E fa l'onboarding prima di poter accettare.
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: false,
          location: '/onboarding',
          invito: tokenValido,
        ),
        leagueInviteLocation(tokenValido),
      );
    });

    test('senza invito il comportamento non cambia', () {
      expect(
        redirect(isLoggedIn: true, needsOnboarding: false, location: '/login'),
        '/home',
      );
    });

    test('un token malformato non dirotta la navigazione', () {
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: false,
          location: '/login',
          invito: 'rotto',
        ),
        '/home',
      );
    });

    test('non autenticato: prima il login, l\'invito aspetta', () {
      expect(
        redirect(
          isLoggedIn: false,
          needsOnboarding: false,
          location: leagueInviteLocation(tokenValido),
          invito: tokenValido,
        ),
        '/login',
      );
    });

    test('onboarding non finito: l\'invito non salta la fila', () {
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: true,
          location: leagueInviteLocation(tokenValido),
          invito: tokenValido,
        ),
        '/onboarding',
      );
    });

    test('già sulla pagina d\'invito non si viene spostati', () {
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: false,
          location: leagueInviteLocation(tokenValido),
          invito: tokenValido,
        ),
        isNull,
      );
    });

    test('navigando liberamente l\'invito non strappa via dalla pagina', () {
      // Il dirottamento vale solo all'uscita da uno stato speciale: chi sta
      // usando il Mercato non deve ritrovarsi altrove.
      expect(
        redirect(
          isLoggedIn: true,
          needsOnboarding: false,
          location: '/market',
          invito: tokenValido,
        ),
        isNull,
      );
    });
  });

  group("codice d'invito scritto o incollato da una persona", () {
    const codice = 'AbC123_-xyz9876543210QwErTy';

    test('gli spazi di dettatura non lo invalidano', () {
      // Chi detta un codice lo spezza in gruppi, e chi lo scrive li ricopia.
      expect(normalizzaCodiceInvito(' AbC1 23_- xyz9876543210QwErTy '), codice);
      expect(codiceInvitoBenFormato('AbC1 23_-xyz9876543210QwErTy'), isTrue);
    });

    test('le maiuscole NON vengono toccate', () {
      // L'alfabeto e' base64url: `a` e `A` sono due caratteri diversi, e
      // "correggere" il maiuscolo trasformerebbe un codice valido in uno
      // inesistente. Il giorno in cui il backend emettera' un alfabeto
      // case-insensitive, questo test va cambiato INSIEME a quella scelta.
      expect(
        normalizzaCodiceInvito('abc123_-xyz9876543210qwerty'),
        'abc123_-xyz9876543210qwerty',
      );
    });

    test(
      "il trattino resta: e' un carattere del codice, non un separatore",
      () {
        expect(normalizzaCodiceInvito('AbC123_-xyz9876543210QwErTy'), codice);
      },
    );

    test("cio' che non ha forma di codice viene fermato prima della rete", () {
      expect(codiceInvitoBenFormato(''), isFalse);
      expect(codiceInvitoBenFormato('ciao'), isFalse);
      expect(codiceInvitoBenFormato('non valido!'), isFalse);
      // Troppo corto per essere un token odierno. La validita' vera la
      // stabilisce comunque il server: questa e' solo cortesia verso la rete.
      expect(codiceInvitoBenFormato('ABC123'), isFalse);
    });

    test('accetta il codice nudo', () {
      expect(codiceDaTestoIncollato(codice), codice);
    });

    test("estrae il codice da un vecchio indirizzo d'invito", () {
      // Chi riceve un messaggio inoltrato incolla tutto quanto: rispondergli
      // "codice non valido" mentre il codice e' li' dentro sarebbe esatto e
      // inutile.
      expect(
        codiceDaTestoIncollato('https://esempio.invalid/invito/$codice'),
        codice,
      );
      expect(codiceDaTestoIncollato('fyp://invite/$codice'), codice);
    });

    test("non inventa un codice quando non ce n'e' uno", () {
      expect(codiceDaTestoIncollato('  '), isNull);
      expect(codiceDaTestoIncollato('https://esempio.invalid/'), isNull);
      expect(codiceDaTestoIncollato('buongiorno'), isNull);
    });
  });
}
