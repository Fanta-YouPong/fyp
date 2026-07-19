import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../models/top_player_row.dart';
import '../services/top_players_repository.dart';

// ---------------------------------------------------------------------------
// Eventi
// ---------------------------------------------------------------------------

abstract class TopPlayersEvent {}

class TopPlayersStarted extends TopPlayersEvent {}

class ChipChanged extends TopPlayersEvent {
  ChipChanged(this.chip);

  final TopChip chip;
}

class GiornataChanged extends TopPlayersEvent {
  GiornataChanged(this.gid);

  final String gid;
}

class FiltersChanged extends TopPlayersEvent {
  FiltersChanged(this.filters);

  final TopFilters filters;
}

class NextPageRequested extends TopPlayersEvent {}

class TopPlayersRefreshed extends TopPlayersEvent {}

// ---------------------------------------------------------------------------
// Stato
// ---------------------------------------------------------------------------

enum TopStatus { initial, loading, loaded, loadingMore, error }

class TopPlayersState extends Equatable {
  const TopPlayersState({
    this.status = TopStatus.initial,
    this.giornate = const [],
    this.selectedGid,
    this.chip = TopChip.giornata,
    this.filters = const TopFilters(),
    this.rows = const [],
    this.hasMore = true,
    this.errore,
  });

  final TopStatus status;
  final List<FantagiornataModel> giornate;
  final String? selectedGid;
  final TopChip chip;
  final TopFilters filters;
  final List<TopPlayerRow> rows;
  final bool hasMore;
  final String? errore;

  /// Ultima giornata pubblicata (le chip complete valgono solo qui).
  String? get ultimaGid => giornate.isEmpty ? null : giornate.last.id;

  /// Chip visibili: sull'ultima giornata tutte e 4; sulle precedenti
  /// SOLO "Migliori della giornata" (le altre NASCOSTE, non disabilitate).
  bool get tutteLeChip => selectedGid == ultimaGid;

  TopPlayersState copyWith({
    TopStatus? status,
    List<FantagiornataModel>? giornate,
    String? selectedGid,
    TopChip? chip,
    TopFilters? filters,
    List<TopPlayerRow>? rows,
    bool? hasMore,
    String? Function()? errore,
  }) {
    return TopPlayersState(
      status: status ?? this.status,
      giornate: giornate ?? this.giornate,
      selectedGid: selectedGid ?? this.selectedGid,
      chip: chip ?? this.chip,
      filters: filters ?? this.filters,
      rows: rows ?? this.rows,
      hasMore: hasMore ?? this.hasMore,
      errore: errore != null ? errore() : this.errore,
    );
  }

  @override
  List<Object?> get props => [
    status,
    giornate,
    selectedGid,
    chip,
    filters.search,
    filters.sesso,
    filters.categoria,
    filters.fascia,
    filters.soloConVoto,
    rows,
    hasMore,
    errore,
  ];
}

// ---------------------------------------------------------------------------
// Bloc
// ---------------------------------------------------------------------------

/// Pagina "Migliori giocatori" (piano v3 §12): caricamento progressivo
/// a blocchi di 20 con cursori, reset completo della paginazione a ogni
/// cambio di chip/giornata/filtro/ricerca, prevenzione delle richieste
/// duplicate (status loadingMore).
class TopPlayersBloc extends Bloc<TopPlayersEvent, TopPlayersState> {
  TopPlayersBloc(this._repo) : super(const TopPlayersState()) {
    on<TopPlayersStarted>(_onStarted);
    on<ChipChanged>(_onChip);
    on<GiornataChanged>(_onGiornata);
    on<FiltersChanged>(_onFilters);
    on<NextPageRequested>(_onNextPage);
    on<TopPlayersRefreshed>(_onRefresh);
  }

  final TopPlayersRepository _repo;
  dynamic _cursore; // DocumentSnapshot

  Future<void> _onStarted(
    TopPlayersStarted event,
    Emitter<TopPlayersState> emit,
  ) async {
    emit(state.copyWith(status: TopStatus.loading));
    try {
      final giornate = await _repo.giornateCalcolate();
      if (giornate.isEmpty) {
        emit(
          state.copyWith(
            status: TopStatus.loaded,
            giornate: giornate,
            rows: const [],
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          giornate: giornate,
          selectedGid: giornate.last.id, // default: ultima pubblicata
          chip: TopChip.giornata,
        ),
      );
      await _ricarica(emit);
    } catch (e) {
      emit(state.copyWith(status: TopStatus.error, errore: () => e.toString()));
    }
  }

  Future<void> _onChip(ChipChanged event, Emitter<TopPlayersState> emit) async {
    if (event.chip == state.chip) return;
    // Le chip diverse da "giornata" valgono solo sull'ultima pubblicata.
    if (event.chip != TopChip.giornata && !state.tutteLeChip) return;
    emit(state.copyWith(chip: event.chip));
    await _ricarica(emit);
  }

  Future<void> _onGiornata(
    GiornataChanged event,
    Emitter<TopPlayersState> emit,
  ) async {
    if (event.gid == state.selectedGid) return;
    final nuovaChip = event.gid == state.ultimaGid
        ? state.chip
        : TopChip.giornata; // sulle precedenti resta solo la giornaliera
    emit(state.copyWith(selectedGid: event.gid, chip: nuovaChip));
    await _ricarica(emit);
  }

  Future<void> _onFilters(
    FiltersChanged event,
    Emitter<TopPlayersState> emit,
  ) async {
    emit(state.copyWith(filters: event.filters));
    await _ricarica(emit);
  }

  Future<void> _onNextPage(
    NextPageRequested event,
    Emitter<TopPlayersState> emit,
  ) async {
    // Guardia anti-duplicati: una sola richiesta in volo.
    if (state.status == TopStatus.loadingMore ||
        state.status == TopStatus.loading ||
        !state.hasMore ||
        state.selectedGid == null) {
      return;
    }
    emit(state.copyWith(status: TopStatus.loadingMore));
    try {
      final page = await _repo.fetchPage(
        chip: state.chip,
        gid: state.selectedGid!,
        filters: state.filters,
        startAfter: _cursore,
      );
      _cursore = page.cursore;
      // De-dup per id in append (retry/di rete non duplicano righe).
      final visti = state.rows.map((r) => r.id).toSet();
      final nuove = page.rows.where((r) => !visti.contains(r.id)).toList();
      emit(
        state.copyWith(
          status: TopStatus.loaded,
          rows: [...state.rows, ...nuove],
          hasMore: page.hasMore,
        ),
      );
    } catch (e) {
      emit(state.copyWith(status: TopStatus.error, errore: () => e.toString()));
    }
  }

  Future<void> _onRefresh(
    TopPlayersRefreshed event,
    Emitter<TopPlayersState> emit,
  ) async {
    await _ricarica(emit);
  }

  /// Reset COMPLETO della paginazione (cursore, lista, hasMore) e primo
  /// blocco: usato a ogni cambio di chip/giornata/filtri/ricerca.
  Future<void> _ricarica(Emitter<TopPlayersState> emit) async {
    if (state.selectedGid == null) return;
    _cursore = null;
    emit(
      state.copyWith(
        status: TopStatus.loading,
        rows: const [],
        hasMore: true,
        errore: () => null,
      ),
    );
    try {
      final page = await _repo.fetchPage(
        chip: state.chip,
        gid: state.selectedGid!,
        filters: state.filters,
      );
      _cursore = page.cursore;
      emit(
        state.copyWith(
          status: TopStatus.loaded,
          rows: page.rows,
          hasMore: page.hasMore,
        ),
      );
    } catch (e) {
      emit(state.copyWith(status: TopStatus.error, errore: () => e.toString()));
    }
  }
}
