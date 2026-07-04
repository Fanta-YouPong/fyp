import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/services/lineup_service.dart';
import 'package:fyp/features/team/bloc/lineup_bloc.dart';
import 'package:fyp/features/team/bloc/lineup_event.dart';
import 'package:fyp/features/team/bloc/lineup_state.dart';

PlayerModel _p(String id, int cat) => PlayerModel(
      id: id,
      nome: 'P$id',
      categoria: cat,
      rank: 1,
      prezzo: 10,
      punteggioMedio: 6.0,
      sesso: 'M',
      dataNascita: DateTime(2000, 1, 1),
      avatarUrl: '',
    );

/// Fake che non tocca Firestore (implementa solo l'API pubblica di LineupService).
class FakeLineupService implements LineupService {
  final List<PlayerModel> roster;
  FakeLineupService(this.roster);

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => roster;

  @override
  Future<({List<String> titolari, List<String> panchina})?> getSavedLineup(String uid) async =>
      null;

  @override
  Future<void> saveLineup(String uid, List<String> titolariIds, List<String> panchinaIds) async {}
}

void main() {
  final cat1 = [_p('a0', 1), _p('a1', 1), _p('a2', 1)];
  final cat2 = List.generate(7, (i) => _p('b$i', 2));
  final cat3 = List.generate(10, (i) => _p('c$i', 3));
  final cat4 = List.generate(5, (i) => _p('d$i', 4));
  final roster = [...cat1, ...cat2, ...cat3, ...cat4];
  final titolari = [...cat1, ...cat2.take(2), ...cat3.take(4), ...cat4.take(2)];
  final panchina = [...cat2.skip(2).take(3), ...cat3.skip(4).take(2)];

  test('LoadLineup mette tutti i giocatori tra le riserve', () async {
    final bloc = LineupBloc(FakeLineupService(roster));
    bloc.add(const LoadLineup('u'));
    final s = await bloc.stream.firstWhere((s) => s is LineupActive) as LineupActive;
    expect(s.draft.roster.length, 25);
    expect(s.draft.titolari, isEmpty);
    expect(s.draft.panchina, isEmpty);
    expect(s.draft.riserve.length, 25);
    await bloc.close();
  });

  test('il 12° titolare viene rifiutato', () async {
    final bloc = LineupBloc(FakeLineupService(roster));
    bloc.add(const LoadLineup('u'));
    await bloc.stream.firstWhere((s) => s is LineupActive);
    for (final pl in titolari) {
      bloc.add(MovePlayerToTitolari(pl));
    }
    bloc.add(MovePlayerToTitolari(cat3[4])); // 12°
    final s = await bloc.stream
        .firstWhere((s) => s is LineupActive && s.errorMessage != null) as LineupActive;
    expect(s.errorMessage, contains('11 titolari'));
    await bloc.close();
  });

  test('save di formazione valida => LineupSuccess', () async {
    final bloc = LineupBloc(FakeLineupService(roster));
    bloc.add(const LoadLineup('u'));
    await bloc.stream.firstWhere((s) => s is LineupActive);
    for (final pl in titolari) {
      bloc.add(MovePlayerToTitolari(pl));
    }
    for (final pl in panchina) {
      bloc.add(MovePlayerToPanchina(pl));
    }
    bloc.add(const SaveLineup('u'));
    final s = await bloc.stream.firstWhere((s) => s is LineupSuccess || s is LineupError);
    expect(s, isA<LineupSuccess>());
    await bloc.close();
  });

  test('save di formazione incompleta => errore', () async {
    final bloc = LineupBloc(FakeLineupService(roster));
    bloc.add(const LoadLineup('u'));
    await bloc.stream.firstWhere((s) => s is LineupActive);
    bloc.add(const SaveLineup('u')); // nessun titolare
    final s = await bloc.stream.firstWhere(
        (s) => (s is LineupActive && s.errorMessage != null) || s is LineupError) as LineupActive;
    expect(s.errorMessage, contains('non valida'));
    await bloc.close();
  });
}
