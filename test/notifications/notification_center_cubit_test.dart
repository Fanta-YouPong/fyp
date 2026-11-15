import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/notifications/bloc/notification_center_cubit.dart';
import 'package:fyp/features/notifications/models/app_notification.dart';
import 'package:fyp/features/notifications/models/notification_type.dart';
import 'package:fyp/features/notifications/services/notification_repository.dart';

// Il cursore è opaco (Object?): un sentinella qualsiasi non-null basta, il fake
// repo lo ignora.
const _cursore = 'cursore-opaco';

AppNotification _n(String id, int ms, {bool read = false}) => AppNotification(
  id: id,
  type: NotificationType.generico,
  title: 'N$id',
  body: '',
  createdAt: DateTime.fromMillisecondsSinceEpoch(ms),
  isRead: read,
);

/// Fake in-memory: la prima pagina è un controller (realtime), le successive
/// sono servite da una coda. Non tocca Firestore (metodi pubblici sovrascritti).
class _FakeRepo extends NotificationRepository {
  _FakeRepo();

  final _controller = StreamController<NotificationPage>.broadcast();
  final List<NotificationPage> _prossime = [];
  final List<String> letteSingole = [];
  int segnaTutteChiamate = 0;
  int pagineRichieste = 0;
  bool rifiutaLettura = false;
  bool rifiutaTutte = false;
  bool rifiutaPagina = false;
  Completer<NotificationPage>? paginaInAttesa;

  void emettiPrimaPagina(NotificationPage p) => _controller.add(p);
  void accodaPagina(NotificationPage p) => _prossime.add(p);

  @override
  Stream<NotificationPage> primaPaginaStream(String uid) => _controller.stream;

  @override
  Future<NotificationPage> caricaPaginaSuccessiva(String uid, dopo) async {
    pagineRichieste++;
    if (rifiutaPagina) throw StateError('pagina non disponibile');
    if (paginaInAttesa != null) return paginaInAttesa!.future;
    if (_prossime.isEmpty) {
      return const NotificationPage(items: [], lastDoc: null, hasMore: false);
    }
    return _prossime.removeAt(0);
  }

  @override
  Future<void> segnaLetta(String uid, String id) async {
    if (rifiutaLettura) throw StateError('scrittura rifiutata');
    letteSingole.add(id);
  }

  @override
  Future<void> segnaTutteLette(String uid) async {
    segnaTutteChiamate++;
    if (rifiutaTutte) throw StateError('scrittura rifiutata');
  }

  Future<void> chiudi() => _controller.close();
}

// lastDoc è un cursore opaco: quando ci sono item forniamo un doc fittizio
// non-null (serve al cubit per poter chiedere la pagina successiva).
NotificationPage _page(List<AppNotification> items, {bool hasMore = false}) =>
    NotificationPage(
      items: items,
      lastDoc: items.isEmpty ? null : _cursore,
      hasMore: hasMore,
    );

void main() {
  test('segna tutte oltre il primo lotto Firestore', () async {
    final firestore = FakeFirebaseFirestore();
    final notifications = firestore.collection('users/u/notifications');
    for (var id = 0; id < 501; id++) {
      await notifications.doc('$id').set({'isRead': false});
    }
    await NotificationRepository(firestore: firestore).segnaTutteLette('u');
    expect(
      (await notifications.where('isRead', isEqualTo: false).get()).docs,
      isEmpty,
    );
  });

  test(
    'una lettura fallita resta non letta anche fuori prima pagina',
    () async {
      final repo = _FakeRepo()..rifiutaLettura = true;
      final cubit = NotificationCenterCubit(uid: 'u', repository: repo)
        ..avvia();
      addTearDown(repo.chiudi);
      addTearDown(cubit.close);
      repo.emettiPrimaPagina(_page([_n('a', 2000)], hasMore: true));
      await Future<void>.delayed(Duration.zero);
      repo.accodaPagina(_page([_n('b', 1000)]));
      await cubit.caricaAltre();

      await cubit.segnaLetta(cubit.state.items.last);

      expect(cubit.state.items.last.isRead, isFalse);
    },
  );

  test('un errore di aggiornamento multiplo lascia riprovare', () async {
    final repo = _FakeRepo()..rifiutaTutte = true;
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(repo.chiudi);
    addTearDown(cubit.close);
    repo.emettiPrimaPagina(_page([_n('a', 2000)]));
    await Future<void>.delayed(Duration.zero);

    await cubit.segnaTutteLette();
    expect(cubit.state.items.single.isRead, isFalse);
    repo.rifiutaTutte = false;
    await cubit.segnaTutteLette();
    expect(cubit.state.items.single.isRead, isTrue);
  });

  test('una emissione realtime non sblocca una paginazione in corso', () async {
    final repo = _FakeRepo()..paginaInAttesa = Completer<NotificationPage>();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(repo.chiudi);
    addTearDown(cubit.close);
    repo.emettiPrimaPagina(_page([_n('a', 2000)], hasMore: true));
    await Future<void>.delayed(Duration.zero);
    final paging = cubit.caricaAltre();
    repo.emettiPrimaPagina(_page([_n('a', 2000, read: true)], hasMore: true));
    await Future<void>.delayed(Duration.zero);

    final retry = cubit.caricaAltre();
    repo.paginaInAttesa!.complete(_page([_n('b', 1000)]));
    await Future.wait([paging, retry]);
    expect(repo.pagineRichieste, 1);
    expect(cubit.state.items.first.isRead, isTrue);
  });

  test('una pagina successiva vuota rimuove il caricamento', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(repo.chiudi);
    addTearDown(cubit.close);
    repo.emettiPrimaPagina(_page([_n('a', 2000)], hasMore: true));
    await Future<void>.delayed(Duration.zero);

    await cubit.caricaAltre();

    expect(cubit.state.hasMore, isFalse);
  });

  test('dopo un errore di paginazione serve un retry esplicito', () async {
    final repo = _FakeRepo()..rifiutaPagina = true;
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(repo.chiudi);
    addTearDown(cubit.close);
    repo.emettiPrimaPagina(_page([_n('a', 2000)], hasMore: true));
    await Future<void>.delayed(Duration.zero);

    await cubit.caricaAltre();
    expect(cubit.state.paginationFailed, isTrue);
    expect(cubit.state.items.single.id, 'a');
    await cubit.caricaAltre();
    expect(repo.pagineRichieste, 1);

    repo.rifiutaPagina = false;
    repo.accodaPagina(_page([_n('b', 1000)]));
    await cubit.caricaAltre(riprova: true);
    expect(cubit.state.paginationFailed, isFalse);
    expect(cubit.state.items.map((item) => item.id), ['a', 'b']);
  });

  test(
    'parte in loading e passa a ready con gli item della prima pagina',
    () async {
      final repo = _FakeRepo();
      final cubit = NotificationCenterCubit(uid: 'u', repository: repo)
        ..avvia();
      addTearDown(() async {
        await cubit.close();
        await repo.chiudi();
      });

      expect(cubit.state.status, CenterStatus.loading);
      repo.emettiPrimaPagina(_page([_n('a', 3000), _n('b', 1000)]));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, CenterStatus.ready);
      expect(cubit.state.items.map((e) => e.id), ['a', 'b']);
    },
  );

  test('ordina per createdAt desc e deduplica per id', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(() async {
      await cubit.close();
      await repo.chiudi();
    });

    repo.emettiPrimaPagina(
      _page([_n('a', 1000), _n('c', 3000), _n('b', 2000)]),
    );
    await Future<void>.delayed(Duration.zero);
    // Nuova emissione realtime: arriva 'd' in cima, gli altri restano nella
    // finestra. La lista è riordinata per createdAt desc, senza doppioni.
    repo.emettiPrimaPagina(
      _page([_n('d', 4000), _n('c', 3000), _n('b', 2000), _n('a', 1000)]),
    );
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.items.map((e) => e.id), ['d', 'c', 'b', 'a']);
    // Nessun doppione di 'a' o 'c'.
    expect(cubit.state.items.where((e) => e.id == 'a'), hasLength(1));
  });

  test('caricaAltre appende senza doppioni e rispetta hasMore', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(() async {
      await cubit.close();
      await repo.chiudi();
    });

    repo.emettiPrimaPagina(
      _page([_n('a', 5000), _n('b', 4000)], hasMore: true),
    );
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.hasMore, isTrue);

    // La pagina 2 ha un overlap ('b') + un nuovo 'c'.
    repo.accodaPagina(_page([_n('b', 4000), _n('c', 3000)], hasMore: false));
    await cubit.caricaAltre();

    expect(cubit.state.items.map((e) => e.id), ['a', 'b', 'c']);
    expect(cubit.state.hasMore, isFalse);
  });

  test('segnaLetta aggiorna subito lo stato e persiste', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(() async {
      await cubit.close();
      await repo.chiudi();
    });

    repo.emettiPrimaPagina(_page([_n('a', 1000)]));
    await Future<void>.delayed(Duration.zero);

    await cubit.segnaLetta(cubit.state.items.first);
    expect(cubit.state.items.first.isRead, isTrue);
    expect(repo.letteSingole, ['a']);
  });

  test('segnaTutteLette marca tutte e chiama il repository', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(() async {
      await cubit.close();
      await repo.chiudi();
    });

    repo.emettiPrimaPagina(_page([_n('a', 2000), _n('b', 1000)]));
    await Future<void>.delayed(Duration.zero);

    await cubit.segnaTutteLette();
    expect(cubit.state.items.every((e) => e.isRead), isTrue);
    expect(repo.segnaTutteChiamate, 1);
  });

  test('lista vuota resta ready (stato vuoto)', () async {
    final repo = _FakeRepo();
    final cubit = NotificationCenterCubit(uid: 'u', repository: repo)..avvia();
    addTearDown(() async {
      await cubit.close();
      await repo.chiudi();
    });

    repo.emettiPrimaPagina(_page([]));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.status, CenterStatus.ready);
    expect(cubit.state.items, isEmpty);
  });
}
