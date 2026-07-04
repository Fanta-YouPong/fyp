import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import '../models/lineup_draft.dart';
import '../services/lineup_service.dart';
import 'lineup_event.dart';
import 'lineup_state.dart';

enum _Bucket { titolari, panchina, riserve }

class LineupBloc extends Bloc<LineupEvent, LineupState> {
  final LineupService _lineupService;

  LineupBloc(this._lineupService) : super(const LineupLoading()) {
    on<LoadLineup>(_onLoadLineup);
    on<MovePlayerToTitolari>(_onMoveToTitolari);
    on<MovePlayerToPanchina>(_onMoveToPanchina);
    on<MovePlayerToRiserve>(_onMoveToRiserve);
    on<ReorderPanchina>(_onReorderPanchina);
    on<SaveLineup>(_onSaveLineup);
  }

  Future<void> _onLoadLineup(LoadLineup event, Emitter<LineupState> emit) async {
    emit(const LineupLoading());
    try {
      final roster = await _lineupService.getRosterPlayers(event.uid);
      final saved = await _lineupService.getSavedLineup(event.uid);

      // Ricostruiamo l'ultima formazione salvata dalla rosa, mantenendo l'ordine
      // della panchina e scartando eventuali id non più presenti in rosa.
      List<PlayerModel> titolari = const [];
      List<PlayerModel> panchina = const [];
      if (saved != null) {
        final byId = {for (final p in roster) p.id: p};
        titolari = saved.titolari.map((id) => byId[id]).whereType<PlayerModel>().toList();
        panchina = saved.panchina.map((id) => byId[id]).whereType<PlayerModel>().toList();
      }

      emit(LineupActive(
        draft: LineupDraft(roster: roster, titolari: titolari, panchina: panchina),
      ));
    } catch (e) {
      emit(LineupError(e.toString()));
    }
  }

  void _onMoveToTitolari(MovePlayerToTitolari event, Emitter<LineupState> emit) {
    final s = state;
    if (s is! LineupActive) return;
    if (s.draft.titolari.contains(event.player)) return;
    if (s.draft.titolari.length >= FypRules.totalTitolari) {
      emit(LineupActive(
        draft: s.draft,
        errorMessage: 'Hai già ${FypRules.totalTitolari} titolari. Liberane uno prima.',
      ));
      return;
    }
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.titolari)));
  }

  void _onMoveToPanchina(MovePlayerToPanchina event, Emitter<LineupState> emit) {
    final s = state;
    if (s is! LineupActive) return;
    if (s.draft.panchina.contains(event.player)) return;
    if (s.draft.panchina.length >= FypRules.maxPanchina) {
      emit(LineupActive(
        draft: s.draft,
        errorMessage: 'Panchina piena (max ${FypRules.maxPanchina}).',
      ));
      return;
    }
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.panchina)));
  }

  void _onMoveToRiserve(MovePlayerToRiserve event, Emitter<LineupState> emit) {
    final s = state;
    if (s is! LineupActive) return;
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.riserve)));
  }

  void _onReorderPanchina(ReorderPanchina event, Emitter<LineupState> emit) {
    final s = state;
    if (s is! LineupActive) return;

    final newPanchina = List<PlayerModel>.from(s.draft.panchina);
    
    // Rimuoviamo l'elemento dalla vecchia posizione
    final player = newPanchina.removeAt(event.oldIndex);
    
    // Lo inseriamo nella nuova posizione (event.newIndex è già corretto grazie a onReorderItem)
    newPanchina.insert(event.newIndex, player);

    emit(LineupActive(draft: s.draft.copyWith(panchina: newPanchina)));
  }

  Future<void> _onSaveLineup(SaveLineup event, Emitter<LineupState> emit) async {
    final s = state;
    if (s is! LineupActive) return;
    final draft = s.draft;

    if (!draft.isLineupValid) {
      emit(LineupActive(
        draft: draft,
        errorMessage:
            'Formazione non valida: ${FypRules.totalTitolari} titolari '
            '(${FypRules.titolariCat12} di 1ª/2ª + ${FypRules.titolariCat34} di 3ª/4ª) '
            'e ${FypRules.maxPanchina} in panchina.',
      ));
      return;
    }

    emit(const LineupLoading());
    try {
      await _lineupService.saveLineup(
        event.uid,
        draft.titolari.map((p) => p.id).toList(),
        draft.panchina.map((p) => p.id).toList(),
      );
      emit(const LineupSuccess());
    } catch (e) {
      emit(LineupError(e.toString()));
    }
  }

  /// Sposta [player] nel bucket [target], rimuovendolo dagli altri.
  /// Le riserve sono derivate, quindi "spostare a riserva" = rimuovere da titolari/panchina.
  LineupDraft _moveTo(LineupDraft draft, PlayerModel player, _Bucket target) {
    final titolari = List<PlayerModel>.from(draft.titolari)..remove(player);
    final panchina = List<PlayerModel>.from(draft.panchina)..remove(player);

    switch (target) {
      case _Bucket.titolari:
        titolari.add(player);
        break;
      case _Bucket.panchina:
        panchina.add(player);
        break;
      case _Bucket.riserve:
        break; // già rimosso da entrambi
    }
    return draft.copyWith(titolari: titolari, panchina: panchina);
  }
}
