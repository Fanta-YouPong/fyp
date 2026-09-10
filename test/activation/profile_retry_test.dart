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
// ── PERCHE' TEMPO SIMULATO, E NON TIMER VERI (#67) ──────────────────────────
//
// Questo file aspettava con ritardi reali di 5-10 millisecondi, e dentro la
// suite intera falliva circa una volta su tre: `Expected <1>, Actual <2>`,
// perche' sotto carico il timer del primo ritentativo scattava DURANTE lo
// smaltimento della coda di eventi, prima che l'asserzione lo guardasse.
//
// Con i timer veri non c'era via d'uscita: attese cortissime scattano da sole
// quando la macchina e' occupata, attese lunghe fanno durare la suite minuti.
// La grandezza da controllare non e' la durata, e' l'ORDINE degli eventi — e
// per quello serve un orologio che si muove solo quando glielo si dice.
//
// Da qui in poi il tempo lo muove `FakeAsync`:
//
//   tempo.flushMicrotasks()  smaltisce le continuazioni gia' pronte SENZA far
//                            avanzare l'orologio di un istante: e' il punto in
//                            cui «la prima lettura e' scaduta ma nessun
//                            ritentativo puo' ancora essere partito» diventa
//                            una certezza invece di una probabilita';
//   tempo.elapse(...)        fa scattare i timer, nell'ordine giusto.
//
// Le attese iniettate sono di SECONDI, non di millisecondi: in tempo simulato
// costano zero e diventa impossibile che scattino per sbaglio. Si esercita la
// POLITICA, non l'orologio. In produzione la scala e'
// `kAtteseRitentativoProfilo`.

import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/router/app_router.dart';
import 'package:fyp/core/router/auth_notifier.dart';

/// Scala iniettata: tre ritentativi, distanti e distinguibili.
///
/// In tempo simulato la durata non costa niente, quindi si scelgono valori che
/// nessun `flushMicrotasks()` puo' raggiungere per sbaglio. La scala vera vive
/// in `kAtteseRitentativoProfilo`.
const _attese = [
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 3),
];

/// Un tempo che supera tutta la scala iniettata, con margine.
///
/// Ricavato dalla scala e non scritto a mano: se qualcuno aggiunge un gradino
/// a `_attese`, questo lo segue invece di lasciare indietro un ritentativo.
final _oltreLaScala =
    _attese.fold(Duration.zero, (a, b) => a + b) + const Duration(seconds: 1);

/// Esegue il corpo del test in tempo simulato.
void _conTempoSimulato(void Function(FakeAsync tempo) corpo) =>
    FakeAsync().run(corpo);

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

void main() {
  group('il guasto reale: prima lettura scaduta', () {
    test(
      'SCONOSCIUTO non diventa ASSENTE, e si riprova DA SOLI fino a /attivazione',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();

        // 1-2. la prima lettura e' scaduta: stato IGNOTO, mai «assente».
        // L'orologio non si e' mosso, quindi «una sola chiamata» qui non e'
        // una corsa vinta per poco: nessun timer PUO' essere scattato.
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
        tempo.elapse(_oltreLaScala);

        expect(lettore.chiamate, 2, reason: 'riletto automaticamente');
        expect(n.statoProfilo, StatoProfilo.assente);
        expect(n.profiloAssente, isTrue);

        // 5-6. e ora la guardia porta all'attivazione.
        expect(_rotta(n, '/home'), kActivationPath);
        n.dispose();
      }),
    );

    test(
      'il ritentativo NOTIFICA: il router si ri-valuta da solo',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();

        var notifiche = 0;
        n.addListener(() => notifiche++);
        tempo.elapse(_oltreLaScala);

        expect(
          notifiche,
          greaterThan(0),
          reason: 'senza notifica la guardia non saprebbe di dover cambiare',
        );
        n.dispose();
      }),
    );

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
    test(
      'timeout, poi profilo PRONTO',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 2,
          poi: StatoProfilo.pronto,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();

        // Durante i guasti non deve MAI comparire l'attivazione.
        expect(n.profiloAssente, isFalse);
        expect(_rotta(n, '/home'), isNull);

        tempo.elapse(_oltreLaScala);

        expect(n.statoProfilo, StatoProfilo.pronto);
        expect(n.profiloAssente, isFalse);
        expect(_rotta(n, '/home'), isNull, reason: 'resta dove stava');
        n.dispose();
      }),
    );

    test(
      'timeout, poi DA ONBOARDING: /onboarding, non /attivazione',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.daOnboarding,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();
        tempo.elapse(_oltreLaScala);

        expect(n.needsOnboarding, isTrue);
        expect(n.profiloAssente, isFalse);
        expect(_rotta(n, '/home'), '/onboarding');
        n.dispose();
      }),
    );
  });

  group('identita: nessun risultato stantio', () {
    test(
      'logout prima del ritentativo: il vecchio tentativo muore',
      () => _conTempoSimulato((tempo) {
        final uids = StreamController<String?>();
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call, uids: uids.stream);

        uids.add('utente-1');
        tempo.flushMicrotasks();
        expect(n.ritentativoProfiloInCorso, isTrue);

        // Logout PRIMA che il ritentativo scatti. Con l'orologio fermo il
        // «prima» e' garantito, non sperato.
        uids.add(null);
        tempo.flushMicrotasks();
        expect(
          n.ritentativoProfiloInCorso,
          isFalse,
          reason: 'il ritentativo del vecchio utente e annullato',
        );

        final chiamatePrima = lettore.chiamate;
        tempo.elapse(_oltreLaScala);

        expect(
          lettore.chiamate,
          chiamatePrima,
          reason: 'nessuna lettura per un utente che se ne e andato',
        );
        expect(n.isLoggedIn, isFalse);
        expect(n.statoProfilo, isNull);

        uids.close();
        n.dispose();
      }),
    );

    test(
      'utente A scade, entra B: il risultato di A e ignorato',
      () => _conTempoSimulato((tempo) {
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
        tempo.flushMicrotasks();
        expect(visti, ['utente-A']);

        uids.add('utente-B');
        tempo.flushMicrotasks();
        tempo.elapse(_oltreLaScala);

        expect(
          visti.where((u) => u == 'utente-A').length,
          1,
          reason: 'A non viene piu riletto dopo il cambio di identita',
        );
        expect(n.uid, 'utente-B');
        expect(n.statoProfilo, StatoProfilo.pronto);

        uids.close();
        n.dispose();
      }),
    );
  });

  group('limiti e ciclo di vita', () {
    test(
      'i ritentativi sono LIMITATI se Firestore resta giu',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1000,
          poi: StatoProfilo.pronto,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();
        tempo.elapse(_oltreLaScala);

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
      }),
    );

    test(
      'retryResolution() rida un budget pieno dopo l\'esaurimento',
      () => _conTempoSimulato((tempo) {
        var fallisci = true;
        var chiamate = 0;
        final n = _notifier((uid) async {
          chiamate++;
          if (fallisci) throw TimeoutException('giu');
          return StatoProfilo.assente;
        });
        tempo.flushMicrotasks();
        tempo.elapse(_oltreLaScala);

        final esaurite = chiamate;
        expect(n.ritentativoProfiloInCorso, isFalse);

        // La rete torna e qualcuno preme «Riprova».
        fallisci = false;
        n.retryResolution();
        tempo.flushMicrotasks();

        expect(chiamate, esaurite + 1);
        expect(n.statoProfilo, StatoProfilo.assente);
        n.dispose();
      }),
    );

    test(
      'dispose con un ritentativo pendente: nessuna notifica tardiva',
      () => _conTempoSimulato((tempo) {
        final lettore = _LettoreCheFallisce(
          fallimenti: 1,
          poi: StatoProfilo.assente,
        );
        final n = _notifier(lettore.call);
        tempo.flushMicrotasks();
        expect(n.ritentativoProfiloInCorso, isTrue);

        // Smaltito mentre un ritentativo e' in attesa: `ChangeNotifier` solleva
        // un errore se qualcuno lo notifica dopo.
        n.dispose();
        final chiamatePrima = lettore.chiamate;

        tempo.elapse(_oltreLaScala);

        expect(
          lettore.chiamate,
          chiamatePrima,
          reason: 'nessuna rilettura dopo lo smaltimento',
        );
      }),
    );
  });

  group('il contenimento sull\'iscrizione resta protetto', () {
    test(
      'il contenimento non viene disturbato dai ritentativi',
      () => _conTempoSimulato((tempo) {
        var profiloScritto = false;
        final n = _notifier((uid) async {
          if (!profiloScritto) throw TimeoutException('lento');
          return StatoProfilo.daOnboarding;
        });
        n.iniziaImpostazionePassword();
        tempo.flushMicrotasks();

        // Finche' la password non c'e' si resta contenuti sull'iscrizione,
        // anche se le letture falliscono e i ritentativi girano.
        expect(n.passwordDaImpostare, isTrue);
        expect(_rotta(n, '/home'), kSignupPath);
        expect(_rotta(n, kSignupPath), isNull);

        tempo.elapse(_oltreLaScala);
        expect(
          _rotta(n, '/home'),
          kSignupPath,
          reason: 'il ritentativo non rompe il contenimento',
        );

        // La password viene salvata e, intanto, l'attivazione ha scritto il
        // profilo: la convergenza riprende dal profilo.
        profiloScritto = true;
        n.concludiImpostazionePassword();

        // L'esito ora si guarda: prima un `await` lo buttava via.
        bool? trovato;
        n
            .attendiProfiloPresente(intervallo: const Duration(seconds: 1))
            .then((v) => trovato = v);
        tempo.elapse(const Duration(seconds: 10));

        expect(trovato, isTrue, reason: 'il profilo e stato trovato');
        expect(n.passwordDaImpostare, isFalse);
        expect(n.needsOnboarding, isTrue);
        expect(_rotta(n, kSignupPath), '/onboarding');
        n.dispose();
      }),
    );
  });
}
