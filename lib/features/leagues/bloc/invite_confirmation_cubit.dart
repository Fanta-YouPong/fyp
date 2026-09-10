import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/league_errors.dart';
import '../../../core/models/league_invite.dart';
import '../../../core/services/invite_link.dart';
import '../../../core/services/leagues_service.dart';
import '../../../core/services/pending_invite_coordinator.dart';
import '../../../core/utils/error_messages.dart';

sealed class InviteConfirmationState extends Equatable {
  const InviteConfirmationState();

  @override
  List<Object?> get props => const [];
}

class InviteResolving extends InviteConfirmationState {
  const InviteResolving();
}

/// Invito irrecuperabile: token malformato, inesistente, revocato o scaduto.
/// [codice] distingue i casi per dare un messaggio onesto invece di un
/// generico «non ha funzionato».
class InviteInvalid extends InviteConfirmationState {
  const InviteInvalid(this.message, {this.codice});

  final String message;
  final String? codice;

  @override
  List<Object?> get props => [message, codice];
}

/// Guasto tecnico (rete, server): a differenza di [InviteInvalid] qui
/// «Riprova» ha senso, perché l'invito potrebbe essere sanissimo.
class InviteResolveFailed extends InviteConfirmationState {
  const InviteResolveFailed(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Invito risolto: l'anteprima è nota e `preview.viewerState` dice cosa può
/// fare chi sta guardando. Anche i casi «no» arrivano qui, perché la lega va
/// comunque mostrata: dire di no facendo vedere a cosa si sta dicendo no è
/// diverso da una schermata d'errore.
class InviteReady extends InviteConfirmationState {
  const InviteReady({
    required this.preview,
    this.joinInCorso = false,
    this.erroreJoin,
    this.codiceErroreJoin,
  });

  final LeagueInvitePreview preview;
  final bool joinInCorso;
  final String? erroreJoin;
  final String? codiceErroreJoin;

  /// Stato effettivo di chi guarda: quello dell'anteprima, sostituito dal
  /// motivo del rifiuto se il tentativo d'ingresso ne ha rivelato uno più
  /// aggiornato. È il caso reale del cinquantunesimo membro: l'anteprima
  /// diceva «puoi entrare», nel frattempo la lega si è riempita.
  ///
  /// `JOIN_CLOSED_AFTER_START` e `LEAGUE_DISSOLVED` finiscono su
  /// `leagueUnavailable`, che è ciò che il server stesso manda in anteprima
  /// per una lega avviata: quel vocabolario è chiuso dal contratto e un valore
  /// nuovo sarebbe un ramo che nessuno ha scritto. Il MOTIVO esatto non si
  /// perde — vive in [motivoChiusura], e la pagina lo mostra al posto della
  /// frase generica.
  InviteViewerState get statoEffettivo => switch (codiceErroreJoin) {
    LeagueErrorCodes.alreadyMember => InviteViewerState.alreadyMember,
    LeagueErrorCodes.leagueFull => InviteViewerState.leagueFull,
    LeagueErrorCodes.leagueLimitReached => InviteViewerState.userAtLeagueLimit,
    LeagueErrorCodes.entitlementMissing => InviteViewerState.entitlementMissing,
    LeagueErrorCodes.leagueUnavailable => InviteViewerState.leagueUnavailable,
    LeagueErrorCodes.joinClosedAfterStart =>
      InviteViewerState.leagueUnavailable,
    LeagueErrorCodes.leagueDissolved => InviteViewerState.leagueUnavailable,
    _ => preview.viewerState,
  };

  /// Il motivo per cui questa lega è chiusa, quando il server l'ha detto.
  ///
  /// L'anteprima non lo sa: `resolveLeagueInvite` risponde `leagueUnavailable`
  /// sia per una lega archiviata sia per una la cui competizione è partita, e
  /// il contratto lo dichiara — il motivo esatto arriva dal rifiuto di
  /// `joinLeague`, che è l'unico posto in cui la decisione conta. Finché
  /// nessuno ha provato a entrare vale `null`, e la pagina dice la frase
  /// generica, che è comunque vera.
  String? get motivoChiusura => switch (codiceErroreJoin) {
    LeagueErrorCodes.joinClosedAfterStart => erroreJoin,
    LeagueErrorCodes.leagueDissolved => erroreJoin,
    _ => null,
  };

  /// Il terzo termine e' #64. `statoEffettivo` cade su
  /// `preview.viewerState` per ogni codice che non sa tradurre, e
  /// `RATE_LIMITED` e `USER_BLOCKED` non sono nel vocabolario chiuso di
  /// [InviteViewerState] — quindi senza questa riga la lega resta
  /// «joinable», il pulsante «Entra» resta attivo e premerlo di nuovo
  /// allunga la finestra del limite di frequenza invece di entrare.
  ///
  /// Non si aggiunge un valore all'enum: quel vocabolario e' chiuso dal
  /// contratto del server e un valore in piu' sarebbe un ramo che nessuna
  /// pagina ha scritto. Il messaggio resta visibile in [erroreJoin]; e' solo
  /// l'invito a ritentare subito che sparisce.
  bool get puoEntrare =>
      statoEffettivo == InviteViewerState.joinable &&
      !joinInCorso &&
      !ritentareNonAiutaOra(codiceErroreJoin);

  InviteReady copyWith({
    bool? joinInCorso,
    String? erroreJoin,
    String? codiceErroreJoin,
    bool azzeraErrore = false,
  }) => InviteReady(
    preview: preview,
    joinInCorso: joinInCorso ?? this.joinInCorso,
    erroreJoin: azzeraErrore ? null : (erroreJoin ?? this.erroreJoin),
    codiceErroreJoin: azzeraErrore
        ? null
        : (codiceErroreJoin ?? this.codiceErroreJoin),
  );

  @override
  List<Object?> get props => [
    preview,
    joinInCorso,
    erroreJoin,
    codiceErroreJoin,
  ];
}

/// Ingresso riuscito: la pagina apre la lega.
class InviteJoined extends InviteConfirmationState {
  const InviteJoined(this.leagueId);

  final String leagueId;

  @override
  List<Object?> get props => [leagueId];
}

/// Pagina di conferma di un invito.
///
/// TUTTO quello che decide sta sul server. Qui si chiede due volte: una per
/// mostrare l'anteprima, una per entrare davvero. La seconda non si fida della
/// prima — fra le due possono passare minuti, e nel frattempo la lega può
/// riempirsi, l'invito essere revocato, l'utente entrare in una quinta lega
/// da un altro dispositivo.
class InviteConfirmationCubit extends Cubit<InviteConfirmationState> {
  InviteConfirmationCubit({
    required LeaguesService service,
    required String inviteId,
    PendingInviteCoordinator? coordinator,
  }) : _service = service,
       _inviteId = inviteId,
       _coordinator = coordinator,
       super(const InviteResolving());

  final LeaguesService _service;
  final String _inviteId;
  final PendingInviteCoordinator? _coordinator;

  String _requestId = LeaguesService.nuovoClientRequestId();

  Future<void> risolvi() async {
    emit(const InviteResolving());
    // Token malformato: si scarta senza chiamare il server. Non è pigrizia,
    // è non far aspettare l'utente per una risposta già certa.
    if (!inviteIdBenFormato(_inviteId)) {
      emit(
        InviteInvalid(
          leagueErrorMessage('not-found', null, const {
            'codice': LeagueErrorCodes.inviteInvalid,
          }),
          codice: LeagueErrorCodes.inviteInvalid,
        ),
      );
      return;
    }
    try {
      final preview = await _service.resolveInvite(_inviteId);
      emit(InviteReady(preview: preview));
    } on LeagueException catch (e) {
      // Invito rotto per SEMPRE (revocato, scaduto, inesistente) contro
      // guasto passeggero: solo il secondo merita un pulsante «Riprova».
      const definitivi = {
        LeagueErrorCodes.inviteInvalid,
        LeagueErrorCodes.inviteRevoked,
        LeagueErrorCodes.inviteExpired,
        LeagueErrorCodes.leagueUnavailable,
      };
      if (e.codice != null && definitivi.contains(e.codice)) {
        emit(InviteInvalid(e.messaggio, codice: e.codice));
      } else {
        emit(InviteResolveFailed(e.messaggio));
      }
    } catch (e) {
      emit(InviteResolveFailed(friendlyError(e)));
    }
  }

  Future<void> entra() async {
    final s = state;
    if (s is! InviteReady || !s.puoEntrare) return;
    emit(s.copyWith(joinInCorso: true, azzeraErrore: true));
    try {
      final leagueId = await _service.joinLeague(
        inviteId: _inviteId,
        clientRequestId: _requestId,
      );
      // L'invito ha fatto il suo lavoro: non deve più riaffiorare al prossimo
      // avvio né dopo un ritorno dal sito.
      await _coordinator?.consuma();
      emit(InviteJoined(leagueId.isEmpty ? s.preview.leagueId : leagueId));
    } on LeagueException catch (e) {
      // «Sei già dentro» non è un fallimento: l'invito è servito comunque, e
      // tenerlo in sospeso riporterebbe l'utente qui a ogni avvio.
      if (e.codice == LeagueErrorCodes.alreadyMember) {
        await _coordinator?.consuma();
      }
      if (e.codice != null) _requestId = LeaguesService.nuovoClientRequestId();
      final corrente = state;
      if (corrente is! InviteReady) return;
      emit(
        corrente.copyWith(
          joinInCorso: false,
          erroreJoin: e.messaggio,
          codiceErroreJoin: e.codice,
        ),
      );
    } catch (e) {
      final corrente = state;
      if (corrente is! InviteReady) return;
      emit(corrente.copyWith(joinInCorso: false, erroreJoin: friendlyError(e)));
    }
  }

  /// L'utente rinuncia: l'invito non deve riproporsi da solo.
  Future<void> rinuncia() => _coordinator?.consuma() ?? Future.value();
}
