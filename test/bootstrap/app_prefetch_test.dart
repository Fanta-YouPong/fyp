import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/router/auth_notifier.dart';
import 'package:fyp/features/bootstrap/app_prefetch.dart';
import 'package:fyp/features/bootstrap/combined_readiness.dart';

UserModel _profile({bool rosterCompletato = false, List<String>? roster}) {
  return UserModel(
    id: 'utente-1',
    email: 'test@fyp.local',
    username: 'Tester',
    teamName: 'Racchette',
    roster: roster ?? const ['p1', 'p2'],
    rosterCompletato: rosterCompletato,
    hasSeenOnboarding: true,
  );
}

PlayerModel _player(String id) => PlayerModel(
  id: id,
  nome: 'Giocatore $id',
  categoria: 1,
  rank: 1,
  prezzo: 10,
  punteggioMedio: 0,
  sesso: 'M',
  dataNascita: DateTime(2000),
  avatarUrl: '',
);

class FakeReader implements PrefetchReader {
  FakeReader({
    this.profileResult,
    this.players = const [],
    this.calendar = const [],
    this.lineup,
    this.delay = Duration.zero,
    this.profileThrows = false,
  });

  UserModel? profileResult;
  List<PlayerModel> players;
  List<FantagiornataModel> calendar;
  ({List<String> titolari, List<String> panchina})? lineup;
  Duration delay;
  bool profileThrows;

  int profileCalls = 0;
  int rosterCalls = 0;
  int catalogueCalls = 0;
  List<String>? lastRosterIds;

  @override
  Future<UserModel?> profile(String uid) async {
    profileCalls++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (profileThrows) throw StateError('rete assente');
    return profileResult;
  }

  @override
  Future<List<PlayerModel>> rosterPlayers(List<String> ids) async {
    rosterCalls++;
    lastRosterIds = ids;
    return players;
  }

  @override
  Future<List<FantagiornataModel>> giornate() async => calendar;

  @override
  Future<({List<String> titolari, List<String> panchina})?> savedLineup(
    String uid,
  ) async => lineup;

  @override
  Future<void> warmMarketCatalogue() async => catalogueCalls++;
}

void main() {
  group('prefetch', () {
    test(
      'utente non autenticato: pronto subito, nessun dato, nessuna lettura',
      () async {
        final reader = FakeReader();
        final prefetch = AppPrefetch(
          uidStream: Stream.value(null),
          reader: reader,
        );

        await pumpEventQueue();

        expect(prefetch.initialized, isTrue);
        expect(prefetch.data, isNull);
        expect(reader.profileCalls, 0);

        prefetch.dispose();
      },
    );

    test('raccoglie profilo, rosa, calendario e formazione', () async {
      final reader = FakeReader(
        profileResult: _profile(),
        players: [_player('p1'), _player('p2')],
        lineup: (titolari: const ['p1'], panchina: const ['p2']),
      );
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
      );

      await pumpEventQueue();

      expect(prefetch.initialized, isTrue);
      expect(prefetch.data!.profile!.username, 'Tester');
      expect(prefetch.data!.rosterPlayers, hasLength(2));
      expect(prefetch.data!.savedLineup!.titolari, ['p1']);
      // La rosa si legge con gli id presi dal profilo, non a tentoni.
      expect(reader.lastRosterIds, ['p1', 'p2']);

      prefetch.dispose();
    });

    test('legge il profilo una sola volta per utente', () async {
      final reader = FakeReader(profileResult: _profile());
      final uids = StreamController<String?>();
      final prefetch = AppPrefetch(uidStream: uids.stream, reader: reader);

      uids.add('utente-1');
      await pumpEventQueue();
      uids.add('utente-1');
      await pumpEventQueue();

      expect(reader.profileCalls, 1);

      await uids.close();
      prefetch.dispose();
    });
  });

  group('il prefetch non trattiene mai il loader', () {
    test('oltre il budget si prosegue coi dati parziali', () async {
      final reader = FakeReader(
        profileResult: _profile(),
        delay: const Duration(milliseconds: 200),
      );
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
        budget: const Duration(milliseconds: 40),
      );

      await Future<void>.delayed(const Duration(milliseconds: 120));
      await pumpEventQueue();

      expect(
        prefetch.initialized,
        isTrue,
        reason: 'non deve restare in attesa',
      );
      expect(prefetch.data, isNotNull);
      expect(prefetch.data!.profile, isNull, reason: 'dati parziali');

      prefetch.dispose();
    });

    test('una lettura fallita non blocca l\'avvio', () async {
      final reader = FakeReader(profileThrows: true);
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
      );

      await pumpEventQueue();

      expect(prefetch.initialized, isTrue);
      expect(prefetch.data!.profile, isNull);

      prefetch.dispose();
    });
  });

  group('catalogo del mercato', () {
    test('si riscalda a rosa incompleta', () async {
      final reader = FakeReader(
        profileResult: _profile(rosterCompletato: false),
      );
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
      );

      await pumpEventQueue();

      expect(reader.catalogueCalls, 1);
      prefetch.dispose();
    });

    test('NON si riscalda a rosa completa: sono ~1.400 letture', () async {
      final reader = FakeReader(
        profileResult: _profile(rosterCompletato: true),
      );
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
      );

      await pumpEventQueue();

      expect(reader.catalogueCalls, 0);
      prefetch.dispose();
    });

    test('non fa parte dell\'attesa', () async {
      // Anche se il catalogo non arrivasse mai, initialized è già vero.
      final reader = FakeReader(profileResult: _profile());
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: reader,
      );

      await pumpEventQueue();

      expect(prefetch.initialized, isTrue);
      prefetch.dispose();
    });
  });

  group('prontezza combinata', () {
    test('è pronta solo quando lo sono tutte le parti', () async {
      final auth = AuthNotifier(
        uidStream: Stream.value('utente-1'),
        readProfileState: (_) async => StatoProfilo.pronto,
      );
      final slow = Completer<UserModel?>();
      final prefetch = AppPrefetch(
        uidStream: Stream.value('utente-1'),
        reader: _CompleterReader(slow),
        budget: const Duration(seconds: 5),
      );
      final combined = CombinedReadiness([auth, prefetch]);

      await pumpEventQueue();
      expect(auth.initialized, isTrue);
      expect(combined.initialized, isFalse, reason: 'il prefetch è indietro');

      slow.complete(_profile());
      await pumpEventQueue();

      expect(combined.initialized, isTrue);

      combined.dispose();
      prefetch.dispose();
      auth.dispose();
    });

    test('notifica quando cambia una qualsiasi parte', () async {
      final auth = AuthNotifier(
        uidStream: Stream.value(null),
        readProfileState: (_) async => StatoProfilo.pronto,
      );
      final prefetch = AppPrefetch(
        uidStream: Stream.value(null),
        reader: FakeReader(),
      );
      final combined = CombinedReadiness([auth, prefetch]);

      var notifications = 0;
      combined.addListener(() => notifications++);

      await pumpEventQueue();

      expect(notifications, greaterThan(0));
      expect(combined.initialized, isTrue);

      combined.dispose();
      prefetch.dispose();
      auth.dispose();
    });
  });

  group('PrefetchScope', () {
    testWidgets('senza scope i consumatori restano usabili', (tester) async {
      PrefetchedData? seen;
      var built = false;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            seen = PrefetchScope.maybeOf(context);
            built = true;
            return const SizedBox();
          },
        ),
      );

      expect(built, isTrue);
      expect(seen, isNull);
    });

    testWidgets('espone i dati ai discendenti', (tester) async {
      PrefetchedData? seen;
      await tester.pumpWidget(
        PrefetchScope(
          data: PrefetchedData(profile: _profile()),
          child: Builder(
            builder: (context) {
              seen = PrefetchScope.maybeOf(context);
              return const SizedBox();
            },
          ),
        ),
      );

      expect(seen!.profile!.username, 'Tester');
    });
  });
}

class _CompleterReader extends FakeReader {
  _CompleterReader(this.gate);

  final Completer<UserModel?> gate;

  @override
  Future<UserModel?> profile(String uid) => gate.future;
}
