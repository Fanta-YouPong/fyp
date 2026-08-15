import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/league_model.dart';
import '../../../core/services/leagues_service.dart';
import '../../../core/utils/error_messages.dart';

sealed class MyLeaguesState extends Equatable {
  const MyLeaguesState();

  @override
  List<Object?> get props => const [];
}

class MyLeaguesLoading extends MyLeaguesState {
  const MyLeaguesLoading();
}

class MyLeaguesError extends MyLeaguesState {
  const MyLeaguesError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class MyLeaguesReady extends MyLeaguesState {
  const MyLeaguesReady(this.leghe);

  final List<LeagueMembershipSummary> leghe;

  /// Elenco vuoto: la pagina mostra lo stato vuoto con le due vie d'uscita
  /// (crea, oppure fatti invitare).
  bool get vuoto => leghe.isEmpty;

  /// Slot residui sul limite personale. Serve alla UI per dire QUANTE leghe
  /// restano invece di limitarsi a bloccare il pulsante quando è troppo tardi.
  int get slotResidui {
    final residui = LeagueRules.maxLeaguePerUtente - leghe.length;
    return residui > 0 ? residui : 0;
  }

  /// Il limite delle 5 leghe è già raggiunto (lo riverifica il server a ogni
  /// creazione e a ogni ingresso: qui si decide solo cosa mostrare).
  bool get limiteRaggiunto => slotResidui == 0;

  @override
  List<Object?> get props => [leghe];
}

/// Le leghe dell'utente, in tempo reale.
///
/// Stream e non lettura singola perché la lista cambia senza che sia l'utente
/// a cambiarla: qualcuno accetta un invito e il conteggio membri si muove, un
/// amministratore lo rimuove e la lega deve sparire. Con una `Future` la
/// pagina resterebbe a raccontare una fotografia vecchia finché non la si
/// riapre.
class MyLeaguesCubit extends Cubit<MyLeaguesState> {
  MyLeaguesCubit({required LeaguesService service, required String uid})
    : _service = service,
      _uid = uid,
      super(const MyLeaguesLoading());

  final LeaguesService _service;
  final String _uid;
  StreamSubscription<List<LeagueMembershipSummary>>? _sub;

  void avvia() {
    _sub?.cancel();
    emit(const MyLeaguesLoading());
    _sub = _service
        .myLeaguesStream(_uid)
        .listen(
          (leghe) => emit(MyLeaguesReady(leghe)),
          onError: (Object e) => emit(MyLeaguesError(friendlyError(e))),
        );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
