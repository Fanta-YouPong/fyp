import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/classifica_entry.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/features/leaderboard/bloc/leaderboard_bloc.dart';
import 'package:fyp/features/leaderboard/bloc/leaderboard_event.dart';
import 'package:fyp/features/leaderboard/bloc/leaderboard_state.dart';
import 'package:fyp/features/leaderboard/services/leaderboard_service.dart';

FantagiornataModel _g(String id, int numero) => FantagiornataModel(
  id: id,
  numero: numero,
  stato: StatoGiornata.calcolata,
  dataInizio: DateTime(2026, 7, numero),
);

const _e1 = ClassificaEntry(uid: 'u1', rank: 1, punti: 80, username: 'Alice');
const _e2 = ClassificaEntry(uid: 'u2', rank: 2, punti: 70, username: 'Bob');

/// Fake che non tocca Firestore: classifiche predefinite per id e
/// contatori delle chiamate per verificare la cache del bloc.
class FakeLeaderboardService implements LeaderboardService {
  FakeLeaderboardService({
    this.giornate = const [],
    this.classifiche = const {},
  });

  /// Mutabile: serve a simulare una giornata pubblicata mentre l'app è
  /// aperta, il caso che teneva la Classifica ferma su "non disponibile".
  List<FantagiornataModel> giornate;

  /// id → risultato; id ASSENTE dalla mappa ⇒ classifica inesistente
  /// (getClassifica restituisce null, come le entries vuote).
  final Map<String, ClassificaResult> classifiche;

  Completer<ClassificaResult?>? response;

  final chiamate = <String, int>{};

  @override
  Future<List<FantagiornataModel>> getGiornateCalcolate() async => giornate;

  @override
  Future<ClassificaResult?> getClassifica(
    String classificaId,
    String currentUserId,
  ) async {
    chiamate[classificaId] = (chiamate[classificaId] ?? 0) + 1;
    return response == null
        ? classifiche[classificaId]
        : await response!.future;
  }

  @override
  Future<int?> getGeneraleRank(String uid) async => null;

  @override
  Future<int?> getRank(String classificaId, String uid) async => null;
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Attende lo stato Ready in cui [tabId] è caricata (in cache o in errore)
/// e non più in caricamento.
Future<LeaderboardReady> _readyCon(LeaderboardBloc bloc, String tabId) async {
  final s = await bloc.stream.firstWhere(
    (s) =>
        s is LeaderboardReady &&
        !s.loadingTabs.contains(tabId) &&
        (s.cache.containsKey(tabId) || s.errori.containsKey(tabId)),
  );
  return s as LeaderboardReady;
}

void main() {
  final giornate = [_g('g1', 1), _g('g2', 2)];
  const generale = ClassificaResult(entries: [_e1, _e2], troncata: false);
  const giornaliera = ClassificaResult(entries: [_e2, _e1], troncata: false);

  test('refresh keeps cached rankings during loading and failure', () async {
    final service = FakeLeaderboardService(
      giornate: giornate,
      classifiche: const {'generale': generale},
    );
    final bloc = LeaderboardBloc(service)..add(LoadLeaderboard('u1'));
    await _readyCon(bloc, 'generale');
    service.response = Completer<ClassificaResult?>();
    bloc.add(RefreshClassifica());
    await _settle();
    final pending = bloc.state as LeaderboardReady;
    expect(pending.loadingTabs, contains('generale'));
    expect(pending.cache['generale']!.classifica, same(generale));
    service.response!.completeError(Exception('offline'));
    await _settle();
    final failed = bloc.state as LeaderboardReady;
    expect(failed.cache['generale']!.classifica, same(generale));
    expect(failed.errori, contains('generale'));
    await bloc.close();
  });

  test(
    'refresh discovers rankings published while the page was closed',
    () async {
      final service = FakeLeaderboardService(
        classifiche: const {'generale': generale},
      );
      final bloc = LeaderboardBloc(service)..add(LoadLeaderboard('u1'));
      await bloc.stream.firstWhere((s) => s is LeaderboardChiusa);
      service.giornate = giornate;
      final ready = _readyCon(bloc, 'generale');
      bloc.add(RefreshClassifica());
      expect((await ready).cache['generale']!.classifica, same(generale));
      await bloc.close();
    },
  );

  test('Load: chip dalle giornate calcolate, generale dalle entries', () async {
    final service = FakeLeaderboardService(
      giornate: giornate,
      classifiche: const {'generale': generale},
    );
    final bloc = LeaderboardBloc(service);
    bloc.add(LoadLeaderboard('u1'));

    final s = await _readyCon(bloc, 'generale');
    expect(s.giornate.map((g) => g.id), ['g1', 'g2']);
    expect(s.selectedTab, 'generale');
    final tab = s.cache['generale']!;
    expect(tab.classifica.entries.map((e) => e.uid), ['u1', 'u2']);
    await bloc.close();
  });

  test(
    'nessuna giornata calcolata ⇒ Classifica CHIUSA (niente mock)',
    () async {
      final service = FakeLeaderboardService(giornate: const []);
      final bloc = LeaderboardBloc(service);
      bloc.add(LoadLeaderboard('u1'));

      final s = await bloc.stream.firstWhere((s) => s is! LeaderboardLoading);
      expect(s, isA<LeaderboardChiusa>());
      expect(service.chiamate, isEmpty, reason: 'nessuna lettura classifica');
      await bloc.close();
    },
  );

  test(
    'cache per chip: tornare su una chip NON richiama il servizio',
    () async {
      final service = FakeLeaderboardService(
        giornate: giornate,
        classifiche: const {'generale': generale, 'g1': giornaliera},
      );
      final bloc = LeaderboardBloc(service);
      bloc.add(LoadLeaderboard('u1'));
      await _readyCon(bloc, 'generale');

      bloc.add(SelectClassifica('g1'));
      final s = await _readyCon(bloc, 'g1');
      expect(s.selectedTab, 'g1');
      expect(s.cache['g1']!.classifica.entries.first.uid, 'u2');

      bloc.add(SelectClassifica('generale'));
      await _settle();
      expect((bloc.state as LeaderboardReady).selectedTab, 'generale');
      expect(
        service.chiamate['generale'],
        1,
        reason: 'cache hit: nessuna seconda chiamata',
      );
      await bloc.close();
    },
  );

  test('giornata non ancora disponibile: errore SOLO su quella chip', () async {
    final service = FakeLeaderboardService(
      giornate: giornate,
      classifiche: const {'generale': generale},
    );
    final bloc = LeaderboardBloc(service);
    bloc.add(LoadLeaderboard('u1'));
    await _readyCon(bloc, 'generale');

    bloc.add(SelectClassifica('g1'));
    final s = await _readyCon(bloc, 'g1');
    expect(s.errori['g1'], contains('non ancora disponibile'));
    expect(
      s.cache.containsKey('generale'),
      isTrue,
      reason: 'la generale già caricata resta intatta',
    );
    await bloc.close();
  });

  test('Refresh: ricarica la chip corrente conservando la cache', () async {
    final service = FakeLeaderboardService(
      giornate: giornate,
      classifiche: const {'generale': generale},
    );
    final bloc = LeaderboardBloc(service);
    bloc.add(LoadLeaderboard('u1'));
    await _readyCon(bloc, 'generale');
    expect(service.chiamate['generale'], 1);

    bloc.add(RefreshClassifica());
    await _settle();
    expect(service.chiamate['generale'], 2);
    expect((bloc.state as LeaderboardReady).cache['generale'], isNotNull);
    await bloc.close();
  });

  test(
    'da CHIUSA un nuovo LoadLeaderboard apre la Classifica appena pubblicata',
    () async {
      // Il difetto della beta del 25/07: la Classifica vive in un ramo di
      // StatefulShellRoute, il bloc non viene mai ricreato, e chi l'aveva
      // aperta durante la giornata restava su "non ancora disponibile" anche
      // ore dopo la publish. Ora lo stato chiuso sa riprovare.
      final service = FakeLeaderboardService(
        giornate: const [],
        classifiche: const {'generale': generale},
      );
      final bloc = LeaderboardBloc(service);
      bloc.add(LoadLeaderboard('u1'));
      expect(
        await bloc.stream.firstWhere((s) => s is! LeaderboardLoading),
        isA<LeaderboardChiusa>(),
      );

      // La pipeline pubblica la giornata mentre l'app è aperta.
      service.giornate = giornate;
      bloc.add(LoadLeaderboard('u1'));
      final ready = await _readyCon(bloc, 'generale');

      expect(ready.giornate, giornate);
      expect(ready.cache['generale'], isNotNull);
      await bloc.close();
    },
  );

  test('Refresh rilegge anche l\'elenco delle giornate calcolate', () async {
    final service = FakeLeaderboardService(
      giornate: [_g('g1', 1)],
      classifiche: const {'generale': generale},
    );
    final bloc = LeaderboardBloc(service);
    bloc.add(LoadLeaderboard('u1'));
    await _readyCon(bloc, 'generale');
    expect((bloc.state as LeaderboardReady).giornate, hasLength(1));

    service.giornate = giornate; // g2 pubblicata nel frattempo
    bloc.add(RefreshClassifica());
    await _settle();

    expect((bloc.state as LeaderboardReady).giornate, hasLength(2));
    await bloc.close();
  });
}
