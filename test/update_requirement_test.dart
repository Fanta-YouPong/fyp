import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_mode/update_requirement.dart';
import 'package:fyp/core/constants/environment.dart';
import 'package:fyp/core/constants/store_links.dart';

void main() {
  group('parseVersione', () {
    test('legge una versione semantica normale', () {
      expect(parseVersione('1.2.3'), [1, 2, 3]);
    });

    test('taglia il suffisso di pre-release del flavor beta', () {
      // `versionNameSuffix = "-beta"` in android/app/build.gradle.kts: senza
      // questo taglio l'intera base di collaudo resterebbe fuori dal controllo.
      expect(parseVersione('1.0.0-beta'), [1, 0, 0]);
    });

    test('taglia anche i metadati di build', () {
      expect(parseVersione('1.0.0+3'), [1, 0, 0]);
      expect(parseVersione('2.1.0-beta+12'), [2, 1, 0]);
    });

    test('accetta meno di tre livelli', () {
      expect(parseVersione('1.2'), [1, 2]);
      expect(parseVersione('3'), [3]);
    });

    test('rifiuta ciò che non è numerico', () {
      expect(parseVersione('prossimamente'), isNull);
      expect(parseVersione('1.x.0'), isNull);
      expect(parseVersione(''), isNull);
      expect(parseVersione('   '), isNull);
      expect(parseVersione(null), isNull);
    });
  });

  group('confrontaVersioni', () {
    test('ordina per livelli successivi', () {
      expect(confrontaVersioni('1.2.3', '1.2.4'), lessThan(0));
      expect(confrontaVersioni('1.3.0', '1.2.9'), greaterThan(0));
      expect(confrontaVersioni('2.0.0', '10.0.0'), lessThan(0));
    });

    test('i livelli mancanti valgono zero', () {
      expect(confrontaVersioni('1.2', '1.2.0'), 0);
      expect(confrontaVersioni('1.2.0.0', '1.2'), 0);
      expect(confrontaVersioni('1.2', '1.2.1'), lessThan(0));
    });

    test('la beta è la stessa versione della prod', () {
      expect(confrontaVersioni('1.0.0-beta', '1.0.0'), 0);
    });

    test('non decide quando una delle due è illeggibile', () {
      expect(confrontaVersioni('1.0.0', 'presto'), isNull);
      expect(confrontaVersioni(null, '1.0.0'), isNull);
    });
  });

  group('UpdateRequirement.fromConfig', () {
    test('nessun documento, nessun requisito', () {
      expect(UpdateRequirement.fromConfig(null), isNull);
    });

    test('un documento senza soglie non è un requisito', () {
      expect(
        UpdateRequirement.fromConfig({'mode': 'normal', 'titolo': 'x'}),
        isNull,
      );
    });

    test('legge le soglie e i testi', () {
      final r = UpdateRequirement.fromConfig({
        'minVersion': ' 1.4.0 ',
        'minBuild': 12,
        'updateTitolo': 'Aggiorna',
        'updateMessaggio': 'Serve una versione più recente.',
        'androidStoreUrl': 'https://play.google.com/x',
        'iosStoreUrl': 'https://apps.apple.com/y',
      });
      expect(r, isNotNull);
      expect(r!.minVersion, '1.4.0');
      expect(r.minBuild, 12);
      expect(r.titolo, 'Aggiorna');
      expect(r.androidUrl, 'https://play.google.com/x');
      expect(r.iosUrl, 'https://apps.apple.com/y');
    });

    test('un minBuild scritto come stringa si legge lo stesso', () {
      expect(UpdateRequirement.fromConfig({'minBuild': '7'})?.minBuild, 7);
    });

    test('un minBuild senza senso si ignora invece di bloccare', () {
      expect(UpdateRequirement.fromConfig({'minBuild': 'presto'}), isNull);
    });

    test('le stringhe vuote non contano come valori', () {
      expect(UpdateRequirement.fromConfig({'minVersion': '   '}), isNull);
    });

    test("una soglia illeggibile non e una soglia", () {
      // Scartata alla lettura, non piu' avanti: chi trova un requisito sa che
      // esiste davvero una politica applicabile.
      expect(
        UpdateRequirement.fromConfig({'minVersion': 'prossimamente'}),
        isNull,
      );
      expect(UpdateRequirement.fromConfig({'minVersion': '1.x.0'}), isNull);
      expect(
        UpdateRequirement.fromConfig({
          'minVersion': 'prossimamente',
          'minBuild': 7,
        })?.minVersion,
        isNull,
        reason: 'il minBuild valido resta, la versione illeggibile no',
      );
    });

    test('sopravvive al giro su disco', () {
      const originale = UpdateRequirement(
        minVersion: '1.4.0',
        minBuild: 12,
        titolo: 'Aggiorna',
        messaggio: 'Serve una versione più recente.',
        androidUrl: 'https://play.google.com/x',
        iosUrl: 'https://apps.apple.com/y',
      );
      expect(UpdateRequirement.fromConfig(originale.toJson()), originale);
    });
  });

  group('aggiornamentoObbligatorio', () {
    const soglia = UpdateRequirement(minVersion: '1.2.0', minBuild: 10);

    test('versione inferiore al minimo: bloccata', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '1.1.9',
          buildInstallata: '20',
          requisito: soglia,
        ),
        isTrue,
      );
    });

    test('versione uguale al minimo: ammessa', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '1.2.0',
          buildInstallata: '10',
          requisito: soglia,
        ),
        isFalse,
      );
    });

    test('versione superiore al minimo: ammessa', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '2.0.0',
          buildInstallata: '99',
          requisito: soglia,
        ),
        isFalse,
      );
    });

    test('build inferiore al minimo: bloccata anche a versione buona', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '1.2.0',
          buildInstallata: '9',
          requisito: soglia,
        ),
        isTrue,
      );
    });

    test('la beta non è bloccata dal proprio suffisso', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '1.2.0-beta',
          buildInstallata: '10',
          requisito: soglia,
        ),
        isFalse,
      );
    });

    test('nessun requisito: nessun blocco', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '0.0.1',
          buildInstallata: '1',
          requisito: null,
        ),
        isFalse,
      );
    });

    test('soglia illeggibile: nessun blocco (fail open)', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '1.0.0',
          buildInstallata: '1',
          requisito: const UpdateRequirement(minVersion: 'prossimamente'),
        ),
        isFalse,
      );
    });

    test('versione installata illeggibile: nessun blocco (fail open)', () {
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '',
          buildInstallata: '',
          requisito: soglia,
        ),
        isFalse,
      );
    });

    test('solo minBuild dichiarato: decide la build', () {
      const soloBuild = UpdateRequirement(minBuild: 5);
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '9.9.9',
          buildInstallata: '4',
          requisito: soloBuild,
        ),
        isTrue,
      );
      expect(
        aggiornamentoObbligatorio(
          versioneInstallata: '0.0.1',
          buildInstallata: '5',
          requisito: soloBuild,
        ),
        isFalse,
      );
    });
  });

  group('indirizzoStore', () {
    test('Android prod: riusa l\'indirizzo già deciso in StoreLinks', () {
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.android,
          packageName: kAndroidPackageProd,
        ),
        StoreLinks.playStore,
      );
    });

    test(
      'Android beta: nessun link, perché quello di prod sarebbe SBAGLIATO',
      () {
        // `com.mav.fyp.beta` è sideloaded e non ha una scheda su Play: mandare
        // un tester alla scheda di prod significa mandarlo a un'app diversa.
        expect(
          indirizzoStore(
            piattaforma: PiattaformaStore.android,
            packageName: '$kAndroidPackageProd$kBetaPackageSuffix',
          ),
          isNull,
        );
      },
    );

    test('beta: il backend può comunque dichiarare il proprio canale', () {
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.android,
          packageName: '$kAndroidPackageProd$kBetaPackageSuffix',
          requisito: const UpdateRequirement(
            minBuild: 1,
            androidUrl: 'https://esempio/beta',
          ),
        ),
        'https://esempio/beta',
      );
    });

    test('un indirizzo dichiarato dal backend ha la precedenza', () {
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.android,
          packageName: kAndroidPackageProd,
          requisito: const UpdateRequirement(
            minBuild: 1,
            androidUrl: 'https://esempio/altro',
          ),
        ),
        'https://esempio/altro',
      );
    });

    test('iOS senza indirizzo dichiarato: quello di StoreLinks, oggi nullo', () {
      // `StoreLinks.appStore` resta null finche' l'app non esiste su App Store
      // Connect: l'id numerico non e' inventabile. Il muro mostrera' le
      // istruzioni invece di un pulsante morto.
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.ios,
          packageName: kAndroidPackageProd,
        ),
        StoreLinks.appStore,
      );
    });

    test('iOS con indirizzo dichiarato: quello', () {
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.ios,
          packageName: kAndroidPackageProd,
          requisito: const UpdateRequirement(
            minBuild: 1,
            iosUrl: 'https://apps.apple.com/app/id123',
          ),
        ),
        'https://apps.apple.com/app/id123',
      );
    });

    test('altrove (web): nessuno store da aprire', () {
      expect(
        indirizzoStore(
          piattaforma: PiattaformaStore.altra,
          packageName: kAndroidPackageProd,
        ),
        isNull,
      );
    });
  });
}
