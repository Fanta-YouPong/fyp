import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/league_errors.dart';
import '../../../core/models/league_model.dart';
import '../../../core/services/leagues_service.dart';
import '../../../core/utils/error_messages.dart';

/// Validazione del nome lega, PURA e condivisa fra campo di testo e submit.
///
/// È solo UX: il server rivalida e può rifiutare per motivi che il client non
/// conosce (per esempio un filtro sui contenuti). Restituisce `null` quando va
/// bene, il motivo altrimenti.
String? validaNomeLega(String raw) {
  final nome = raw.trim();
  if (nome.isEmpty) return 'Dai un nome alla lega.';
  if (nome.length < LeagueRules.nomeMinCaratteri) {
    return 'Almeno ${LeagueRules.nomeMinCaratteri} caratteri.';
  }
  if (nome.length > LeagueRules.nomeMaxCaratteri) {
    return 'Massimo ${LeagueRules.nomeMaxCaratteri} caratteri.';
  }
  return null;
}

class CreateLeagueState extends Equatable {
  const CreateLeagueState({
    this.nome = '',
    this.mode = LeagueMode.points,
    this.inCorso = false,
    this.errore,
    this.codiceErrore,
    this.leagueIdCreata,
  });

  final String nome;
  final LeagueMode mode;
  final bool inCorso;
  final String? errore;
  final String? codiceErrore;

  /// Valorizzato SOLO a creazione riuscita: la pagina lo osserva per navigare.
  final String? leagueIdCreata;

  bool get nomeValido => validaNomeLega(nome) == null;

  /// Il pulsante è attivo solo con un nome plausibile e nessuna chiamata in
  /// volo: è la metà client della difesa contro la doppia creazione. L'altra
  /// metà — quella che conta — è l'idempotenza lato server.
  bool get puoInviare => nomeValido && !inCorso;

  CreateLeagueState copyWith({
    String? nome,
    LeagueMode? mode,
    bool? inCorso,
    String? errore,
    String? codiceErrore,
    String? leagueIdCreata,
    bool azzeraErrore = false,
  }) => CreateLeagueState(
    nome: nome ?? this.nome,
    mode: mode ?? this.mode,
    inCorso: inCorso ?? this.inCorso,
    errore: azzeraErrore ? null : (errore ?? this.errore),
    codiceErrore: azzeraErrore ? null : (codiceErrore ?? this.codiceErrore),
    leagueIdCreata: leagueIdCreata ?? this.leagueIdCreata,
  );

  @override
  List<Object?> get props => [
    nome,
    mode,
    inCorso,
    errore,
    codiceErrore,
    leagueIdCreata,
  ];
}

class CreateLeagueCubit extends Cubit<CreateLeagueState> {
  CreateLeagueCubit({required LeaguesService service})
    : _service = service,
      super(const CreateLeagueState());

  final LeaguesService _service;

  /// Identificativo del TENTATIVO, non della chiamata: si genera una volta e
  /// si riusa nei retry, così un errore di rete seguito da «Riprova» non
  /// produce due leghe (e non consuma due dei cinque slot). Cambia solo dopo
  /// un rifiuto definitivo del server, che è un tentativo nuovo a tutti gli
  /// effetti.
  String _requestId = LeaguesService.nuovoClientRequestId();

  void cambiaNome(String nome) =>
      emit(state.copyWith(nome: nome, azzeraErrore: true));

  void cambiaModalita(LeagueMode mode) =>
      emit(state.copyWith(mode: mode, azzeraErrore: true));

  Future<void> crea() async {
    if (!state.puoInviare) return;
    emit(state.copyWith(inCorso: true, azzeraErrore: true));
    try {
      final id = await _service.createLeague(
        name: state.nome,
        mode: state.mode,
        clientRequestId: _requestId,
      );
      emit(state.copyWith(inCorso: false, leagueIdCreata: id));
    } on LeagueException catch (e) {
      // Rifiuto di merito (limite raggiunto, nome non valido, abbonamento):
      // il tentativo è chiuso, il prossimo invio è un'altra cosa e merita un
      // id nuovo. Sui guasti di rete l'id resta, perché lì il retry deve
      // poter combaciare con la chiamata precedente.
      if (e.codice != null) _requestId = LeaguesService.nuovoClientRequestId();
      emit(
        state.copyWith(
          inCorso: false,
          errore: e.messaggio,
          codiceErrore: e.codice,
        ),
      );
    } catch (e) {
      emit(state.copyWith(inCorso: false, errore: friendlyError(e)));
    }
  }
}
