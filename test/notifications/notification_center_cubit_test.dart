import 'dart:async';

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
  Completer<void>? writeResult;

  void emettiPrimaPagina(NotificationPage p) => _controller.add(p);
  void accodaPagina(NotificationPage p) => _prossime.add(p);

  @override
  Stream<NotificationPage> primaPaginaStream(String uid) => _controller.stream;

  @override
  Future<NotificationPage> caricaPaginaSuccessiva(String uid, dopo) async {
    if (_prossime.isEmpty) {
      return const NotificationPage(items: [], lastDoc: null, hasMore: false);
    }
    return _prossime.removeAt(0);
  }

  @override
  Future<void> segnaLetta(String uid, String id) async {
    letteSingole.add(id);
    await writeResult?.future;
  }

  @override
  Future<void> segnaTutteLette(String uid) async {
    segnaTutteChiamate++;
    await writeResult?.future;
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
  for (final all in [false, true]) {
    test(
      'failed optimistic read rolls back without losing a new notification ($all)',
      () async {
        final repo = _FakeRepo()..writeResult = Completer<void>();
        final cubit = NotificationCenterCubit(uid: 'u', repository: repo)
          ..avvia();
        repo.emettiPrimaPagina(_page([_n('a', 1000)]));
        await Future<void>.delayed(Duration.zero);
        final write = all
            ? cubit.segnaTutteLette()
            : cubit.segnaLetta(cubit.state.items.first);
        expect(cubit.state.items.first.isRead, isTrue);
        repo.emettiPrimaPagina(_page([_n('new', 2000), _n('a', 1000)]));
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.items.last.isRead, isTrue);
        repo.writeResult!.completeError(StateError('offline'));
        await write;
        expect(cubit.state.items.map((n) => n.id), ['new', 'a']);
        expect(cubit.state.items.last.isRead, isFalse);
        expect(cubit.state.errorMessage, isNotNull);
        await cubit.close();
        await repo.chiudi();
      },
    );
  }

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
