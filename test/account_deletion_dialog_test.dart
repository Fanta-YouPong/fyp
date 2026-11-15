// IL DIALOGO DI CANCELLAZIONE, MONTATO (#61).
//
// `account_deletion_test.dart` prova il servizio e legge il testo del dialogo
// dal sorgente. Qui il dialogo si apre davvero, dentro la pagina del Profilo:
// cio' che conta per l'utente non e' che una stringa esista nel file, ma che
// il dialogo la mostri, che senza password non parta niente, che con la
// password si arrivi alla richiesta e all'uscita, e che un errore resti
// visibile invece di sparire con il dialogo.
//
// Sotto, il CONTRATTO: il `AccountDeletionService` vero, su un
// `FirebaseFunctions` finto, chiama le callable con il loro nome esatto e
// senza parametri, e legge la risposta del backend (gestfyp
// `functions/account_deletion.js`).

import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/diagnostics/crash_reporting.dart';
import 'package:fyp/core/models/account_deletion_errors.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/account_deletion_service.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/core/services/documenti_service.dart';
import 'package:fyp/core/theme/app_theme.dart';
import 'package:fyp/features/notifications/services/notification_permission_service.dart';
import 'package:fyp/features/notifications/services/notification_preferences_service.dart';
import 'package:fyp/features/notifications/services/notifications_coordinator.dart';
import 'package:fyp/features/profile/profile_page.dart';

void main() {
  testWidgets('la galleria limita la foto e rispetta l’annullamento', (
    t,
  ) async {
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodCall? richiesta;
    messenger.setMockMethodCallHandler(picker, (call) async {
      richiesta = call;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
    await _montaProfilo(t);
    await t.tap(find.byIcon(Icons.photo_camera_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('Scegli da Galleria'));
    await t.pumpAndSettle();
    expect(richiesta?.method, 'pickImage');
    expect(richiesta?.arguments, containsPair('maxWidth', 2048.0));
    expect(richiesta?.arguments, containsPair('maxHeight', 2048.0));
    expect(richiesta?.arguments, containsPair('requestFullMetadata', false));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(t.takeException(), isNull);
  });

  group('il dialogo dal Profilo', () {
    testWidgets('promette i giorni e la via d\'uscita, non «irreversibile»', (
      t,
    ) async {
      final h = await _montaProfilo(t);
      await _apriDialogo(t);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.textContaining('eliminato definitivamente tra 30 giorni'),
        findsOneWidget,
      );
      expect(
        find.textContaining('accedi di nuovo prima di quella data'),
        findsOneWidget,
      );
      expect(find.textContaining('irreversibile'), findsNothing);
      expect(h.cancellazione.richieste, 0);
    });

    testWidgets('senza password non chiama il server', (t) async {
      final h = await _montaProfilo(t);
      await _apriDialogo(t);

      await t.tap(find.widgetWithText(ElevatedButton, 'Elimina'));
      await t.pump();

      expect(find.text('Inserisci la password'), findsOneWidget);
      expect(h.auth.riautenticazioni, isEmpty);
      expect(h.cancellazione.richieste, 0);
    });

    testWidgets('con la password: richiesta, uscita e annuncio dei giorni', (
      t,
    ) async {
      final h = await _montaProfilo(t);
      await _apriDialogo(t);

      await t.enterText(find.byType(TextField), 'segreta');
      await t.tap(find.widgetWithText(ElevatedButton, 'Elimina'));
      await t.pumpAndSettle();

      expect(h.auth.riautenticazioni, ['segreta']);
      expect(h.cancellazione.richieste, 1);
      expect(h.auth.uscite, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('Hai 30 giorni'), findsOneWidget);
    });

    testWidgets('se la richiesta fallisce il dialogo resta aperto e lo dice', (
      t,
    ) async {
      final h = await _montaProfilo(
        t,
        erroreRichiesta: const AccountDeletionException(
          'Per sicurezza inserisci di nuovo la password.',
          codice: AccountDeletionErrorCodes.reauthRequired,
        ),
      );
      await _apriDialogo(t);

      await t.enterText(find.byType(TextField), 'segreta');
      await t.tap(find.widgetWithText(ElevatedButton, 'Elimina'));
      await t.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.textContaining('inserisci di nuovo la password'),
        findsOneWidget,
      );
      expect(h.auth.uscite, 0, reason: 'con l\'account intatto non si esce');
    });
  });

  group('il contratto con il backend', () {
    test(
      'la richiesta chiama requestAccountDeletion senza parametri',
      () async {
        final functions = _FunctionsFinte({
          'requestAccountDeletion': {
            'ok': true,
            'giaRichiesta': false,
            'requestedAt': '2026-09-13T10:00:00.000Z',
            'executeAt': '2026-10-13T10:00:00.000Z',
            'giorni': 30,
          },
        });

        final esito = await AccountDeletionService(
          functions: functions,
        ).chiediCancellazione();

        expect(functions.chiamate, [('requestAccountDeletion', null)]);
        expect(esito.giaRichiesta, isFalse);
        expect(esito.giorni, 30);
        expect(esito.executeAt, DateTime.utc(2026, 10, 13, 10));
      },
    );

    test('una richiesta gia\' presente torna giaRichiesta', () async {
      final functions = _FunctionsFinte({
        'requestAccountDeletion': {
          'ok': true,
          'giaRichiesta': true,
          'executeAt': DateTime.utc(2026, 10, 13).millisecondsSinceEpoch,
          'giorni': 30,
        },
      });

      final esito = await AccountDeletionService(
        functions: functions,
      ).chiediCancellazione();

      expect(esito.giaRichiesta, isTrue);
      expect(esito.executeAt?.toUtc(), DateTime.utc(2026, 10, 13));
    });

    test(
      'l\'annullamento chiama cancelAccountDeletion senza parametri',
      () async {
        final functions = _FunctionsFinte({
          'cancelAccountDeletion': {'ok': true, 'annullata': true},
        });

        final annullata = await AccountDeletionService(
          functions: functions,
        ).annullaCancellazione();

        expect(functions.chiamate, [('cancelAccountDeletion', null)]);
        expect(annullata, isTrue);
      },
    );

    test('senza richiesta pendente: annullata false, nessun errore', () async {
      final functions = _FunctionsFinte({
        'cancelAccountDeletion': {'ok': true, 'annullata': false},
      });

      expect(
        await AccountDeletionService(
          functions: functions,
        ).annullaCancellazione(),
        isFalse,
      );
    });
  });
}

// --- harness del Profilo ---

const _utente = UserModel(
  id: 'u1',
  email: 'tester@example.com',
  username: 'marco',
  teamName: 'I Topspinners',
);

Future<({_AuthFinta auth, _CancellazioneFinta cancellazione})> _montaProfilo(
  WidgetTester t, {
  Object? erroreRichiesta,
}) async {
  final auth = _AuthFinta();
  final cancellazione = _CancellazioneFinta(erroreRichiesta: erroreRichiesta);
  // Largo: il font dei test disegna ogni carattere come un quadrato pieno, e
  // a larghezza di telefono il titolo del dialogo «trabocca» solo per quello.
  await t.binding.setSurfaceSize(const Size(1000, 1400));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: AuthServiceScope(
        service: auth,
        child: NotificationsScope(
          coordinator: _CoordinatoreFinto(),
          child: ProfilePage(
            documenti: DocumentiService(firestore: FakeFirebaseFirestore()),
            permissionService: _PermessoFinto(),
            preferencesService: _PreferenzeFinte(),
            cancellazioneOverride: cancellazione,
            rapportiCrash: _RapportiCrashFinti(),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (auth: auth, cancellazione: cancellazione);
}

Future<void> _apriDialogo(WidgetTester t) async {
  final voce = find.text('Elimina account');
  await t.scrollUntilVisible(
    voce.hitTestable(),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await t.tap(voce);
  await t.pumpAndSettle();
}

class _AuthFinta implements AuthService {
  final riautenticazioni = <String>[];
  int uscite = 0;

  @override
  Stream<UserModel?> getUserProfile() => Stream.value(_utente);

  @override
  Future<bool> reloadEmailVerified() async => true;

  @override
  User? get currentUser => null;

  @override
  Future<void> reauthenticate(String password) async {
    riautenticazioni.add(password);
  }

  @override
  Future<void> signOut() async {
    uscite++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CancellazioneFinta implements AccountDeletionService {
  _CancellazioneFinta({this.erroreRichiesta});

  final Object? erroreRichiesta;
  int richieste = 0;

  @override
  Future<EsitoRichiestaCancellazione> chiediCancellazione() async {
    richieste++;
    if (erroreRichiesta != null) throw erroreRichiesta!;
    return const EsitoRichiestaCancellazione(giaRichiesta: false, giorni: 30);
  }

  @override
  Future<bool> annullaCancellazione() async => false;
}

class _PermessoFinto implements NotificationPermissionService {
  @override
  Future<NotificationPermission> current() async =>
      NotificationPermission.concesso;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreferenzeFinte implements NotificationPreferencesService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CoordinatoreFinto implements NotificationsCoordinator {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RapportiCrashFinti implements ControlloRapportiCrash {
  @override
  Future<bool> attivi() async => true;

  @override
  Future<void> imposta(bool attivi) async {}
}

// --- harness delle callable ---

class _FunctionsFinte implements FirebaseFunctions {
  _FunctionsFinte(this.risposte);

  final Map<String, Map<String, dynamic>> risposte;
  final chiamate = <(String, Object?)>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _CallableFinta(name, this);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CallableFinta implements HttpsCallable {
  _CallableFinta(this.nome, this.functions);

  final String nome;
  final _FunctionsFinte functions;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    functions.chiamate.add((nome, parameters));
    final risposta = functions.risposte[nome];
    if (risposta == null) fail('callable inattesa: $nome');
    return _RisultatoFinto<T>(risposta as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RisultatoFinto<T> implements HttpsCallableResult<T> {
  _RisultatoFinto(this.data);

  @override
  final T data;
}
