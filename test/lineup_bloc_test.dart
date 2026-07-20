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
/// Con [saveError] non nullo, saveLineup lancia: simula la callable che fallisce.
class FakeLineupService implements LineupService {
  final List<PlayerModel> roster;
  final Object? saveError;
  FakeLineupService(this.roster, {this.saveError});

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => roster;

  @override
  Future<({List<String> titolari, List<String> panchina})?> getSavedLineup(
    String uid,
  ) async => null;

  @override
  Future<({List<String> titolari, List<String> panchina})?> snapshotLineup(
    String uid,
    String gid,
  ) async => null;

  @override
  Stream<({List<String> titolari, List<String> panchina})?> savedLineupStream(
    String uid,
  ) => const Stream.empty();

  @override
  Future<({List<String> titolari, List<String> panchina})> saveLineup(
    String uid,
    List<String> titolariIds,
    List<String> panchinaIds,
  ) async {
    if (saveError != null) throw saveError!;
    // BLK-07: la callable ora restituisce ciò che il server ha salvato, così
    // il bloc mostra il payload confermato invece del proprio draft locale.
    return (titolari: titolariIds, panchina: panchinaIds);
  }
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
    final s =
        await bloc.stream.firstWhere((s) => s is LineupActive) as LineupActive;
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
    final s =
        await bloc.stream.firstWhere(
              (s) => s is LineupActive && s.errorMessage != null,
            )
            as LineupActive;
    expect(s.errorMessage, contains('11 titolari'));
    await bloc.close();
  });

  test(
    'save valido: saving -> success con draft preservato, mai LineupLoading',
    () async {
      final bloc = LineupBloc(FakeLineupService(roster));
      bloc.add(const LoadLineup('u'));
      await bloc.stream.firstWhere((s) => s is LineupActive);
      for (final pl in titolari) {
        bloc.add(MovePlayerToTitolari(pl));
      }
      for (final pl in panchina) {
        bloc.add(MovePlayerToPanchina(pl));
      }

      // Collettore e attesa sottoscritti PRIMA dell'add: il fake completa in
      // microtask e le emissioni andrebbero perse.
      final states = <LineupState>[];
      final sub = bloc.stream.listen(states.add);
      final done = bloc.stream.firstWhere(
        (s) => s is LineupActive && s.saveStatus == LineupSaveStatus.success,
      );
      bloc.add(const SaveLineup('u'));
      final finale = await done as LineupActive;
      await sub.cancel();

      // Regressione del bug: niente spinner full-body, niente schermata errore.
      expect(states.whereType<LineupLoading>(), isEmpty);
      expect(states.whereType<LineupError>(), isEmpty);
      // Fase intermedia "saving" visibile con i dati intatti.
      expect(
        states.any(
          (s) =>
              s is LineupActive &&
              s.saveStatus == LineupSaveStatus.saving &&
              s.draft.titolari.length == 11 &&
              s.draft.panchina.length == 5,
        ),
        isTrue,
      );
      // Stato finale: success con draft intatto (ordine panchina incluso).
      expect(finale.draft.titolari, titolari);
      expect(finale.draft.panchina, panchina);
      expect(finale.errorMessage, isNull);
      await bloc.close();
    },
  );

  test(
    'save fallito: errorMessage su LineupActive e draft preservato',
    () async {
      final bloc = LineupBloc(
        FakeLineupService(roster, saveError: Exception('boom')),
      );
      bloc.add(const LoadLineup('u'));
      await bloc.stream.firstWhere((s) => s is LineupActive);
      for (final pl in titolari) {
        bloc.add(MovePlayerToTitolari(pl));
      }
      for (final pl in panchina) {
        bloc.add(MovePlayerToPanchina(pl));
      }

      final states = <LineupState>[];
      final sub = bloc.stream.listen(states.add);
      final done = bloc.stream.firstWhere(
        (s) => s is LineupActive && s.errorMessage != null,
      );
      bloc.add(const SaveLineup('u'));
      final s = await done as LineupActive;
      await sub.cancel();

      // Il draft non salvato NON va perso in una schermata errore full-screen.
      expect(states.whereType<LineupError>(), isEmpty);
      expect(states.whereType<LineupLoading>(), isEmpty);
      expect(s.errorMessage, contains('boom'));
      expect(
        s.saveStatus,
        LineupSaveStatus.idle,
      ); // bottone riattivo per il retry
      expect(s.draft.titolari, titolari);
      expect(s.draft.panchina, panchina);
      await bloc.close();
    },
  );

  test('save di formazione incompleta => errore', () async {
    final bloc = LineupBloc(FakeLineupService(roster));
    bloc.add(const LoadLineup('u'));
    await bloc.stream.firstWhere((s) => s is LineupActive);
    bloc.add(const SaveLineup('u')); // nessun titolare
    final s =
        await bloc.stream.firstWhere(
              (s) =>
                  (s is LineupActive && s.errorMessage != null) ||
                  s is LineupError,
            )
            as LineupActive;
    // Il messaggio dice cosa manca davvero invece di ricitare il regolamento
    // per intero, che lasciava all'utente il compito di capire quale pezzo
    // stesse violando (vedi LineupValidation).
    expect(s.errorMessage, 'Mancano 11 titolari su 11.');
    // La guardia resta: nessuna write parte da una formazione incompleta.
    expect(s.saveStatus, LineupSaveStatus.idle);
    await bloc.close();
  });
}
