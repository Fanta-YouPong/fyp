import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_bloc.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_event.dart';
import 'package:fyp/features/leaderboard/bloc/user_detail_state.dart';
import 'package:fyp/features/leaderboard/services/user_giornata_repository.dart';

FantagiornataModel _g(String id, int n) => FantagiornataModel(
      id: id,
      numero: n,
      stato: StatoGiornata.calcolata,
      dataInizio: DateTime(2026, 7, n),
    );

/// Fake che non tocca Firestore: giornate fisse e un dettaglio per gid.
class FakeUserGiornataRepository implements UserGiornataRepository {
  FakeUserGiornataRepository({
    this.giornate = const [],
    this.perGiornata = const {},
    this.errore,
  });

  final List<FantagiornataModel> giornate;
  final Map<String, UserGiornataDetail> perGiornata;
  final Object? errore;

  final caricate = <String>[];

  @override
  Future<List<FantagiornataModel>> giornateCalcolate() async => giornate;

  @override
  Future<UserGiornataDetail> load(String uid, String gid) async {
    if (errore != null) throw errore!;
    caricate.add(gid);
    return perGiornata[gid] ??
        UserGiornataDetail(gid: gid, totale: 0, ufficio: false, assente: true);
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('nessuna giornata calcolata ⇒ stato dedicato, nessun load', () async {
    final repo = FakeUserGiornataRepository();
    final bloc = UserDetailBloc(repo, 'u1')..add(LoadUserDetail('u1'));
    final s = await bloc.stream
        .firstWhere((s) => s is! UserDetailLoading);
    expect(s, isA<UserDetailNessunaGiornata>());
    expect(repo.caricate, isEmpty);
    await bloc.close();
  });

  test('default: apre l\'ultima giornata calcolata', () async {
    final repo = FakeUserGiornataRepository(
      giornate: [_g('g1', 1), _g('g2', 2)],
      perGiornata: {
        'g2': const UserGiornataDetail(
            gid: 'g2', totale: 70.5, ufficio: false),
      },
    );
    final bloc = UserDetailBloc(repo, 'u1')..add(LoadUserDetail('u1'));
    final s = await bloc.stream.firstWhere((s) => s is UserDetailLoaded)
        as UserDetailLoaded;
    expect(s.selectedGid, 'g2');
    expect(s.detail.totale, 70.5);
    expect(s.detail.ufficio, isFalse);
    await bloc.close();
  });

  test('caso d\'ufficio propagato nel dettaglio', () async {
    final repo = FakeUserGiornataRepository(
      giornate: [_g('g1', 1)],
      perGiornata: {
        'g1': const UserGiornataDetail(
            gid: 'g1', totale: 44, ufficio: true),
      },
    );
    final bloc = UserDetailBloc(repo, 'u1')..add(LoadUserDetail('u1'));
    final s = await bloc.stream.firstWhere((s) => s is UserDetailLoaded)
        as UserDetailLoaded;
    expect(s.detail.ufficio, isTrue);
    expect(s.detail.totale, 44);
    await bloc.close();
  });

  test('cambio giornata ricarica e aggiorna il selezionato', () async {
    final repo = FakeUserGiornataRepository(
      giornate: [_g('g1', 1), _g('g2', 2)],
      perGiornata: {
        'g1': const UserGiornataDetail(gid: 'g1', totale: 60, ufficio: false),
        'g2': const UserGiornataDetail(gid: 'g2', totale: 72, ufficio: false),
      },
    );
    final bloc = UserDetailBloc(repo, 'u1')..add(LoadUserDetail('u1'));
    await bloc.stream.firstWhere((s) => s is UserDetailLoaded);

    bloc.add(ChangeUserGiornata('g1'));
    // Si attende lo stato FINALE (non l'intermedio con loadingGiornata=true,
    // che porta ancora il dettaglio della giornata precedente).
    final s = await bloc.stream.firstWhere((s) =>
            s is UserDetailLoaded &&
            s.selectedGid == 'g1' &&
            !s.loadingGiornata) as UserDetailLoaded;
    expect(s.detail.totale, 60);
    expect(s.loadingGiornata, isFalse);
    await bloc.close();
  });

  test('errore del repository ⇒ stato di errore', () async {
    final repo = FakeUserGiornataRepository(
      giornate: [_g('g1', 1)],
      errore: Exception('rete'),
    );
    final bloc = UserDetailBloc(repo, 'u1')..add(LoadUserDetail('u1'));
    final s = await bloc.stream.firstWhere((s) => s is UserDetailError)
        as UserDetailError;
    expect(s.message, contains('rete'));
    await bloc.close();
  });
}
