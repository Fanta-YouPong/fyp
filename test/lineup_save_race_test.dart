import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/player_model.dart';
import 'package:fyp/features/team/bloc/lineup_bloc.dart';
import 'package:fyp/features/team/bloc/lineup_event.dart';
import 'package:fyp/features/team/bloc/lineup_state.dart';
import 'package:fyp/features/team/models/rimossi_dalla_rosa.dart';
import 'package:fyp/features/team/services/lineup_service.dart';

/// BLK-07 — race fra la modifica del draft e la callable in corso.
///
/// `_onSaveLineup` catturava il draft, faceva `await saveLineup(...)` e poi
/// riemetteva `_draftCorrenteO(draft)`, cioe' deliberatamente il draft
/// LOCALE CORRENTE. Nel frattempo gli handler di spostamento
/// (MovePlayerToTitolari/Panchina/Riserve, ReorderPanchina) giravano su
/// pipeline separate e non guardavano `saveStatus`: restavano liberi di
/// modificare il draft mentre la write era in volo. La UI disabilitava solo
/// il bottone Salva.
///
/// Risultato: l'utente salva A, sposta un giocatore ottenendo B, il server
/// conferma A, e il bloc emette success mostrando B. La schermata di
/// riepilogo dichiarava salvata una formazione che il server non aveva mai
/// visto, e la divergenza restava finche' la pagina non veniva ricaricata.
void main() {
  group('BLK-07 — congelamento del draft durante il salvataggio', () {
    test(
      'gli spostamenti sono ignorati mentre il salvataggio e\' in corso',
      () async {
        final gate = Completer<void>();
        final service = _FakeLineupService(_roster, attesa: gate.future);
        final bloc = LineupBloc(service);

        await _componiFormazioneValida(bloc);
        final primaDelSalvataggio = _attivo(bloc).draft;

        bloc.add(SaveLineup('u1'));
        await _finche(
          () => _attivo(bloc).saveStatus == LineupSaveStatus.saving,
        );

        // Tentativo di modifica DURANTE la write: prima veniva accettato.
        bloc.add(MovePlayerToRiserve(primaDelSalvataggio.titolari.first));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(
          _attivo(bloc).draft.titolari,
          primaDelSalvataggio.titolari,
          reason: 'il draft non deve cambiare mentre il server sta scrivendo',
        );

        gate.complete();
        await _finche(
          () => _attivo(bloc).saveStatus == LineupSaveStatus.success,
        );
        await bloc.close();
      },
    );

    test(
      'lo stato di successo mostra il payload confermato dal server',
      () async {
        // Il server conferma un ordine di panchina DIVERSO da quello locale:
        // la UI deve mostrare quello del server, non il proprio.
        final service = _FakeLineupService(
          _roster,
          rispostaServer: (
            titolari: _idsTitolari,
            panchina: _idsPanchinaInvertita,
          ),
        );
        final bloc = LineupBloc(service);

        await _componiFormazioneValida(bloc);
        bloc.add(SaveLineup('u1'));
        await _finche(
          () => _attivo(bloc).saveStatus == LineupSaveStatus.success,
        );

        expect(
          _attivo(bloc).draft.panchina.map((p) => p.id).toList(),
          _idsPanchinaInvertita,
          reason:
              'la UI deve riflettere cio\' che il server ha davvero salvato',
        );
        await bloc.close();
      },
    );

    test('dopo il salvataggio gli spostamenti tornano possibili', () async {
      final service = _FakeLineupService(_roster);
      final bloc = LineupBloc(service);

      await _componiFormazioneValida(bloc);
      bloc.add(SaveLineup('u1'));
      await _finche(() => _attivo(bloc).saveStatus == LineupSaveStatus.success);

      final titolare = _attivo(bloc).draft.titolari.first;
      bloc.add(MovePlayerToRiserve(titolare));
      await _finche(() => !_attivo(bloc).draft.titolari.contains(titolare));

      expect(_attivo(bloc).draft.titolari.contains(titolare), isFalse);
      await bloc.close();
    });

    test('un salvataggio fallito non blocca le modifiche successive', () async {
      final service = _FakeLineupService(_roster, errore: Exception('rete ko'));
      final bloc = LineupBloc(service);

      await _componiFormazioneValida(bloc);
      bloc.add(SaveLineup('u1'));
      await _finche(() => _attivo(bloc).errorMessage != null);

      final titolare = _attivo(bloc).draft.titolari.first;
      bloc.add(MovePlayerToRiserve(titolare));
      await _finche(() => !_attivo(bloc).draft.titolari.contains(titolare));

      expect(_attivo(bloc).draft.titolari.contains(titolare), isFalse);
      await bloc.close();
    });
  });
}

// --- harness ---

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

// 5 titolari di 1ª/2ª + 6 di 3ª/4ª + 5 di panchina + riserve.
final _roster = <PlayerModel>[
  for (var i = 0; i < 5; i++) _p('a$i', 1),
  for (var i = 0; i < 6; i++) _p('b$i', 3),
  for (var i = 0; i < 5; i++) _p('c$i', 3),
  for (var i = 0; i < 9; i++) _p('d$i', 4),
];

final _idsTitolari = [
  for (var i = 0; i < 5; i++) 'a$i',
  for (var i = 0; i < 6; i++) 'b$i',
];
final _idsPanchina = [for (var i = 0; i < 5; i++) 'c$i'];
final _idsPanchinaInvertita = _idsPanchina.reversed.toList();

LineupActive _attivo(LineupBloc bloc) => bloc.state as LineupActive;

Future<void> _componiFormazioneValida(LineupBloc bloc) async {
  bloc.add(LoadLineup('u1'));
  await _finche(() => bloc.state is LineupActive);

  final byId = {for (final p in _roster) p.id: p};
  for (final id in _idsTitolari) {
    bloc.add(MovePlayerToTitolari(byId[id]!));
  }
  for (final id in _idsPanchina) {
    bloc.add(MovePlayerToPanchina(byId[id]!));
  }
  await _finche(() => _attivo(bloc).draft.isLineupValid);
}

Future<void> _finche(bool Function() condizione, {int maxAttese = 200}) async {
  for (var i = 0; i < maxAttese; i++) {
    if (condizione()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(condizione(), isTrue, reason: 'condizione non raggiunta');
}

class _FakeLineupService implements LineupService {
  _FakeLineupService(
    this.roster, {
    this.errore,
    this.attesa,
    this.rispostaServer,
  });

  final List<PlayerModel> roster;
  final Object? errore;

  /// Trattiene la callable finche' il test non la sblocca: e' la finestra in
  /// cui il vecchio codice accettava modifiche al draft.
  final Future<void>? attesa;

  /// Payload che il server dichiara di aver salvato.
  final ({List<String> titolari, List<String> panchina})? rispostaServer;

  @override
  Future<List<PlayerModel>> getRosterPlayers(String uid) async => roster;

  @override
  Future<({List<String> titolari, List<String> panchina})?> getSavedLineup(
    String uid,
  ) async => null;

  @override
  Future<FormazioneCorrente?> getCurrentLineup(String uid) async => null;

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
    if (attesa != null) await attesa;
    if (errore != null) throw errore!;
    return rispostaServer ?? (titolari: titolariIds, panchina: panchinaIds);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
