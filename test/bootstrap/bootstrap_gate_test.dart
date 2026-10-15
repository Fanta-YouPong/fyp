import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/animations/fyp_loader/fyp_loader_spec.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/features/bootstrap/bootstrap_gate.dart';
import 'package:fyp/features/bootstrap/fyp_startup_screen.dart';

/// Implementazione minima del contratto: il gate non ha bisogno di Firebase,
/// solo di sapere quando lo stato iniziale è risolto.
class FakeReadiness extends ChangeNotifier implements AppReadiness {
  bool _initialized = false;
  int retries = 0;
  bool retrySucceeds = true;

  @override
  bool get initialized => _initialized;

  void becomeReady() {
    _initialized = true;
    notifyListeners();
  }

  /// Trattiene `retryResolution` finche' il test non la lascia andare: serve a
  /// riprodurre l'interleaving in cui il gate scopre l'app mentre il tentativo
  /// e' ancora in volo.
  Completer<void>? ritardo;

  @override
  Future<void> retryResolution() async {
    retries++;
    if (retrySucceeds) _initialized = true;
    notifyListeners();
    final attesa = ritardo;
    if (attesa != null) await attesa.future;
  }
}

/// Monta il gate con il pavimento d'avvio AZZERATO.
///
/// I casi che non riguardano #117 verificano altro — errore, tempo massimo,
/// tocchi, consegna — e farli scorrere ogni volta oltre i due secondi e mezzo
/// del minimo li allungherebbe senza provare nulla di più. I due casi che
/// riguardano la soglia passano la durata vera.
Future<void> pumpGate(
  WidgetTester tester,
  FakeReadiness readiness, {
  VoidCallback? alTocco,
  Duration durataMinima = Duration.zero,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: FypBootstrapGate(
        readiness: readiness,
        durataMinima: durataMinima,
        child: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: alTocco,
            child: const Center(child: Text('APP')),
          ),
        ),
      ),
    ),
  );
}

/// La schermata d'avvio copre l'app finché la dissolvenza non è finita.
bool loaderIsMounted() => find.byType(FypStartupScreen).evaluate().isNotEmpty;

/// Avanza a piccoli passi finché la condizione non è vera, e dice **quanto**
/// tempo è servito.
///
/// Il tempo restituito è ciò che dimostra l'assenza di attese fabbricate: la
/// copertura d'avvio deve togliersi entro la sola dissolvenza di consegna, non
/// entro la durata di una scena.
Future<Duration> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration limit = const Duration(seconds: 8),
}) async {
  const step = Duration(milliseconds: 16);
  var elapsed = Duration.zero;
  while (elapsed < limit) {
    if (condition()) return elapsed;
    await tester.pump(step);
    elapsed += step;
  }
  if (!condition()) fail('condizione non raggiunta entro $limit');
  return elapsed;
}

/// Limite oltre il quale la copertura d'avvio starebbe a schermo per scelta di
/// regia e non per lavoro reale: la sola dissolvenza di consegna, più il
/// margine che copre la granularità dei pump.
final _sogliaDiUscita =
    FypLoaderSpec.handoffFade + const Duration(milliseconds: 120);

void main() {
  testWidgets('una notifica durante la build non fa fallire il frame', (
    tester,
  ) async {
    // Sul device la Home si iscriveva a uno stream nel proprio
    // `didChangeDependencies`, cioè in piena fase di build, e la notifica di
    // ritorno arrivava al gate mentre il framework stava costruendo: l'app si
    // copriva di rosso con "setState() called during build".
    final readiness = FakeReadiness();

    await tester.pumpWidget(
      MaterialApp(
        home: FypBootstrapGate(
          readiness: readiness,
          // Notifica DURANTE la build del figlio: è il caso reale.
          child: Builder(
            builder: (context) {
              readiness.notifyListeners();
              return const Scaffold(body: Center(child: Text('APP')));
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.takeException(),
      isNull,
      reason: 'nessuna eccezione del framework',
    );
    expect(find.text('APP'), findsOneWidget);

    // Lascia scadere il timer di precaricamento del loader: altrimenti il
    // test fallisce per timer pendenti invece che per il difetto in esame.
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('all\'avvio il loader copre l\'app', (tester) async {
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);
    await tester.pump();

    expect(loaderIsMounted(), isTrue);
    // L'app è già montata sotto: può navigare senza che si veda nulla.
    expect(find.text('APP'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));

    readiness.dispose();
  });

  testWidgets('a bootstrap concluso il loader si toglie una volta sola', (
    tester,
  ) async {
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);
    await tester.pump();

    readiness.becomeReady();
    await tester.pump();
    expect(loaderIsMounted(), isTrue, reason: 'la dissolvenza è iniziata');

    final durata = await pumpUntil(tester, () => !loaderIsMounted());

    // **Nessuna attesa oltre il pavimento** (qui azzerato). Trascorso il
    // minimo, la copertura se ne va appena il bootstrap è concluso e l'unico
    // tempo che resta è la dissolvenza di consegna. Prima qui c'erano circa
    // 875 ms di scena obbligatoria (l'animazione non ha pose stabili
    // intermedie, quindi il gate doveva lasciarla finire): è la regressione
    // che questo limite impedisce di reintrodurre.
    expect(
      durata,
      lessThan(_sogliaDiUscita),
      reason: 'la schermata d\'avvio non deve durare più della dissolvenza',
    );

    expect(find.text('APP'), findsOneWidget);

    // Nessun ritorno del loader nei frame successivi.
    await tester.pump(const Duration(seconds: 2));
    expect(loaderIsMounted(), isFalse);

    readiness.dispose();
  });

  testWidgets('senza risposta mostra l\'errore con Riprova', (tester) async {
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);

    await tester.pump(FypLoaderSpec.hardTimeout + const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('RIPROVA'), findsOneWidget);
    expect(loaderIsMounted(), isFalse);
    // Nessuno stack trace a schermo.
    expect(find.textContaining('Exception'), findsNothing);

    readiness.dispose();
  });

  testWidgets('Riprova riprende il caricamento quando va a buon fine', (
    tester,
  ) async {
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);
    await tester.pump(FypLoaderSpec.hardTimeout + const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.text('RIPROVA'));
    await tester.pump();
    await tester.pump();

    expect(readiness.retries, 1);
    expect(
      loaderIsMounted(),
      isTrue,
      reason: 'lascia l\'errore e scopre l\'app',
    );

    await pumpUntil(tester, () => !loaderIsMounted());
    expect(find.text('APP'), findsOneWidget);

    readiness.dispose();
  });

  testWidgets('Riprova fallito resta sull\'errore, senza retry multipli', (
    tester,
  ) async {
    final readiness = FakeReadiness()..retrySucceeds = false;
    await pumpGate(tester, readiness);
    await tester.pump(FypLoaderSpec.hardTimeout + const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.text('RIPROVA'));
    await tester.pump();
    await tester.pump();

    expect(readiness.retries, 1);
    expect(find.text('RIPROVA'), findsOneWidget);

    readiness.dispose();
  });

  testWidgets('il loader non resta infinito in caso di errore', (tester) async {
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);

    await tester.pump(const Duration(minutes: 1));
    await tester.pump();

    expect(loaderIsMounted(), isFalse);
    expect(find.text('RIPROVA'), findsOneWidget);

    readiness.dispose();
  });

  testWidgets(
    'il tempo massimo scopre l\'app anche se la notifica di prontezza manca',
    (tester) async {
      // Sintomo visto il 15/10/2026 sul web contro gli emulatori: copertura
      // ferma su «Caricamento di FantaYouPong» con il router gia' su /login,
      // e nessun tempo massimo. Non si e' riprodotto, ma la rete di
      // sicurezza aveva un buco: a tempo scaduto, con la prontezza gia'
      // vera, usciva senza fare nulla. Se la transizione e' andata persa —
      // una notifica mancata, oggi o in una sorgente futura — nessun altro
      // passava piu' di qui, e la copertura restava per sempre. Il tempo
      // massimo deve essere un limite vero: scaduto, la copertura se ne va.
      final readiness = FakeReadiness();
      await pumpGate(
        tester,
        readiness,
        durataMinima: FypLoaderSpec.durataMinimaSchermataAvvio,
      );
      // Il pavimento scade mentre si aspetta ancora: da qui in poi l'unico a
      // poter scoprire l'app e' una notifica di prontezza...
      await tester.pump(
        FypLoaderSpec.durataMinimaSchermataAvvio +
            const Duration(milliseconds: 100),
      );
      expect(loaderIsMounted(), isTrue);

      // ...che non arriva: pronta SENZA notificare, cioe' la transizione persa.
      readiness._initialized = true;

      await tester.pump(FypLoaderSpec.hardTimeout);
      await tester.pump(
        FypLoaderSpec.handoffFade + const Duration(milliseconds: 100),
      );

      expect(loaderIsMounted(), isFalse);
      expect(find.text('APP'), findsOneWidget);
      expect(
        find.text('RIPROVA'),
        findsNothing,
        reason: "l'avvio e' concluso: non c'e' nulla da riprovare",
      );

      readiness.dispose();
    },
  );

  testWidgets('pronto già al mount: si scopre senza attendere nulla', (
    tester,
  ) async {
    // Avvio a freddo velocissimo, o rimontaggio del gate: non arriva alcuna
    // notifica dopo il mount, quindi senza una valutazione iniziale la
    // copertura resterebbe a schermo per sempre.
    final readiness = FakeReadiness()..becomeReady();
    await pumpGate(tester, readiness);

    final durata = await pumpUntil(tester, () => !loaderIsMounted());
    expect(durata, lessThan(_sogliaDiUscita));
    expect(find.text('APP'), findsOneWidget);

    readiness.dispose();
  });

  testWidgets('scoperta l\'app, non resta nulla di pendente', (tester) async {
    // Il pavimento d'avvio è un timer, e un timer dimenticato si paga tardi:
    // qui si verifica che, scoperta l'app, non resti nulla da far scadere e
    // nessuna eccezione dietro l'angolo.
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);
    readiness.becomeReady();
    await pumpUntil(tester, () => !loaderIsMounted());
    await tester.pump(const Duration(seconds: 30));

    expect(loaderIsMounted(), isFalse);
    expect(tester.takeException(), isNull);

    readiness.dispose();
  });

  testWidgets("Riprova che si conclude ad app gia scoperta non la ricopre", (
    tester,
  ) async {
    // Il guasto: `_retry` riscriveva la fase senza guardare cosa fosse
    // diventata. Se durante l'attesa il gate arrivava a `done`, tornava a
    // `fading` con l'opacita' gia' a zero — nessun controller si muoveva,
    // `onEnd` non scattava piu', e l'AbsorbPointer trasparente sopra il router
    // si mangiava OGNI tocco dell'app, per sempre.
    final readiness = FakeReadiness();
    var tocchi = 0;
    await pumpGate(tester, readiness, alTocco: () => tocchi++);
    await tester.pump(FypLoaderSpec.hardTimeout + const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('RIPROVA'), findsOneWidget);

    // Il tentativo resta in volo mentre la prontezza arriva per altra via.
    readiness.ritardo = Completer<void>();
    await tester.tap(find.text('RIPROVA'));
    await tester.pump();

    // La copertura se ne va mentre `retryResolution` non e' ancora tornata.
    await pumpUntil(tester, () => !loaderIsMounted());
    expect(find.text('APP'), findsOneWidget);

    // Ora il tentativo si conclude.
    readiness.ritardo!.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(loaderIsMounted(), isFalse, reason: "non deve ricoprire l'app");
    // La prova vera non e' l'assenza di un widget: e' che il tocco arrivi.
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(tocchi, 1, reason: 'nessun velo che si mangia i tocchi');

    readiness.dispose();
  });

  testWidgets("la consegna non dipende solo dalla fine dell'animazione", (
    tester,
  ) async {
    // Rete di sicurezza: anche se `onEnd` non arrivasse, un timer di pari
    // durata porta comunque la fase a `done`.
    final readiness = FakeReadiness();
    var tocchi = 0;
    await pumpGate(tester, readiness, alTocco: () => tocchi++);
    readiness.becomeReady();
    await tester.pump();
    await tester.pump(FypLoaderSpec.handoffFade + const Duration(seconds: 1));

    expect(loaderIsMounted(), isFalse);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(tocchi, 1);

    readiness.dispose();
  });

  testWidgets(
    "l'app e' toccabile NELL'ISTANTE in cui il bootstrap e' concluso",
    (tester) async {
      // Il requisito e' «il tempo di prima interazione lo decide il lavoro
      // vero». La dissolvenza di consegna e' una transizione VISIVA: se
      // assorbisse i tocchi — come faceva — sarebbero 200 ms di app visibile
      // e sorda, cioe' la stessa attesa fabbricata del loader, spostata di un
      // gradino. Qui si prova che il primo tocco utile arriva PRIMA che la
      // dissolvenza sia finita.
      final readiness = FakeReadiness();
      var tocchi = 0;
      await pumpGate(tester, readiness, alTocco: () => tocchi++);
      await tester.pump();

      // Durante il caricamento il tocco NON deve passare: sotto l'app sta
      // ancora navigando e non e' visibile.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(tocchi, 0, reason: 'a copertura opaca i tocchi si assorbono');

      readiness.becomeReady();
      await tester.pump();

      // Un solo frame dopo la prontezza: la dissolvenza e' appena iniziata e
      // la copertura e' ancora montata.
      expect(loaderIsMounted(), isTrue, reason: 'la dissolvenza e in corso');

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(tocchi, 1, reason: 'nessun ritardo interattivo dopo la prontezza');

      readiness.dispose();
    },
  );

  testWidgets("la schermata d'errore resta toccabile", (tester) async {
    // Ne' assorbe ne' ignora: senza questo «Riprova» non riceverebbe il tocco.
    final readiness = FakeReadiness();
    await pumpGate(tester, readiness);
    await tester.pump(FypLoaderSpec.hardTimeout + const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.text('RIPROVA'));
    await tester.pump();

    expect(readiness.retries, 1);

    readiness.dispose();
  });

  testWidgets('smontare il gate durante l\'attesa non lascia errori', (
    tester,
  ) async {
    // Questo caso passa la durata VERA, e non il minimo azzerato degli altri,
    // perché è la guardia sulla pulizia dei timer: con durata nulla
    // `_armaMinimo` non ne crea nessuno, quindi verificherebbe lo smontaggio
    // su un percorso che in produzione non esiste. Lo smontaggio cade a 300 ms,
    // cioè con il pavimento ancora in volo — che è il solo momento in cui
    // dimenticarsi di annullarlo si pagherebbe.
    final readiness = FakeReadiness();
    await pumpGate(
      tester,
      readiness,
      durataMinima: FypLoaderSpec.durataMinimaSchermataAvvio,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    readiness.becomeReady();
    await tester.pump(const Duration(seconds: 20));

    expect(tester.takeException(), isNull);

    readiness.dispose();
  });

  // ------------------------------------------------------------------
  // Durata minima della schermata d'avvio (#117)
  // ------------------------------------------------------------------

  testWidgets('avvio veloce: la copertura resta almeno la durata minima', (
    tester,
  ) async {
    // Su iPhone con rete veloce il bootstrap si chiude in poche centinaia di
    // millisecondi: la schermata compariva e spariva, e si percepiva come uno
    // sfarfallio invece che come un avvio.
    final readiness = FakeReadiness()..becomeReady();
    await pumpGate(
      tester,
      readiness,
      durataMinima: FypLoaderSpec.durataMinimaSchermataAvvio,
    );
    await tester.pump();

    // Un istante prima del minimo la copertura e' ancora li'.
    await tester.pump(
      FypLoaderSpec.durataMinimaSchermataAvvio -
          const Duration(milliseconds: 100),
    );
    expect(
      loaderIsMounted(),
      isTrue,
      reason: "la schermata d'avvio deve restare leggibile fino al minimo",
    );

    // Scaduto il minimo parte la dissolvenza, e finisce.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(
      FypLoaderSpec.handoffFade + const Duration(milliseconds: 100),
    );
    expect(loaderIsMounted(), isFalse);
    expect(find.text('APP'), findsOneWidget);

    readiness.dispose();
  });

  testWidgets('avvio lento: il minimo non aggiunge attesa in coda', (
    tester,
  ) async {
    // La soglia e' un MINIMO, non un massimo: quando il bootstrap dura piu'
    // del minimo, il minimo e' gia' trascorso e non deve sommarsi. Se questo
    // limite salta, un avvio lento diventerebbe lento due volte.
    final readiness = FakeReadiness();
    await pumpGate(
      tester,
      readiness,
      durataMinima: FypLoaderSpec.durataMinimaSchermataAvvio,
    );
    await tester.pump(FypLoaderSpec.durataMinimaSchermataAvvio * 2);
    expect(
      loaderIsMounted(),
      isTrue,
      reason: "il bootstrap non e' ancora concluso",
    );

    readiness.becomeReady();
    await tester.pump();

    final durata = await pumpUntil(tester, () => !loaderIsMounted());
    expect(
      durata,
      lessThan(_sogliaDiUscita),
      reason: 'dopo un avvio lento resta solo la dissolvenza di consegna',
    );
    expect(find.text('APP'), findsOneWidget);

    readiness.dispose();
  });

  test('il pavimento predefinito e la soglia chiesta dal titolare', () {
    // I due casi qui sopra iniettano la durata: senza questo controllo
    // potrebbero restare verdi mentre l'app in mano all'utente usa un valore
    // diverso, o nessuno.
    final readiness = FakeReadiness();
    final gate = FypBootstrapGate(
      readiness: readiness,
      child: const SizedBox(),
    );

    expect(gate.durataMinima, FypLoaderSpec.durataMinimaSchermataAvvio);
    expect(
      FypLoaderSpec.durataMinimaSchermataAvvio,
      const Duration(milliseconds: 2500),
      reason: 'richiesta del titolare del 18/09/2026 (#117)',
    );

    readiness.dispose();
  });
}
