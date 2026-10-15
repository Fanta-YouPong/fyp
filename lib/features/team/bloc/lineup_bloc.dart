import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/player_model.dart';
import '../models/lineup_draft.dart';
import '../models/rimossi_dalla_rosa.dart';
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
    on<ReorderPanchinaNelBlocco>(_onReorderPanchinaNelBlocco);
    on<ScambiaPanchinaro>(_onScambiaPanchinaro);
    on<SaveLineup>(_onSaveLineup);
  }

  Future<void> _onLoadLineup(
    LoadLineup event,
    Emitter<LineupState> emit,
  ) async {
    emit(const LineupLoading());
    try {
      final roster = await _lineupService.getRosterPlayers(event.uid);
      final saved = await _lineupService.getCurrentLineup(event.uid);

      // Ricostruiamo l'ultima formazione salvata dalla rosa, mantenendo l'ordine
      // della panchina e scartando ogni id non più presente in rosa (#126: un
      // atleta fuori rosa non compare mai come titolare). Gli scarti, uniti a
      // quelli dichiarati dal server, diventano l'avviso per l'utente.
      final riconciliata = riconciliaFormazione(
        roster: roster,
        titolariIds: saved?.titolari ?? const [],
        panchinaIds: saved?.panchina ?? const [],
        dalServer: saved?.rimossiDallaRosa,
      );
      final rimossi = riconciliata.rimossi;

      emit(
        LineupActive(
          draft: LineupDraft(
            roster: roster,
            titolari: riconciliata.titolari,
            panchina: riconciliata.panchina,
          ),
          avvisoRimossi: rimossi == null ? null : await _avviso(rimossi),
        ),
      );
    } catch (e) {
      emit(LineupError(e.toString()));
    }
  }

  void _onMoveToTitolari(
    MovePlayerToTitolari event,
    Emitter<LineupState> emit,
  ) {
    // BLK-07: durante il salvataggio il draft e' congelato. Prima questi
    // handler giravano su pipeline separate senza guardare saveStatus, quindi
    // restavano liberi di modificare la formazione mentre la write era in
    // volo, e il server confermava un payload diverso da quello mostrato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;
    if (s.draft.titolari.contains(event.player)) return;
    if (s.draft.titolari.length >= FypRules.totalTitolari) {
      emit(
        LineupActive(
          draft: s.draft,
          errorMessage:
              'Hai già ${FypRules.totalTitolari} titolari. Liberane uno prima.',
        ),
      );
      return;
    }
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.titolari)));
  }

  void _onMoveToPanchina(
    MovePlayerToPanchina event,
    Emitter<LineupState> emit,
  ) {
    // BLK-07: durante il salvataggio il draft e' congelato. Prima questi
    // handler giravano su pipeline separate senza guardare saveStatus, quindi
    // restavano liberi di modificare la formazione mentre la write era in
    // volo, e il server confermava un payload diverso da quello mostrato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;
    if (s.draft.panchina.contains(event.player)) return;
    if (s.draft.panchina.length >= FypRules.maxPanchina) {
      emit(
        LineupActive(
          draft: s.draft,
          errorMessage: 'Panchina piena (max ${FypRules.maxPanchina}).',
        ),
      );
      return;
    }
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.panchina)));
  }

  void _onMoveToRiserve(MovePlayerToRiserve event, Emitter<LineupState> emit) {
    // BLK-07: durante il salvataggio il draft e' congelato. Prima questi
    // handler giravano su pipeline separate senza guardare saveStatus, quindi
    // restavano liberi di modificare la formazione mentre la write era in
    // volo, e il server confermava un payload diverso da quello mostrato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;
    emit(LineupActive(draft: _moveTo(s.draft, event.player, _Bucket.riserve)));
  }

  void _onReorderPanchina(ReorderPanchina event, Emitter<LineupState> emit) {
    // BLK-07: durante il salvataggio il draft e' congelato. Prima questi
    // handler giravano su pipeline separate senza guardare saveStatus, quindi
    // restavano liberi di modificare la formazione mentre la write era in
    // volo, e il server confermava un payload diverso da quello mostrato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;

    final newPanchina = List<PlayerModel>.from(s.draft.panchina);

    // Rimuoviamo l'elemento dalla vecchia posizione
    final player = newPanchina.removeAt(event.oldIndex);

    // Lo inseriamo nella nuova posizione (event.newIndex è già corretto grazie a onReorderItem)
    newPanchina.insert(event.newIndex, player);

    emit(LineupActive(draft: s.draft.copyWith(panchina: newPanchina)));
  }

  void _onReorderPanchinaNelBlocco(
    ReorderPanchinaNelBlocco event,
    Emitter<LineupState> emit,
  ) {
    // BLK-07: durante il salvataggio il draft e' congelato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;
    emit(
      LineupActive(
        draft: s.draft.riordinaPanchinaNelBlocco(
          event.blocco,
          event.oldIndex,
          event.newIndex,
        ),
      ),
    );
  }

  /// L'entrante occupa il posto dell'uscente nella panchina globale: se sono
  /// dello stesso blocco eredita anche la sua posizione nella catena di
  /// subentro, che è ciò che l'utente si aspetta da uno «scambio».
  void _onScambiaPanchinaro(
    ScambiaPanchinaro event,
    Emitter<LineupState> emit,
  ) {
    // BLK-07: durante il salvataggio il draft e' congelato.
    if (_saveInCorso) return;

    final s = state;
    if (s is! LineupActive) return;
    final posto = s.draft.panchina.indexOf(event.uscente);
    if (posto < 0 || s.draft.panchina.contains(event.entrante)) return;
    final panchina = List<PlayerModel>.from(s.draft.panchina)
      ..[posto] = event.entrante;
    final titolari = List<PlayerModel>.from(s.draft.titolari)
      ..remove(event.entrante);
    emit(
      LineupActive(
        draft: s.draft.copyWith(titolari: titolari, panchina: panchina),
      ),
    );
  }

  Future<void> _onSaveLineup(
    SaveLineup event,
    Emitter<LineupState> emit,
  ) async {
    final s = state;
    if (s is! LineupActive) return;
    final draft = s.draft;

    // Guardia finale: il salvataggio resta bloccato anche se un pulsante
    // venisse abilitato per errore o un dialog invitasse a salvare quando non
    // si può — è successo davvero, vedi LineupValidation. Il messaggio dice
    // cosa manca DAVVERO invece di ripetere l'intero regolamento: ricitarlo
    // per intero lasciava all'utente il compito di capire quale pezzo
    // violasse.
    final validazione = draft.validazione;
    if (!validazione.isValida) {
      emit(
        LineupActive(
          draft: draft,
          errorMessage: validazione.riepilogo(draft.conteggi),
        ),
      );
      return;
    }

    // Il body resta interattivo: niente LineupLoading (era la causa dello
    // spinner permanente), il bottone Salva mostra lo spinner inline.
    // BLK-07: il draft è però CONGELATO finché la write è in volo — gli
    // handler di spostamento rifiutano le modifiche (vedi _saveInCorso).
    emit(LineupActive(draft: draft, saveStatus: LineupSaveStatus.saving));
    try {
      final confermata = await _lineupService.saveLineup(
        event.uid,
        draft.titolari.map((p) => p.id).toList(),
        draft.panchina.map((p) => p.id).toList(),
      );
      // Si mostra ESATTAMENTE ciò che il server dichiara di aver salvato.
      // Prima veniva riemesso `_draftCorrenteO(draft)`, cioè il draft locale
      // corrente: con una modifica avvenuta durante la chiamata, la UI
      // dichiarava salvata una formazione che il server non aveva mai visto.
      emit(
        LineupActive(
          draft: _daIdsConfermati(draft, confermata),
          saveStatus: LineupSaveStatus.success,
        ),
      );
    } catch (e) {
      // Errore di salvataggio: NON LineupError (butterebbe via il draft),
      // stessa snackbar rossa degli errori di composizione. Il service
      // rilancia Exception con messaggi già user-friendly.
      // Il draft resta quello inviato: essendo congelato non può essere
      // cambiato nel frattempo, quindi l'utente ritrova ciò che ha tentato
      // di salvare e può riprovare.
      emit(
        LineupActive(
          draft: draft,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  /// Dà un nome agli atleti tolti, che per definizione non sono più nella
  /// rosa già caricata. Un'anagrafica irraggiungibile non deve far fallire il
  /// caricamento della formazione: l'avviso resta, con un nome neutro.
  Future<AvvisoRimossi> _avviso(RimossiDallaRosa rimossi) async {
    var nomi = <String, String>{};
    try {
      final atleti = await _lineupService.getPlayersByIds([
        ...rimossi.titolari,
        ...rimossi.panchina,
      ]);
      nomi = {for (final p in atleti) p.id: p.nome};
    } catch (_) {
      // Si ripiega sul nome neutro qui sotto.
    }
    List<String> nomina(List<String> ids) =>
        ids.map((id) => nomi[id] ?? kNomeAtletaSconosciuto).toList();
    return AvvisoRimossi(
      titolari: nomina(rimossi.titolari),
      panchina: nomina(rimossi.panchina),
      chiave: rimossi.chiave,
    );
  }

  /// Vero mentre una write è in volo: il draft non deve cambiare.
  bool get _saveInCorso {
    final s = state;
    return s is LineupActive && s.saveStatus == LineupSaveStatus.saving;
  }

  /// Ricostruisce il draft dagli id confermati dal server, riusando gli
  /// oggetti giocatore già in rosa. Un id sconosciuto viene scartato invece
  /// di far fallire la ricostruzione.
  LineupDraft _daIdsConfermati(
    LineupDraft draft,
    ({List<String> titolari, List<String> panchina}) confermata,
  ) {
    final byId = {for (final p in draft.roster) p.id: p};
    List<PlayerModel> risolvi(List<String> ids) =>
        ids.map((id) => byId[id]).whereType<PlayerModel>().toList();

    final titolari = risolvi(confermata.titolari);
    final panchina = risolvi(confermata.panchina);
    // Se il server ha risposto con qualcosa di irricostruibile si conserva il
    // draft inviato, che è comunque il payload della write andata a buon fine.
    if (titolari.length != confermata.titolari.length ||
        panchina.length != confermata.panchina.length) {
      return draft;
    }
    return draft.copyWith(titolari: titolari, panchina: panchina);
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
