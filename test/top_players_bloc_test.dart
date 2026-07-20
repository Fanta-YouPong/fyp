import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/features/top_players/bloc/top_players_bloc.dart';
import 'package:fyp/features/top_players/models/top_player_row.dart';
import 'package:fyp/features/top_players/services/top_players_repository.dart';

FantagiornataModel _g(String id, int numero) => FantagiornataModel(
  id: id,
  numero: numero,
  stato: StatoGiornata.calcolata,
  dataInizio: DateTime(2026, 7, numero),
);

TopPlayerRow _row(String id, {double? voto}) => TopPlayerRow(
  id: id,
  nome: 'G$id',
  sesso: 'M',
  categoria: 2,
  prezzo: 10,
  avatarUrl: '',
  votoGiornata: voto,
);

/// Fake che non tocca Firestore: restituisce le pagine in sequenza e
/// registra le chiamate (chip/giornata/filtri) per le assertions.
class FakeTopRepo implements TopPlayersRepository {
  FakeTopRepo({
    this.giornate = const [],
    this.pages = const [],
    this.fetchError,
  });

  final List<FantagiornataModel> giornate;
  final List<TopPage> pages;
  final Object? fetchError;

  int fetchCount = 0;
  final chiamate = <({TopChip chip, String gid, TopFilters filters})>[];

  @override
  Future<List<FantagiornataModel>> giornateCalcolate() async => giornate;

  @override
  Future<TopPage> fetchPage({
    required TopChip chip,
    required String gid,
    required TopFilters filters,
    DocumentSnapshot? startAfter,
  }) async {
    if (fetchError != null) throw fetchError!;
    chiamate.add((chip: chip, gid: gid, filters: filters));
    final page =
        pages[fetchCount < pages.length ? fetchCount : pages.length - 1];
    fetchCount++;
    return page;
  }
}

/// Attende che il bloc abbia smaltito gli eventi in coda (i fake sono
/// sincroni: bastano un paio di microtask).
Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final g1 = _g('g1', 1);
  final g2 = _g('g2', 2);

  test(
    'Started senza giornate pubblicate: loaded vuoto, nessuna query',
    () async {
      final repo = FakeTopRepo();
      final bloc = TopPlayersBloc(repo);
      bloc.add(TopPlayersStarted());
      final s = await bloc.stream.firstWhere(
        (s) => s.status == TopStatus.loaded,
      );
      expect(s.rows, isEmpty);
      expect(s.giornate, isEmpty);
      expect(repo.fetchCount, 0);
      await bloc.close();
    },
  );

  test(
    'Started: default ultima giornata, chip giornata, prima pagina',
    () async {
      final repo = FakeTopRepo(
        giornate: [g1, g2],
        pages: [
          TopPage(
            rows: [_row('a', voto: 8), _row('b', voto: 7)],
            hasMore: false,
          ),
        ],
      );
      final bloc = TopPlayersBloc(repo);
      bloc.add(TopPlayersStarted());
      final s = await bloc.stream.firstWhere(
        (s) => s.status == TopStatus.loaded && s.rows.isNotEmpty,
      );
      expect(s.selectedGid, 'g2', reason: 'default: ultima pubblicata');
      expect(s.chip, TopChip.giornata);
      expect(s.tutteLeChip, isTrue);
      expect(s.rows.map((r) => r.id), ['a', 'b']);
      expect(repo.chiamate.single.gid, 'g2');
      await bloc.close();
    },
  );

  test(
    'giornata precedente: chip forzata a giornata, le altre IGNORATE',
    () async {
      final repo = FakeTopRepo(
        giornate: [g1, g2],
        pages: [
          TopPage(rows: [_row('a')], hasMore: false),
        ],
      );
      final bloc = TopPlayersBloc(repo);
      bloc.add(TopPlayersStarted());
      await bloc.stream.firstWhere(
        (s) => s.status == TopStatus.loaded && s.rows.isNotEmpty,
      );

      bloc.add(GiornataChanged('g1'));
      final s = await bloc.stream.firstWhere(
        (s) => s.status == TopStatus.loaded && s.selectedGid == 'g1',
      );
      expect(s.chip, TopChip.giornata);
      expect(s.tutteLeChip, isFalse);

      // Sulle giornate precedenti le altre chip sono nascoste: un evento
      // chip (es. arrivato in ritardo) NON deve cambiare stato né fare query.
      final fetchPrima = repo.fetchCount;
      bloc.add(ChipChanged(TopChip.media));
      await _settle();
      expect(bloc.state.chip, TopChip.giornata);
      expect(repo.fetchCount, fetchPrima);
      await bloc.close();
    },
  );

  test('ultima giornata: cambio chip ricarica con la chip nuova', () async {
    final repo = FakeTopRepo(
      giornate: [g1, g2],
      pages: [
        TopPage(rows: [_row('a')], hasMore: false),
      ],
    );
    final bloc = TopPlayersBloc(repo);
    bloc.add(TopPlayersStarted());
    await bloc.stream.firstWhere(
      (s) => s.status == TopStatus.loaded && s.rows.isNotEmpty,
    );

    bloc.add(ChipChanged(TopChip.media));
    final s = await bloc.stream.firstWhere(
      (s) => s.status == TopStatus.loaded && s.chip == TopChip.media,
    );
    expect(repo.chiamate.last.chip, TopChip.media);
    expect(s.selectedGid, 'g2');
    await bloc.close();
  });

  test('NextPage: append de-duplicato, poi hasMore=false blocca', () async {
    final repo = FakeTopRepo(
      giornate: [g2],
      pages: [
        TopPage(rows: [_row('a'), _row('b')], hasMore: true),
        // 'b' ripetuto (retry di rete): non deve comparire due volte.
        TopPage(rows: [_row('b'), _row('c')], hasMore: false),
      ],
    );
    final bloc = TopPlayersBloc(repo);
    bloc.add(TopPlayersStarted());
    await bloc.stream.firstWhere(
      (s) => s.status == TopStatus.loaded && s.rows.isNotEmpty,
    );

    bloc.add(NextPageRequested());
    final s = await bloc.stream.firstWhere(
      (s) => s.status == TopStatus.loaded && s.rows.length > 2,
    );
    expect(s.rows.map((r) => r.id), ['a', 'b', 'c']);
    expect(s.hasMore, isFalse);
    expect(repo.fetchCount, 2);

    bloc.add(NextPageRequested());
    await _settle();
    expect(
      repo.fetchCount,
      2,
      reason: 'hasMore=false: nessuna query ulteriore',
    );
    await bloc.close();
  });

  test('FiltersChanged: reset COMPLETO della paginazione', () async {
    final repo = FakeTopRepo(
      giornate: [g2],
      pages: [
        TopPage(rows: [_row('a'), _row('b')], hasMore: true),
        TopPage(rows: [_row('c')], hasMore: false),
      ],
    );
    final bloc = TopPlayersBloc(repo);
    bloc.add(TopPlayersStarted());
    await bloc.stream.firstWhere(
      (s) => s.status == TopStatus.loaded && s.rows.isNotEmpty,
    );

    bloc.add(FiltersChanged(const TopFilters(sesso: 'F')));
    // NB: subito dopo l'evento il bloc emette uno stato intermedio con i
    // filtri nuovi ma le righe vecchie: si attende la pagina RICARICATA.
    final s = await bloc.stream.firstWhere(
      (s) =>
          s.status == TopStatus.loaded &&
          s.filters.sesso == 'F' &&
          s.rows.length == 1,
    );
    expect(
      s.rows.map((r) => r.id),
      ['c'],
      reason: 'lista sostituita, non appesa alla precedente',
    );
    expect(repo.chiamate.last.filters.sesso, 'F');
    await bloc.close();
  });

  test('errore del repository: stato error con messaggio', () async {
    final repo = FakeTopRepo(
      giornate: [g2],
      fetchError: Exception('rete assente'),
    );
    final bloc = TopPlayersBloc(repo);
    bloc.add(TopPlayersStarted());
    final s = await bloc.stream.firstWhere((s) => s.status == TopStatus.error);
    expect(s.errore, contains('rete assente'));
    await bloc.close();
  });

  group('TopFilters.copyWith (setter annullabili)', () {
    test('closure assente ⇒ valore conservato; closure null ⇒ azzerato', () {
      const f = TopFilters(sesso: 'F', categoria: 2, fascia: '2.1');
      final invariato = f.copyWith(search: 'ros');
      expect(invariato.sesso, 'F');
      expect(invariato.categoria, 2);
      expect(invariato.fascia, '2.1');

      final senzaSesso = f.copyWith(sesso: () => null);
      expect(senzaSesso.sesso, isNull);
      expect(senzaSesso.categoria, 2, reason: 'gli altri campi restano');
    });

    test('hasSearch: almeno 2 caratteri utili', () {
      expect(const TopFilters(search: 'ro').hasSearch, isTrue);
      expect(const TopFilters(search: ' r ').hasSearch, isFalse);
      expect(const TopFilters().hasSearch, isFalse);
    });
  });
}
