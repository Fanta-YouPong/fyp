import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/leaderboard_service.dart';
import 'leaderboard_event.dart';
import 'leaderboard_state.dart';

/// Classifica con chip (piano v3 B12): stessa pagina, stato parametrico
/// nel bloc. Le chip mostrano solo le giornate CALCOLATE; ogni tab è
/// cache-ata (nessuna chiamata duplicata quando si torna su una chip).
class LeaderboardBloc extends Bloc<LeaderboardEvent, LeaderboardState> {
  final LeaderboardService _service;
  String _currentUserId = '';
  int _session = 0;

  LeaderboardBloc(this._service) : super(LeaderboardLoading()) {
    on<LoadLeaderboard>(_onLoad);
    on<SelectClassifica>(_onSelect);
    on<RefreshClassifica>(_onRefresh);
  }

  Future<void> refresh() {
    final done = Completer<void>();
    add(RefreshClassifica(done));
    return done.future;
  }

  Future<void> _onLoad(
    LoadLeaderboard event,
    Emitter<LeaderboardState> emit,
  ) async {
    final session = ++_session;
    _currentUserId = event.currentUserId;
    emit(LeaderboardLoading());
    try {
      final giornate = await _service.getGiornateCalcolate();
      if (session != _session) return;
      // Nessuna giornata calcolata ⇒ Classifica CHIUSA (niente mock,
      // niente generale vuota con utenti a 0 punti).
      if (giornate.isEmpty) {
        emit(LeaderboardChiusa());
        return;
      }
      final ready = LeaderboardReady(
        giornate: giornate,
        selectedTab: 'generale',
        cache: const {},
        loadingTabs: const {},
        errori: const {},
        currentUserId: _currentUserId,
      );
      emit(ready);
      await _caricaTab(ready, 'generale', emit);
    } catch (e) {
      if (session == _session) emit(LeaderboardError(e.toString()));
    }
  }

  Future<void> _onSelect(
    SelectClassifica event,
    Emitter<LeaderboardState> emit,
  ) async {
    final s = state;
    if (s is! LeaderboardReady) return;
    final selezionato = s.copyWith(selectedTab: event.tabId);
    emit(selezionato);
    // Cache hit o caricamento già in corso: nessuna chiamata duplicata.
    if (selezionato.cache.containsKey(event.tabId) ||
        selezionato.loadingTabs.contains(event.tabId)) {
      return;
    }
    await _caricaTab(selezionato, event.tabId, emit);
  }

  Future<void> _onRefresh(
    RefreshClassifica event,
    Emitter<LeaderboardState> emit,
  ) async {
    try {
      final s = state;
      if (s is! LeaderboardReady || s.loadingTabs.contains(s.selectedTab)) {
        return;
      }
      final tab = s.selectedTab;
      final session = _session;
      emit(s.copyWith(loadingTabs: {...s.loadingTabs, tab}));
      try {
        final giornate = await _service.getGiornateCalcolate();
        final corrente = state;
        if (session != _session || corrente is! LeaderboardReady) return;
        if (giornate.isNotEmpty) emit(corrente.copyWith(giornate: giornate));
      } catch (_) {
        // Un errore sul calendario lascia disponibili le chip già caricate.
      }
      final corrente = state;
      if (session != _session || corrente is! LeaderboardReady) return;
      await _caricaTab(corrente, tab, emit);
    } finally {
      event.completed?.complete();
    }
  }

  Future<void> _caricaTab(
    LeaderboardReady base,
    String tabId,
    Emitter<LeaderboardState> emit,
  ) async {
    final session = _session;
    if (!base.loadingTabs.contains(tabId)) {
      emit(base.copyWith(loadingTabs: {...base.loadingTabs, tabId}));
    }
    try {
      final classificaId = tabId == 'generale' ? 'generale' : tabId;
      final result = await _service.getClassifica(
        classificaId,
        base.currentUserId,
      );
      if (session != _session) return;

      // In stato Ready c'è almeno una giornata calcolata: la generale è
      // sempre pubblicata. Nessun fallback su dati mock.
      if (result == null) {
        throw Exception('Classifica non ancora disponibile.');
      }
      final tab = ClassificaTab(classifica: result);

      final corrente = state;
      final aggiornato = corrente is LeaderboardReady ? corrente : base;
      emit(
        aggiornato.copyWith(
          cache: {...aggiornato.cache, tabId: tab},
          loadingTabs: {...aggiornato.loadingTabs}..remove(tabId),
          errori: {...aggiornato.errori}..remove(tabId),
        ),
      );
    } catch (e) {
      if (session != _session) return;
      final corrente = state;
      final aggiornato = corrente is LeaderboardReady ? corrente : base;
      emit(
        aggiornato.copyWith(
          loadingTabs: {...aggiornato.loadingTabs}..remove(tabId),
          errori: {...aggiornato.errori, tabId: e.toString()},
        ),
      );
    }
  }
}
