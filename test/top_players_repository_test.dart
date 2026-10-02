import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/features/top_players/services/top_players_repository.dart';

/// fyp#123: dopo la sostituzione del listino gli atleti usciti restano in
/// `players` con `isActive: false`, e la publish scrive anche su di loro i
/// campi di ordinamento. Top player non deve mostrarli in nessuna chip.
void main() {
  const gid = 'g1';

  /// Documento `players` con tutti i campi che la publish scrive. La chiave
  /// di ordinamento è la stessa per tutte le chip: `rank` più basso = più in
  /// alto in classifica.
  Map<String, dynamic> atleta(String nome, int rank, {bool? isActive}) {
    final sk = rank.toString().padLeft(4, '0');
    return {
      'nome': nome,
      'nomeLower': nome.toLowerCase(),
      'searchTokens': ['at', 'atl', nome.toLowerCase()],
      'sesso': 'M',
      'categoria': 1,
      'prezzo': 10,
      'hasVoto': true,
      'skAcquisti': sk,
      'skSchierati': sk,
      'skMedia': sk,
      'stats': {'acquisti': 100 - rank, 'schieratiUltima': 100 - rank},
      if (isActive != null) 'isActive': isActive,
    };
  }

  Future<List<String>> tuttiGliId(
    TopPlayersRepository repo,
    TopChip chip, {
    TopFilters filters = const TopFilters(),
  }) async {
    final ids = <String>[];
    TopPage page = await repo.fetchPage(chip: chip, gid: gid, filters: filters);
    ids.addAll(page.rows.map((r) => r.id));
    while (page.hasMore) {
      page = await repo.fetchPage(
        chip: chip,
        gid: gid,
        filters: filters,
        startAfter: page.cursore,
      );
      ids.addAll(page.rows.map((r) => r.id));
    }
    return ids;
  }

  group('Top player: solo atleti attivi (fyp#123)', () {
    late FakeFirebaseFirestore db;
    late TopPlayersRepository repo;

    setUp(() async {
      db = FakeFirebaseFirestore();
      repo = TopPlayersRepository(firestore: db);
      final players = db.collection('players');
      // Il disattivato è primo in TUTTE le classifiche.
      await players
          .doc('uscito')
          .set(atleta('Atleta Uscito', 1, isActive: false));
      await players
          .doc('attivo')
          .set(atleta('Atleta Attivo', 2, isActive: true));
      // Documento senza il campo: trattato come attivo, come fa
      // PlayerModel.fromFirestore (`isActive ?? true`).
      await players.doc('senzaflag').set(atleta('Atleta Senzaflag', 3));
    });

    for (final chip in [TopChip.acquistati, TopChip.schierati, TopChip.media]) {
      test('chip ${chip.name}: il disattivato non compare', () async {
        final page = await repo.fetchPage(
          chip: chip,
          gid: gid,
          filters: const TopFilters(),
        );
        expect(page.rows.map((r) => r.id), ['attivo', 'senzaflag']);
      });
    }

    test('ricerca: il disattivato non compare', () async {
      final page = await repo.fetchPage(
        chip: TopChip.acquistati,
        gid: gid,
        filters: const TopFilters(search: 'atl'),
      );
      expect(page.rows.map((r) => r.id), ['attivo', 'senzaflag']);
    });

    test('filtro per sesso: il disattivato non compare', () async {
      final page = await repo.fetchPage(
        chip: TopChip.schierati,
        gid: gid,
        filters: const TopFilters(sesso: 'M'),
      );
      expect(page.rows.map((r) => r.id), ['attivo', 'senzaflag']);
    });
  });

  group('Top player: paginazione senza buchi con i disattivati', () {
    test(
      'un blocco intero di disattivati in testa non svuota la prima pagina',
      () async {
        final db = FakeFirebaseFirestore();
        final repo = TopPlayersRepository(firestore: db);
        final players = db.collection('players');
        const n = TopPlayersRepository.pageSize;
        // 25 disattivati in testa, poi 30 attivi.
        for (var i = 0; i < 25; i++) {
          await players.doc('off$i').set(atleta('Off $i', i, isActive: false));
        }
        for (var i = 0; i < 30; i++) {
          await players
              .doc('on${i.toString().padLeft(2, '0')}')
              .set(atleta('On $i', 100 + i, isActive: true));
        }

        final prima = await repo.fetchPage(
          chip: TopChip.acquistati,
          gid: gid,
          filters: const TopFilters(),
        );
        expect(prima.rows, hasLength(n));
        expect(prima.rows.every((r) => r.id.startsWith('on')), isTrue);
        expect(prima.hasMore, isTrue);

        final ids = await tuttiGliId(repo, TopChip.acquistati);
        expect(ids, [
          for (var i = 0; i < 30; i++) 'on${i.toString().padLeft(2, '0')}',
        ]);
      },
    );

    test(
      '1 disattivato in testa, poi esattamente 20 attivi: hasMore è false',
      () async {
        final db = FakeFirebaseFirestore();
        final repo = TopPlayersRepository(firestore: db);
        final players = db.collection('players');
        const n = TopPlayersRepository.pageSize;
        await players.doc('off').set(atleta('Off', 0, isActive: false));
        for (var i = 0; i < n; i++) {
          await players
              .doc('on${i.toString().padLeft(2, '0')}')
              .set(atleta('On $i', 100 + i, isActive: true));
        }

        final page = await repo.fetchPage(
          chip: TopChip.acquistati,
          gid: gid,
          filters: const TopFilters(),
        );
        expect(page.rows, hasLength(n));
        expect(page.hasMore, isFalse);
      },
    );
  });
}
