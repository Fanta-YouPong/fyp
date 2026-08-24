import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/league_errors.dart';
import '../../../core/models/league_invite.dart';
import '../../../core/models/league_model.dart';
import '../../../core/services/leagues_service.dart';
import '../../../core/utils/error_messages.dart';

sealed class LeagueDetailState extends Equatable {
  const LeagueDetailState();

  @override
  List<Object?> get props => const [];
}

class LeagueDetailLoading extends LeagueDetailState {
  const LeagueDetailLoading();
}

class LeagueDetailError extends LeagueDetailState {
  const LeagueDetailError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// La lega non è (più) leggibile: archiviata, cancellata, oppure l'utente non
/// ne fa più parte. Stato dedicato e non errore generico, perché la via
/// d'uscita è diversa: qui non ha senso «Riprova».
class LeagueDetailUnavailable extends LeagueDetailState {
  const LeagueDetailUnavailable();
}

class LeagueDetailReady extends LeagueDetailState {
  const LeagueDetailReady({
    required this.league,
    required this.membri,
    required this.currentUid,
    this.standings = const [],
    this.standingsInCorso = false,
    this.standingsErrore,
    this.invitoInCorso = false,
    this.invitoGenerato,
    this.logoInCorso = false,
    this.logoErrore,
    this.errore,
  });

  final League league;
  final List<LeagueMember> membri;
  final String currentUid;
  final List<LeagueStanding> standings;
  final bool standingsInCorso;
  final String? standingsErrore;
  final bool invitoInCorso;
  final LeagueInvite? invitoGenerato;

  /// Caricamento del logo in corso: la UI mostra l'avanzamento SOPRA il logo
  /// attuale, che resta quello buono finché il server non conferma il nuovo.
  final bool logoInCorso;

  /// Errore del solo logo, separato da [errore]: fallire un caricamento non
  /// deve far sparire un invito appena generato, e la via d'uscita è diversa
  /// (qui «Riprova» rispedisce la stessa immagine).
  final String? logoErrore;
  final String? errore;

  LeagueRole get mioRuolo => membri
      .firstWhere(
        (m) => m.uid == currentUid,
        orElse: () => const LeagueMember(uid: '', role: LeagueRole.member),
      )
      .role;

  /// Mostra o nasconde i controlli di amministrazione. Non li AUTORIZZA: ogni
  /// callable riverifica il ruolo lato server.
  bool get possoAmministrare => mioRuolo.puoAmministrare;

  /// La lega può ancora accogliere qualcuno: sotto i 50 e non archiviata.
  bool get puoInvitare => !league.piena && league.status.accettaIngressi;

  /// Rimuovere un membro è sicuro finché la competizione non è partita: dopo,
  /// toglierlo cambierebbe risultati già prodotti. In `active` il controllo
  /// non compare, e la decisione su cosa fare dopo l'avvio resta aperta.
  bool get puoRimuovereMembri =>
      possoAmministrare && league.status == LeagueStatus.forming;

  /// Posizione dell'utente nella classifica di lega, `null` se non c'è ancora.
  int? get miaPosizione {
    for (final s in standings) {
      if (s.uid == currentUid) return s.rank;
    }
    return null;
  }

  /// Scontri diretti ancora fermi: la competizione non è iniziata. Non si
  /// mostrano partite, perché non esistono.
  bool get headToHeadInFormazione =>
      league.mode == LeagueMode.headToHead &&
      league.status == LeagueStatus.forming;

  bool get requisitiHeadToHeadOk =>
      LeagueRules.headToHeadAvviabile(league.memberCount);

  LeagueDetailReady copyWith({
    League? league,
    List<LeagueMember>? membri,
    List<LeagueStanding>? standings,
    bool? standingsInCorso,
    String? standingsErrore,
    bool? invitoInCorso,
    LeagueInvite? invitoGenerato,
    bool? logoInCorso,
    String? logoErrore,
    String? errore,
    bool azzeraErrore = false,
    bool azzeraStandingsErrore = false,
    bool azzeraLogoErrore = false,
    bool azzeraInvito = false,
  }) => LeagueDetailReady(
    league: league ?? this.league,
    membri: membri ?? this.membri,
    currentUid: currentUid,
    standings: standings ?? this.standings,
    standingsInCorso: standingsInCorso ?? this.standingsInCorso,
    standingsErrore: azzeraStandingsErrore
        ? null
        : (standingsErrore ?? this.standingsErrore),
    invitoInCorso: invitoInCorso ?? this.invitoInCorso,
    invitoGenerato: azzeraInvito
        ? null
        : (invitoGenerato ?? this.invitoGenerato),
    logoInCorso: logoInCorso ?? this.logoInCorso,
    logoErrore: azzeraLogoErrore ? null : (logoErrore ?? this.logoErrore),
    errore: azzeraErrore ? null : (errore ?? this.errore),
  );

  @override
  List<Object?> get props => [
    league,
    membri,
    currentUid,
    standings,
    standingsInCorso,
    standingsErrore,
    invitoInCorso,
    invitoGenerato,
    logoInCorso,
    logoErrore,
    errore,
  ];
}

/// Dettaglio della lega: documento e membri in tempo reale, classifica su
/// richiesta.
///
/// I due stream sono uniti qui e non in due `StreamBuilder` annidati perché la
/// pagina ha bisogno di entrambi INSIEME (il ruolo viene dai membri, il conteggio
/// dalla lega) e mostrarne uno solo produrrebbe mezzo secondo di UI incoerente.
class LeagueDetailCubit extends Cubit<LeagueDetailState> {
  LeagueDetailCubit({
    required LeaguesService service,
    required String leagueId,
    required String currentUid,
  }) : _service = service,
       _leagueId = leagueId,
       _currentUid = currentUid,
       super(const LeagueDetailLoading());

  final LeaguesService _service;
  final String _leagueId;
  final String _currentUid;

  StreamSubscription<League?>? _legaSub;
  StreamSubscription<List<LeagueMember>>? _membriSub;
  StreamSubscription<Map<String, double>>? _puntiSub;

  League? _league;
  List<LeagueMember>? _membri;

  /// Punteggi correnti dei membri, tenuti VIVI dal terzo stream.
  ///
  /// Non si azzera quando cambia la composizione della lega: i punteggi di chi
  /// resta sono ancora quelli buoni, e buttarli farebbe lampeggiare «—» su
  /// tutta la classifica ogni volta che qualcuno entra. Le voci di chi è
  /// uscito restano nella mappa e semplicemente non vengono più cercate.
  Map<String, double> _punti = const {};

  /// Prima risposta dei punteggi ancora attesa: è ciò che la UI mostra come
  /// caricamento.
  bool _attesaPunti = false;

  /// Insieme di uid attualmente ascoltato. Serve a decidere quando la QUERY va
  /// rifatta — cioè solo se cambia la composizione della lega — e non quando
  /// rifare il calcolo, che ora avviene a ogni evento.
  String _firmaMembri = '';

  /// Ultima immagine scelta e identificativo del suo tentativo: sopravvivono
  /// al fallimento perché «Riprova» deve essere lo STESSO invio, non un altro.
  Uint8List? _bytesLogo;
  String? _richiestaLogo;

  /// Uscita già partita: vedi [esci].
  bool _uscitaInCorso = false;

  void avvia() {
    emit(const LeagueDetailLoading());
    _legaSub = _service.leagueStream(_leagueId).listen(
      (l) {
        if (l == null) {
          emit(const LeagueDetailUnavailable());
          return;
        }
        _league = l;
        _pubblica();
      },
      // Rules che negano la lettura ⇒ non ne fai (più) parte: è uno stato del
      // dominio, non un guasto, e va raccontato come tale.
      onError: (Object _) => emit(const LeagueDetailUnavailable()),
    );
    _membriSub = _service.membersStream(_leagueId).listen((m) {
      _membri = m;
      _pubblica();
    }, onError: (Object _) => emit(const LeagueDetailUnavailable()));
  }

  void _pubblica() {
    final l = _league;
    final m = _membri;
    if (l == null || m == null) return; // si attende l'altra metà

    // La composizione è cambiata: la query dei punteggi va rifatta, perché
    // `whereIn` porta dentro un elenco fisso di uid.
    final firma = m.map((e) => e.uid).join(',');
    if (firma != _firmaMembri) {
      _firmaMembri = firma;
      _riascoltaPunti(l, m);
    }

    final precedente = state;
    // AGGIORNARE NON È RICOMINCIARE. Lo stream porta lega e membri, e basta:
    // tutto il resto — un invito che sta partendo, un logo a metà, l'errore
    // con accanto il suo «Riprova» — appartiene a un'operazione dell'utente
    // che lo stream non sa nemmeno essere in corso.
    //
    // Ricostruire lo stato da zero azzerava quei flag: un membro che entrava
    // mentre l'invito era in volo RIABILITAVA il pulsante, e il secondo tocco
    // metteva in giro un secondo codice valido per un solo gesto. Stessa cosa
    // per il caricamento del logo, che dura secondi ed è proprio la finestra
    // in cui lo stream si muove di sicuro.
    //
    // `errore` resta invece di passaggio, ed è voluto: è la notifica una
    // tantum già consumata dalla SnackBar quando è stata emessa. Conservarla
    // la rifarebbe comparire a ogni aggiornamento dello stream. `logoErrore`
    // è l'opposto — sta scritto nella pagina accanto al comando per rimediare
    // — e per questo sopravvive.
    emit(
      precedente is LeagueDetailReady
          ? precedente.copyWith(
              league: l,
              membri: m,
              standings: _classifica(l, m),
              standingsInCorso: _attesaPunti,
              azzeraErrore: true,
            )
          : LeagueDetailReady(
              league: l,
              membri: m,
              currentUid: _currentUid,
              standings: _classifica(l, m),
              standingsInCorso: _attesaPunti,
            ),
    );
  }

  /// La classifica non è più uno stato da conservare: è una FUNZIONE dei
  /// membri correnti e dei punteggi correnti, e si ricalcola a ogni evento.
  /// Così un cambio di nome o di squadra di un membro si vede subito, senza
  /// dover far finta che sia cambiata la composizione della lega.
  List<LeagueStanding> _classifica(League l, List<LeagueMember> m) =>
      // Scontri diretti: la classifica esiste solo quando esistono i
      // risultati, e i risultati non sono ancora definiti. Nessuna tabella
      // finta, e nessuna lettura per costruirla.
      l.mode == LeagueMode.headToHead
      ? const []
      : LeaguesService.classificaDaPunti(m, _punti);

  /// (Ri)apre l'ascolto dei punteggi per l'insieme di membri corrente.
  void _riascoltaPunti(League l, List<LeagueMember> m) {
    _puntiSub?.cancel();
    _puntiSub = null;
    if (l.mode == LeagueMode.headToHead || m.isEmpty) {
      _attesaPunti = false;
      return;
    }
    _attesaPunti = true;
    _puntiSub = _service
        .puntiStream(m.map((e) => e.uid).toList(growable: false))
        .listen(_aggiornaPunti, onError: _puntiFalliti);
  }

  void _aggiornaPunti(Map<String, double> punti) {
    _punti = punti;
    _attesaPunti = false;
    final s = state;
    if (s is! LeagueDetailReady) return;
    emit(
      s.copyWith(
        standings: _classifica(s.league, s.membri),
        standingsInCorso: false,
        azzeraStandingsErrore: true,
      ),
    );
  }

  void _puntiFalliti(Object e) {
    _attesaPunti = false;
    final s = state;
    if (s is! LeagueDetailReady) return;
    // La lega resta leggibile: cade la classifica, non la pagina.
    emit(
      s.copyWith(standingsInCorso: false, standingsErrore: friendlyError(e)),
    );
  }

  /// Riapre l'ascolto dei punteggi dopo un guasto.
  ///
  /// NON azzera [_firmaMembri]: prima lo faceva, e il `_pubblica()` successivo
  /// trovava la firma diversa e rifaceva una seconda volta un lavoro appena
  /// fatto. La firma dice quale query è aperta, e qui la query è la stessa.
  void ricaricaStandings() {
    final s = state;
    if (s is! LeagueDetailReady) return;
    _riascoltaPunti(s.league, s.membri);
    emit(
      s.copyWith(standingsInCorso: _attesaPunti, azzeraStandingsErrore: true),
    );
  }

  /// Genera un invito condivisibile. L'id di richiesta è nuovo a ogni
  /// generazione: qui volere due inviti distinti è legittimo, e l'idempotenza
  /// serve solo a non duplicarne uno per un retry di rete.
  Future<void> generaInvito() async {
    final s = state;
    if (s is! LeagueDetailReady || s.invitoInCorso) return;
    emit(s.copyWith(invitoInCorso: true, azzeraErrore: true));
    try {
      final invito = await _service.createInvite(
        leagueId: _leagueId,
        clientRequestId: LeaguesService.nuovoClientRequestId(),
      );
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(corrente.copyWith(invitoInCorso: false, invitoGenerato: invito));
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          invitoInCorso: false,
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  Future<void> revocaInvito(String inviteId) async {
    final s = state;
    if (s is! LeagueDetailReady) return;
    try {
      await _service.revokeInvite(leagueId: _leagueId, inviteId: inviteId);
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      // L'invito revocato sparisce dalla UI: lasciarlo condivisibile dopo la
      // revoca inviterebbe a mandare un codice che non funziona. Sparisce
      // QUELLO, però: ricostruire lo stato da zero spegneva anche un logo in
      // caricamento e riapriva la porta a un secondo invio della stessa
      // immagine. Era l'ultimo posto del cubit che lo faceva.
      emit(corrente.copyWith(azzeraInvito: true));
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Carica un nuovo logo. Il permesso lo riverifica il server.
  ///
  /// L'IDENTIFICATIVO DI RICHIESTA SOPRAVVIVE AL FALLIMENTO, ed è il punto:
  /// [riprovaLogo] riusa lo stesso, così un rinvio dopo una risposta persa
  /// ritrova il logo già caricato invece di caricarne un secondo e lasciare il
  /// primo orfano su Storage. Ne nasce uno nuovo solo scegliendo un'altra
  /// immagine, che è un'altra intenzione.
  Future<void> cambiaLogo(Uint8List bytes) {
    _bytesLogo = bytes;
    _richiestaLogo = LeaguesService.nuovoClientRequestId();
    return _inviaLogo();
  }

  /// Rispedisce l'ultima immagine scelta, con lo stesso identificativo.
  Future<void> riprovaLogo() {
    if (_bytesLogo == null) return Future<void>.value();
    return _inviaLogo();
  }

  Future<void> _inviaLogo() async {
    final bytes = _bytesLogo;
    final richiesta = _richiestaLogo;
    final s = state;
    if (bytes == null || richiesta == null) return;
    if (s is! LeagueDetailReady || s.logoInCorso) return;

    emit(s.copyWith(logoInCorso: true, azzeraLogoErrore: true));
    try {
      await _service.setLogo(
        leagueId: _leagueId,
        bytes: bytes,
        clientRequestId: richiesta,
      );
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      // Non si scrive il logo nello stato: il nuovo URL arriva dallo stream
      // della lega, che è la stessa fonte da cui lo prende ogni altra
      // superficie. Impostarlo qui a mano vorrebbe dire avere due verità.
      _bytesLogo = null;
      _richiestaLogo = null;
      emit(corrente.copyWith(logoInCorso: false, azzeraLogoErrore: true));
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          logoInCorso: false,
          logoErrore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Rimuove il logo: la lega torna al ripiego con le iniziali.
  Future<void> rimuoviLogo() async {
    final s = state;
    if (s is! LeagueDetailReady || s.logoInCorso) return;
    emit(s.copyWith(logoInCorso: true, azzeraLogoErrore: true));
    try {
      await _service.removeLogo(_leagueId);
      _bytesLogo = null;
      _richiestaLogo = null;
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(corrente.copyWith(logoInCorso: false, azzeraLogoErrore: true));
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          logoInCorso: false,
          logoErrore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Rimuove un membro. Il permesso e la fase (solo pre-avvio) li riverifica
  /// il server: lo stato locale decide soltanto se mostrare il comando.
  Future<void> rimuoviMembro(String uid) async {
    final s = state;
    if (s is! LeagueDetailReady) return;
    try {
      await _service.removeMember(leagueId: _leagueId, uid: uid);
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Esce dalla lega. Il fondatore non passa di qui: cosa succede alla lega
  /// quando se ne va chi l'ha creata è una decisione di prodotto non ancora
  /// presa, e inventarla adesso significherebbe doverla disfare.
  ///
  /// Restituisce `true` SOLO se il server ha confermato, ed è il segnale con
  /// cui la pagina se ne va. Senza, l'unica notizia dell'uscita arrivava dalle
  /// Security Rules che smettevano di concedere la lettura: l'utente restava
  /// sul dettaglio finché non gli compariva «Lega non disponibile», cioè un
  /// errore, per un gesto perfettamente riuscito.
  ///
  /// A conferma avvenuta gli stream si chiudono. Non è pulizia anticipata: da
  /// quell'istante la lettura è negata, e tenerli aperti fa comunque lampeggiare
  /// quella schermata sotto la navigazione appena avviata.
  Future<bool> esci() async {
    final s = state;
    // Il secondo tocco non deve partire: `leaveLeague` non ha un
    // `clientRequestId` da cui il server possa riconoscere il duplicato, quindi
    // qui la porta la si chiude e basta.
    if (s is! LeagueDetailReady || _uscitaInCorso) return false;
    _uscitaInCorso = true;
    try {
      await _service.leaveLeague(_leagueId);
      // Le disdette NON si aspettano: `cancel()` smette di consegnare eventi
      // all'istante, e il Future che restituisce riguarda la chiusura della
      // sorgente a monte, che può non arrivare mai. Aspettarlo terrebbe fermo
      // l'esito dell'uscita — cioè proprio il segnale con cui la pagina se ne
      // va — dietro qualcosa che non serve a nessuno qui.
      unawaited(_legaSub?.cancel() ?? Future<void>.value());
      unawaited(_membriSub?.cancel() ?? Future<void>.value());
      unawaited(_puntiSub?.cancel() ?? Future<void>.value());
      _legaSub = null;
      _membriSub = null;
      _puntiSub = null;
      return true;
    } catch (e) {
      // Non si è usciti: la porta si riapre, o un guasto di rete lascerebbe
      // dentro l'utente senza più modo di riprovare.
      _uscitaInCorso = false;
      final corrente = state;
      if (corrente is! LeagueDetailReady) return false;
      emit(
        corrente.copyWith(
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
      return false;
    }
  }

  @override
  Future<void> close() {
    _legaSub?.cancel();
    _membriSub?.cancel();
    _puntiSub?.cancel();
    return super.close();
  }
}
