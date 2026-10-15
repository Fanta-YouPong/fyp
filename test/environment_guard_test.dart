import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/constants/environment.dart';

/// BLK-02 — il flavor Gradle e `FYP_ENV` erano selettori indipendenti.
///
/// `flutter build apk --flavor beta` SENZA `--dart-define=FYP_ENV=beta`
/// produceva un'app marchiata "FYP Beta", installata come `com.mav.fyp.beta`,
/// che inizializzava Firebase **produzione** — e il Profilo mostrava pure
/// "ambiente prod", quindi nemmeno l'ispezione manuale se ne accorgeva.
///
/// La fonte canonica dell'ambiente non può essere un secondo define: deve
/// essere qualcosa che il binario non può falsificare. Il `packageName` a
/// runtime deriva da `applicationIdSuffix` del flavor, quindi è la firma reale
/// di come l'APK è stato costruito.
void main() {
  group('resolveFypEnvironment — combinazioni coerenti', () {
    test('flavor beta + define beta su Android => beta', () {
      expect(
        resolveFypEnvironment(
          packageName: 'com.mav.fyp.beta',
          declaredEnv: 'beta',
          isAndroid: true,
          useEmulators: false,
        ),
        'beta',
      );
    });

    test('flavor prod + define prod su Android => prod', () {
      expect(
        resolveFypEnvironment(
          packageName: 'com.mav.fyp',
          declaredEnv: 'prod',
          isAndroid: true,
          useEmulators: false,
        ),
        'prod',
      );
    });
  });

  group('resolveFypEnvironment — combinazioni incoerenti devono fallire', () {
    test(
      'BLK-02: flavor beta senza define NON deve inizializzare produzione',
      () {
        expect(
          () => resolveFypEnvironment(
            // Il default storico di FYP_ENV era proprio 'prod': questa è
            // esattamente la build che finiva sul progetto di produzione.
            packageName: 'com.mav.fyp.beta',
            declaredEnv: 'prod',
            isAndroid: true,
            useEmulators: false,
          ),
          throwsA(isA<EnvironmentMismatchError>()),
        );
      },
    );

    test('flavor prod + define beta deve fallire', () {
      expect(
        () => resolveFypEnvironment(
          packageName: 'com.mav.fyp',
          declaredEnv: 'beta',
          isAndroid: true,
          useEmulators: false,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });

    test('un ambiente sconosciuto non apre il gate', () {
      expect(
        () => resolveFypEnvironment(
          packageName: 'com.mav.fyp.beta',
          declaredEnv: 'staging',
          isAndroid: true,
          useEmulators: false,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });

    test('packageName vuoto su Android fallisce invece di indovinare', () {
      expect(
        () => resolveFypEnvironment(
          packageName: '',
          declaredEnv: 'beta',
          isAndroid: true,
          useEmulators: false,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });
  });

  group('piattaforme senza flavor', () {
    test('prod fuori da Android non viene rotto dal confronto packageName', () {
      // I flavor sono un concetto Android: su web/desktop non esiste un
      // application id da contraddire e package_info_plus non ne espone uno
      // equivalente. Applicare lì il confronto avrebbe rotto prod web.
      expect(
        resolveFypEnvironment(
          packageName: '',
          declaredEnv: 'prod',
          isAndroid: false,
          useEmulators: false,
        ),
        'prod',
      );
    });
  });

  group('REL-04 — la beta è Android-only', () {
    test('define beta fuori da Android fallisce chiaramente', () {
      expect(
        () => resolveFypEnvironment(
          packageName: 'com.mav.fyp.beta',
          declaredEnv: 'beta',
          isAndroid: false,
          useEmulators: false,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });
  });

  group('emulatori', () {
    test('gli emulatori sono ammessi solo in beta', () {
      expect(
        resolveFypEnvironment(
          packageName: 'com.mav.fyp.beta',
          declaredEnv: 'beta',
          isAndroid: true,
          useEmulators: true,
        ),
        'beta',
      );
    });

    test(
      'USE_FIREBASE_EMULATORS con ambiente prod fallisce prima di Firebase',
      () {
        // Prima inizializzava le opzioni di PRODUZIONE e solo dopo rimandava
        // agli emulatori: se il redirect fallisce si scrive su produzione.
        expect(
          () => resolveFypEnvironment(
            packageName: 'com.mav.fyp',
            declaredEnv: 'prod',
            isAndroid: true,
            useEmulators: true,
          ),
          throwsA(isA<EnvironmentMismatchError>()),
        );
      },
    );
  });

  group('emulatori fuori da Android', () {
    // Sul web l'avvio documentato contro gli emulatori si fermava sempre su
    // «Non è stato possibile avviare l'app»: gli emulatori volevano la beta,
    // e la beta è Android-only. Ora fuori da Android gli emulatori hanno un
    // ambiente loro, che non inizializza mai le opzioni di produzione.
    test('web + emulatori => ambiente emulatore', () {
      expect(
        resolveFypEnvironment(
          packageName: '',
          declaredEnv: 'prod',
          isAndroid: false,
          useEmulators: true,
        ),
        kEnvEmulator,
      );
    });

    test('web + emulatori + define beta resta rifiutato (REL-04)', () {
      expect(
        () => resolveFypEnvironment(
          packageName: '',
          declaredEnv: 'beta',
          isAndroid: false,
          useEmulators: true,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });

    test('su Android gli emulatori restano legati alla beta', () {
      expect(
        () => resolveFypEnvironment(
          packageName: 'com.mav.fyp',
          declaredEnv: 'prod',
          isAndroid: true,
          useEmulators: true,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });

    test("FYP_ENV non può dichiarare l'ambiente emulatore", () {
      // L'ambiente emulatore discende SOLO da USE_FIREBASE_EMULATORS: un
      // define che lo dichiarasse senza emulatori parlerebbe con un progetto
      // demo- senza redirect, cioè col nulla.
      expect(
        () => resolveFypEnvironment(
          packageName: '',
          declaredEnv: kEnvEmulator,
          isAndroid: false,
          useEmulators: false,
        ),
        throwsA(isA<EnvironmentMismatchError>()),
      );
    });
  });

  group('projectId atteso', () {
    test('ogni ambiente ammette un solo progetto Firebase', () {
      expect(expectedProjectId('beta'), 'fanta-youpong-beta');
      expect(expectedProjectId('prod'), 'fanta-youpong');
      // Prefisso demo-: l'SDK non contatta Google per nessun motivo.
      expect(expectedProjectId(kEnvEmulator), 'demo-fyp');
    });
  });
}
