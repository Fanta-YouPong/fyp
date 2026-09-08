// LA RI-RISOLUZIONE AUTOMATICA DEL PROFILO.
//
// Riproduce il guasto osservato DUE VOLTE contro la beta REALE, ad app fredda:
// la prima lettura di `users/{uid}` scade, l'eccezione viene assorbita, e senza
// ritentativo `_profilo` resta SCONOSCIUTO per sempre. Chi ha pagato non
// raggiunge mai `/attivazione` e resta su una home che dice «Nessun profilo
// utente trovato», senza uscita se non riavviare — e al riavvio, connessione
// di nuovo fredda, di nuovo lo stesso.
//
// La regola difesa qui ha due meta', e servono entrambe:
//
//   SCONOSCIUTO != ASSENTE    un guasto non diventa mai «il profilo non c'e'»,
//                             altrimenti un timeout spedirebbe in attivazione
//                             un utente con rosa e formazione;
//   SCONOSCIUTO non e' ETERNO si riprova da soli, senza che nessuno prema
//                             niente.
//
// Le attese sono iniettate in millisecondi: si esercita la POLITICA, non
// l'orologio. In produzione la scala e' `kAtteseRitentativoProfilo`.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';

/// Attese cortissime: la scala vera vive in `kAtteseRitentativoProfilo`.
const _attese = [
  Duration(milliseconds: 5),
  Duration(milliseconds: 5),
  Duration(milliseconds: 5),
];

/// Lettore che fallisce le prime [fallimenti] volte, poi restituisce [poi].
class _LettoreCheFallisce {
  _LettoreCheFallisce({required this.fallimenti, required this.poi});

  final int fallimenti;
  final StatoProfilo poi;
  int chiamate = 0;

  Future<StatoProfilo> call(String uid) async {
    chiamate++;
    if (chiamate <= fallimenti) {
      throw TimeoutException('Firestore lento, come sulla beta reale');
    }
    return poi;
  }
}

String? _rotta(AuthNotifier n, String location) => resolveRedirect(
  initialized: n.initialized,
  isLoggedIn: n.isLoggedIn,
  needsOnboarding: n.needsOnboarding,
  profileAbsent: n.profiloAssente,
  passwordSetupPending: n.passwordDaImpostare,
  accountBlocked: false,
  appMode: 'normal',
  location: location,
);

AuthNotifier _notifier(
  Future<StatoProfilo> Function(String) lettore, {
  Stream<String?>? uids,
  List<Duration> attese = _attese,
}) => AuthNotifier(
  uidStream: uids ?? Stream.value('utente-1'),
  readProfileState: lettore,
  readAdminClaim: ({required forza}) async => false,
  atteseRitentativoProfilo: attese,
);

/// Lascia scorrere il tempo reale quanto basta a esaurire la scala iniettata.
Future<void> _lasciaRitentare([int giri = 12]) async {
  for (var i = 0; i < giri; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await pumpEventQueue();
  }
}

void main() {
  group('il guasto reale: prima lettura scaduta', () {
    test(
      'SCONOSCIUTO non diventa ASSENTE, e si riprova DA SOLI fino a /attivazione',
      () async {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call);
        await pumpEventQueue();

        // 1-2. la prima lettura e' scaduta: stato IGNOTO, mai «assente».
        expect(lettore.chiamate, 1);
        expect(n.statoProfilo, isNull, reason: 'sconosciuto, non assente');
        expect(n.profiloAssente, isFalse);
        expect(
          n.ritentativoProfiloInCorso,
          isTrue,
          reason: 'un ritentativo deve essere gia in attesa',
        );
        expect(
          _rotta(n, '/home'),
          isNull,
          reason: 'ignoto e fail-open: nessuno viene strappato via',
        );

        // 3-4. il ritentativo parte DA SOLO, senza retryResolution().
        await _lasciaRitentare();

        expect(lettore.chiamate, 2, reason: 'riletto automaticamente');
        expect(n.statoProfilo, StatoProfilo.assente);
        expect(n.profiloAssente, isTrue);

        // 5-6. e ora la guardia porta all'attivazione.
        expect(_rotta(n, '/home'), kActivationPath);
        n.dispose();
      },
    );

    test('il ritentativo NOTIFICA: il router si ri-valuta da solo', () async {
      final lettore = _LettoreCheFallisce(
        fallimenti: 1,
        poi: StatoProfilo.assente,
      );
      final n = _notifier(lettore.call);
      await pumpEventQueue();

      var notifiche = 0;
      n.addListener(() => notifiche++);
      await _lasciaRitentare();

      expect(
        notifiche,
        greaterThan(0),
        reason: 'senza notifica la guardia non saprebbe di dover cambiare',
      );
      n.dispose();
    });

    test('la scala di produzione e crescente e finita', () {
      // Crescente: il caso tipico e' una connessione fredda che si scalda.
      // Finita: chi resta offline deve stare in uno stato stabile, non in
      // un'attesa perpetua.
      final scala = AuthNotifier.kAtteseRitentativoProfilo;
      expect(scala, isNotEmpty);
      for (var i = 1; i < scala.length; i++) {
        expect(
          scala[i] >= scala[i - 1],
          isTrue,
          reason: 'le attese non devono accorciarsi',
        );
      }
      final totale = scala.fold(Duration.zero, (a, b) => a + b);
      expect(totale.inSeconds, greaterThanOrEqualTo(20));
      expect(totale.inMinutes, lessThanOrEqualTo(2));
    });
  });

  group('un profilo che esiste non finisce MAI in attivazione', () {
    test('timeout, poi profilo PRONTO', () async {
      final lettore = _LettoreCheFallisce(
        fallimenti: 2,
        poi: StatoProfilo.pronto,
      );
      final n = _notifier(lettore.call);
      await pumpEventQueue();

      // Durante i guasti non deve MAI comparire l'attivazione.
      expect(n.profiloAssente, isFalse);
      expect(_rotta(n, '/home'), isNull);

      await _lasciaRitentare();

      expect(n.statoProfilo, StatoProfilo.pronto);
      expect(n.profiloAssente, isFalse);
      expect(_rotta(n, '/home'), isNull, reason: 'resta dove stava');
      n.dispose();
    });

    test('timeout, poi DA ONBOARDING: /onboarding, non /attivazione', () async {
      final lettore = _LettoreCheFallisce(
        fallimenti: 1,
        poi: StatoProfilo.daOnboarding,
      );
      final n = _notifier(lettore.call);
      await pumpEventQueue();
      await _lasciaRitentare();

      expect(n.needsOnboarding, isTrue);
      expect(n.profiloAssente, isFalse);
      expect(_rotta(n, '/home'), '/onboarding');
      n.dispose();
    });
  });

  group('identita: nessun risultato stantio', () {
    test('logout prima del ritentativo: il vecchio tentativo muore', () async {
      final uids = StreamController<String?>();
      final lettore = _LettoreCheFallisce(
        fallimenti: 1,
        poi: StatoProfilo.assente,
      );
      final n = _notifier(lettore.call, uids: uids.stream);

      uids.add('utente-1');
      await pumpEventQueue();
      expect(n.ritentativoProfiloInCorso, isTrue);

      // Logout PRIMA che il ritentativo scatti.
      uids.add(null);
      await pumpEventQueue();
      expect(
        n.ritentativoProfiloInCorso,
        isFalse,
        reason: 'il ritentativo del vecchio utente e annullato',
      );

      final chiamatePrima = lettore.chiamate;
      await _lasciaRitentare();

      expect(
        lettore.chiamate,
        chiamatePrima,
        reason: 'nessuna lettura per un utente che se ne e andato',
      );
      expect(n.isLoggedIn, isFalse);
      expect(n.statoProfilo, isNull);

      await uids.close();
      n.dispose();
    });

    test('utente A scade, entra B: il risultato di A e ignorato', () async {
      final uids = StreamController<String?>();
      final visti = <String>[];
      var primo = true;
      final n = _notifier((uid) async {
        visti.add(uid);
        if (primo) {
          primo = false;
          throw TimeoutException('A scade');
        }
        return StatoProfilo.pronto;
      }, uids: uids.stream);

      uids.add('utente-A');
      await pumpEventQueue();
      expect(visti, ['utente-A']);

      uids.add('utente-B');
      await pumpEventQueue();
      await _lasciaRitentare();

      expect(
        visti.where((u) => u == 'utente-A').length,
        1,
        reason: 'A non viene piu riletto dopo il cambio di identita',
      );
      expect(n.uid, 'utente-B');
      expect(n.statoProfilo, StatoProfilo.pronto);

      await uids.close();
      n.dispose();
    });
  });

  group('limiti e ciclo di vita', () {
    test('i ritentativi sono LIMITATI se Firestore resta giu', () async {
      final lettore = _LettoreCheFallisce(
        fallimenti: 1000,
        poi: StatoProfilo.pronto,
      );
      final n = _notifier(lettore.call);
      await pumpEventQueue();
      await _lasciaRitentare(30);

      expect(
        lettore.chiamate,
        _attese.length + 1,
        reason: 'primo tentativo piu i ritentativi previsti, e basta',
      );
      expect(
        n.ritentativoProfiloInCorso,
        isFalse,
        reason: 'nessun timer lasciato vivo',
      );
      expect(n.statoProfilo, isNull, reason: 'resta SCONOSCIUTO, stabile');
      expect(n.profiloAssente, isFalse);
      n.dispose();
    });

    test(
      'retryResolution() rida un budget pieno dopo l\'esaurimento',
      () async {
        var fallisci = true;
        var chiamate = 0;
        final n = _notifier((uid) async {
          chiamate++;
          if (fallisci) throw TimeoutException('giu');
          return StatoProfilo.assente;
        });
        await pumpEventQueue();
        await _lasciaRitentare(30);

        final esaurite = chiamate;
        expect(n.ritentativoProfiloInCorso, isFalse);

        // La rete torna e qualcuno preme «Riprova».
        fallisci = false;
        await n.retryResolution();

        expect(chiamate, esaurite + 1);
        expect(n.statoProfilo, StatoProfilo.assente);
        n.dispose();
      },
    );

    test(
      'dispose con un ritentativo pendente: nessuna notifica tardiva',
      () async {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call);
        await pumpEventQueue();
        expect(n.ritentativoProfiloInCorso, isTrue);

        // Smaltito mentre un ritentativo e' in attesa: `ChangeNotifier` solleva
        // un errore se qualcuno lo notifica dopo.
        n.dispose();
        final chiamatePrima = lettore.chiamate;

        await _lasciaRitentare();

        expect(
          lettore.chiamate,
          chiamatePrima,
          reason: 'nessuna rilettura dopo lo smaltimento',
        );
      },
    );
  });

  group('il contenimento sull\'iscrizione resta protetto', () {
    test('il contenimento non viene disturbato dai ritentativi', () async {
      var profiloScritto = false;
      final n = _notifier((uid) async {
        if (!profiloScritto) throw TimeoutException('lento');
        return StatoProfilo.daOnboarding;
      });
      n.iniziaImpostazionePassword();
      await pumpEventQueue();

      // Finche' la password non c'e' si resta contenuti sull'iscrizione,
      // anche se le letture falliscono e i ritentativi girano.
      expect(n.passwordDaImpostare, isTrue);
      expect(_rotta(n, '/home'), kSignupPath);
      expect(_rotta(n, kSignupPath), isNull);

      await _lasciaRitentare(4);
      expect(
        _rotta(n, '/home'),
        kSignupPath,
        reason: 'il ritentativo non rompe il contenimento',
      );

      // La password viene salvata e, intanto, l'attivazione ha scritto il
      // profilo: la convergenza riprende dal profilo.
      profiloScritto = true;
      n.concludiImpostazionePassword();
      await n.attendiProfiloPresente(
        intervallo: const Duration(milliseconds: 1),
      );

      expect(n.passwordDaImpostare, isFalse);
      expect(n.needsOnboarding, isTrue);
      expect(_rotta(n, kSignupPath), '/onboarding');
      n.dispose();
    });
  });
}
