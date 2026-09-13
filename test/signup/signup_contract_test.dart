// CONTRATTO DEL CLIENT VERSO `requestSignupCode` E `verifySignupCode`, e le
// tre assenze che chiudono la registrazione pubblica (#6).
//
// Queste prove non montano widget e non parlano con Firebase: leggono il
// sorgente. Sono la metà client di un invariante che vive per l'altra metà in
// gestfyp: NESSUNA via per creare un account Auth dall'app.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/backend.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/features/signup/signup_service.dart';

String _sorgente(String path) => File(path).readAsStringSync();

/// Il sorgente SENZA commenti (di riga, di documentazione, di blocco).
///
/// Le prove «in nessun posto» cercano CHIAMATE, non parole: un commento che
/// spiega perché `createUserWithEmailAndPassword` non c'è non è una via per
/// crearne uno, e non deve far fallire la prova che lo pretende.
String _codice(String sorgente) => sorgente
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

/// Tutti i sorgenti dell'app, per le prove «in nessun posto».
Iterable<File> _sorgentiLib() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

/// Le callable che questo client conosce, con il file che le nomina.
///
/// È l'INVENTARIO: chi aggiunge una callable la aggiunge qui, e la prova
/// sotto fallisce finché non lo fa. Serve a leggere in un posto solo quali
/// nomi il client può raggiungere.
const Map<String, String> kCallableNote = {
  'saveRoster': 'lib/core/services/market_service.dart',
  'saveLineup': 'lib/features/team/services/lineup_service.dart',
  'claimPaidActivation': 'lib/features/activation/paid_activation_service.dart',
  'requestSignupCode': 'lib/features/signup/signup_service.dart',
  'verifySignupCode': 'lib/features/signup/signup_service.dart',
  'requestAccountDeletion': 'lib/core/services/account_deletion_service.dart',
  'cancelAccountDeletion': 'lib/core/services/account_deletion_service.dart',
};

void main() {
  group('come si raggiungono le callable', () {
    test('i nomi sono esattamente quelli del backend', () {
      expect(SignupService.callableRichiesta, 'requestSignupCode');
      expect(SignupService.callableVerifica, 'verifySignupCode');
    });

    test('la regione è quella condivisa, us-east1', () {
      expect(kFunctionsRegion, 'us-east1');
      final sorgente = _sorgente('lib/features/signup/signup_service.dart');
      expect(
        sorgente.contains(
          'FirebaseFunctions.instanceFor(region: kFunctionsRegion)',
        ),
        isTrue,
      );
      expect(
        RegExp(r"""region:\s*['"]""").hasMatch(sorgente),
        isFalse,
        reason: 'regione cablata come stringa',
      );
    });

    test('hanno un timeout esplicito di 20 secondi', () {
      expect(SignupService.callableTimeout, const Duration(seconds: 20));
    });

    test('l\'inventario delle callable è completo', () {
      for (final voce in kCallableNote.entries) {
        expect(
          _sorgente(voce.value).contains("'${voce.key}'"),
          isTrue,
          reason: '${voce.key} non è più in ${voce.value}',
        );
      }
    });
  });

  group('il payload — solo ciò che il contratto prevede', () {
    test('la richiesta manda SOLO email, la verifica SOLO email e code', () {
      final sorgente = _sorgente('lib/features/signup/signup_service.dart');
      expect(sorgente.contains("{'email': email}"), isTrue);
      expect(
        RegExp(
          r"\{\s*'email':\s*email,\s*'code':\s*code,?\s*\}",
        ).hasMatch(sorgente),
        isTrue,
      );
      // Nessun uid, nessun token scelto dal client, nessun nome di stagione.
      for (final vietato in ["'uid'", "'firebaseUid'", "'season'", "'token'"]) {
        expect(sorgente.contains('$vietato:'), isFalse, reason: vietato);
      }
    });
  });

  group('nessuna via per creare un account dall\'app (#6)', () {
    test('createUserWithEmailAndPassword non compare in lib/', () {
      for (final f in _sorgentiLib()) {
        expect(
          _codice(
            f.readAsStringSync(),
          ).contains('createUserWithEmailAndPassword'),
          isFalse,
          reason: f.path,
        );
      }
    });

    test('signInWithCustomToken compare in UN solo file: il servizio', () {
      // È l'unico modo in cui questo client entra senza password, e deve
      // esserci un posto solo che lo fa.
      final dove = _sorgentiLib()
          .where(
            (f) =>
                _codice(f.readAsStringSync()).contains('signInWithCustomToken'),
          )
          .map((f) => f.path.replaceAll('\\', '/'))
          .toList();
      expect(dove, ['lib/features/signup/signup_service.dart']);
    });

    test('/register, RegisterPage e kRegistrationPath non esistono più', () {
      expect(
        File('lib/features/auth/register_page.dart').existsSync(),
        isFalse,
      );
      for (final f in _sorgentiLib()) {
        final s = f.readAsStringSync();
        for (final vietato in [
          "'/register'",
          'RegisterPage',
          'kRegistrationPath',
          'registerWithEmailAndPassword',
        ]) {
          expect(s.contains(vietato), isFalse, reason: '${f.path}: $vietato');
        }
      }
    });

    test('la rotta d\'iscrizione è /iscriviti ed è una rotta di auth', () {
      expect(kSignupPath, '/iscriviti');
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          passwordSetupPending: false,
          accountBlocked: false,
          appMode: 'normal',
          location: kSignupPath,
        ),
        isNull,
      );
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: false,
          needsOnboarding: false,
          profileAbsent: false,
          passwordSetupPending: false,
          accountBlocked: false,
          appMode: 'normal',
          location: '/register',
        ),
        '/login',
        reason: '/register non è più una rotta di auth',
      );
      // Chi è già dentro, con password e profilo, non ha niente da fare
      // sull'iscrizione: la guardia lo riporta in home.
      expect(
        resolveRedirect(
          initialized: true,
          isLoggedIn: true,
          needsOnboarding: false,
          profileAbsent: false,
          passwordSetupPending: false,
          accountBlocked: false,
          appMode: 'normal',
          location: kSignupPath,
        ),
        '/home',
        reason: '/iscriviti è solo per chi non è autenticato',
      );
    });

    test('il login porta all\'iscrizione, non alla registrazione', () {
      final login = _sorgente('lib/features/auth/login_page.dart');
      expect(login.contains('kSignupPath'), isTrue);
      expect(login.contains("'Iscriviti'"), isTrue);
      expect(login.contains('Registrati'), isFalse);
      expect(login.contains('Hai acquistato sul sito'), isFalse);
    });
  });
}
