import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/league_errors.dart';
import '../../../core/models/league_h2h.dart';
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
    this.inviti = const [],
    this.invitiInCorso = false,
    this.invitiErrore,
    this.invitiTroncati = false,
    this.revocheInCorso = const {},
    this.rinominaInCorso = false,
    this.rinominaErrore,
    this.logoInCorso = false,
    this.logoErrore,
    this.calendario,
    this.classificaH2H,
    this.giornate = const [],
    this.h2hInCorso = false,
    this.h2hErrore,
    this.trasferimentoInCorso = false,
    this.trasferimentoErrore,
    this.scioglimentoInCorso = false,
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

  /// Inviti ATTIVI della lega, come li elenca il server.
  ///
  /// Prima qui c'era solo [invitoGenerato], uno, in memoria, perso alla
  /// chiusura della pagina: gli inviti creati da un altro dispositivo o in una
  /// sessione precedente esistevano, funzionavano, ed erano invisibili.
  final List<LeagueInviteSummary> inviti;

  /// Prima lettura dell'elenco ancora in volo.
  final bool invitiInCorso;

  /// Errore del solo elenco, separato da [errore] per la stessa ragione di
  /// [logoErrore]: sta scritto nella sezione accanto al comando per rimediare,
  /// e non deve sparire al primo aggiornamento dello stream.
  final String? invitiErrore;

  /// Il server ha riempito la sua finestra di lettura: gli elencati non sono
  /// tutti. Va detto, o un elenco parziale si legge come completo.
  final bool invitiTroncati;

  /// Revoche in volo, per token. È un INSIEME e non una bandiera: con più
  /// righe una sola bandiera spegnerebbe i comandi di tutte per la revoca di
  /// una, e non saprebbe dire quale riga sta lavorando.
  final Set<String> revocheInCorso;

  /// Rinomina in volo. `renameLeague` non porta `clientRequestId` — non crea
  /// niente — quindi il doppio tocco lo ferma il client (V2).
  final bool rinominaInCorso;

  /// Errore della sola rinomina: vive nella finestra di dialogo, accanto al
  /// campo da correggere, e non nella SnackBar della pagina sotto.
  final String? rinominaErrore;

  /// Caricamento del logo in corso: la UI mostra l'avanzamento SOPRA il logo
  /// attuale, che resta quello buono finché il server non conferma il nuovo.
  final bool logoInCorso;

  /// Errore del solo logo, separato da [errore]: fallire un caricamento non
  /// deve far sparire un invito appena generato, e la via d'uscita è diversa
  /// (qui «Riprova» rispedisce la stessa immagine).
  final String? logoErrore;

  /// Il girone CONGELATO, `null` finche' la competizione non e' partita.
  /// Non lo produce il client: lo legge.
  final H2HCalendario? calendario;

  /// Classifica head-to-head come la scrive il server: dense rank sui soli
  /// punti H2H, nessun tie-break sportivo.
  final H2HClassifica? classificaH2H;

  /// Le giornate gia' agganciate, in ordine di calendario della lega.
  final List<H2HGiornata> giornate;

  /// Prima lettura dei documenti head-to-head ancora in volo.
  final bool h2hInCorso;

  /// Errore della sola sezione scontri diretti: la lega resta leggibile, cade
  /// il tabellone e non la pagina.
  final String? h2hErrore;

  /// Cessione della lega in volo. Ferma il secondo tocco: `clientRequestId`
  /// rende innocuo il doppio invio lato server, ma due dialoghi aperti sulla
  /// stessa lega manderebbero due destinatari diversi.
  final bool trasferimentoInCorso;

  /// Errore della sola cessione: vive nel dialogo, accanto all'elenco dei
  /// membri fra cui scegliere, e non nella SnackBar della pagina sotto.
  final String? trasferimentoErrore;

  /// Scioglimento in volo.
  final bool scioglimentoInCorso;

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

  /// La lega può ancora accogliere qualcuno: sotto i 50, non archiviata e —
  /// questa e' la condizione nuova — con la competizione non ancora partita.
  ///
  /// **`createLeagueInvite` resta consentita su una lega avviata**, ed e'
  /// deliberato lato server: `listLeagueInvites` e `revokeLeagueInvite` devono
  /// continuare a funzionare per ripulire i link vecchi. Ma un invito creato
  /// dopo l'avvio e' un link che non fara' entrare nessuno — `joinLeague`
  /// risponde `JOIN_CLOSED_AFTER_START` — e nascondere il comando e' compito
  /// del client, che `competitionStartedAt` ce l'ha.
  bool get puoInvitare => !league.piena && league.accettaIngressi;

  /// Sono il proprietario: e' il ruolo che apre le due azioni irreversibili.
  ///
  /// **Non basta [possoAmministrare]**, che mette `owner` e `admin` sullo
  /// stesso piano ed e' giusto per inviti e rimozioni. Cedere e sciogliere la
  /// lega sono owner-only, e il server rifiuta anche un `admin`.
  bool get sonoProprietario => mioRuolo == LeagueRole.owner;

  /// I membri a cui la lega si puo' cedere: tutti tranne il proprietario.
  ///
  /// `admin` non compare come categoria a parte perche' **nessuna operazione
  /// lo assegna**: il ruolo esiste nel vocabolario e non nel prodotto. Se un
  /// giorno esistesse, sarebbe comunque un destinatario legittimo.
  List<LeagueMember> get candidatiTrasferimento => membri
      .where((m) => m.role != LeagueRole.owner && m.uid != currentUid)
      .toList(growable: false);

  /// Il comando «Trasferisci proprietà» ha senso: sono proprietario, la lega
  /// e' viva e c'e' almeno un altro membro a cui darla. Il permesso lo
  /// riverifica `transferLeagueOwnership`.
  bool get puoTrasferire =>
      sonoProprietario &&
      league.status != LeagueStatus.archived &&
      candidatiTrasferimento.isNotEmpty;

  /// Il comando «Sciogli lega». Consentito **in qualsiasi momento**,
  /// competizione avviata compresa — una lega che il proprietario non vuole
  /// piu' e che nessuno puo' chiudere e' un posto occupato per sempre — ma
  /// **non su una lega archiviata dalla console**: quella e' una sospensione
  /// dichiarata reversibile, e scioglierla renderebbe definitivo cio' che un
  /// moderatore aveva scelto di poter disfare (`LEAGUE_UNAVAILABLE`).
  bool get puoSciogliere =>
      sonoProprietario && league.status != LeagueStatus.archived;

  /// L'elenco come lo disegna la pagina: quello del server, più l'invito
  /// APPENA generato se la rilettura non l'ha ancora portato.
  ///
  /// Serve perché le due cose arrivano in tempi diversi. `createLeagueInvite`
  /// risponde con il token e basta — niente data, niente contatore — e la
  /// rilettura dell'elenco è una seconda callable, che può tardare o fallire.
  /// Senza questa fusione, fra le due chi ha appena premuto «Genera» non
  /// vedrebbe il proprio codice da nessuna parte, e lo premerebbe di nuovo.
  ///
  /// Quando la rilettura arriva, la riga del server VINCE: porta la data e il
  /// contatore, e il duplicato sparisce da sé senza nessuna pulizia.
  List<LeagueInviteSummary> get invitiVisibili {
    final g = invitoGenerato;
    if (g == null || g.inviteId.isEmpty) return inviti;
    if (inviti.any((i) => i.inviteId == g.inviteId)) return inviti;
    return [LeagueInviteSummary(inviteId: g.inviteId), ...inviti];
  }

  /// Il token generato in questa sessione, se c'è: la pagina lo evidenzia,
  /// perché è quello che si è appena chiesto ed è quello che si sta per
  /// mandare a qualcuno.
  String? get invitoAppenaGenerato {
    final g = invitoGenerato;
    return g == null || g.inviteId.isEmpty ? null : g.inviteId;
  }

  /// Rinominare ha senso finché la lega è modificabile. Una lega archiviata è
  /// sospesa e il server rifiuta: nasconderlo qui evita di offrire un comando
  /// che può solo fallire. NON è la difesa — il permesso lo riverifica
  /// `renameLeague` a ogni chiamata.
  bool get puoRinominare =>
      possoAmministrare && league.status != LeagueStatus.archived;

  /// Rimuovere un membro è sicuro finché la competizione non è partita: dopo,
  /// toglierlo cambierebbe risultati già prodotti (il server risponde
  /// `REMOVAL_UNDEFINED_AFTER_START`).
  bool get puoRimuovereMembri =>
      possoAmministrare &&
      league.status == LeagueStatus.forming &&
      !league.competizioneAvviata;

  /// Posizione dell'utente nella classifica di lega, `null` se non c'è ancora.
  int? get miaPosizione {
    for (final s in standings) {
      if (s.uid == currentUid) return s.rank;
    }
    return null;
  }

  /// Scontri diretti ancora fermi: la competizione non è iniziata. Non si
  /// mostrano partite, perché non esistono.
  ///
  /// La condizione e' `competitionStartedAt`, non lo `status`: e' il campo che
  /// il backend valorizza nell'istante in cui congela il calendario, ed e' lo
  /// stesso da cui dipendono il divieto d'ingresso e il blocco della
  /// modalita'. Passare per `status` avrebbe significato dedurre da un indice
  /// cio' che un campo dice per esteso.
  bool get headToHeadInFormazione =>
      league.mode == LeagueMode.headToHead && !league.competizioneAvviata;

  /// Scontri diretti PARTITI: c'e' un tabellone da mostrare.
  bool get headToHeadAvviata =>
      league.mode == LeagueMode.headToHead && league.competizioneAvviata;

  bool get requisitiHeadToHeadOk =>
      LeagueRules.headToHeadAvviabile(league.memberCount);

  /// L'ultima giornata agganciata, cioe' lo scontro appena concluso.
  /// `null` finche' non ne e' stata calcolata nessuna.
  H2HGiornata? get ultimaGiornata => giornate.isEmpty ? null : giornate.last;

  /// Il turno che si giochera' alla prossima fantagiornata pubblicata.
  ///
  /// Proiettato con l'aritmetica del contratto e con gli incontri PRESI dal
  /// calendario congelato: nessun accoppiamento nasce qui. La base e'
  /// `giornateCalcolate` della classifica quando c'e' — e' il conteggio che il
  /// server tiene — e il numero di giornate lette quando la classifica non e'
  /// ancora arrivata.
  H2HProssimoTurno? get prossimoTurno => proiettaProssimoTurno(
    calendario,
    classificaH2H?.giornateCalcolate ?? giornate.length,
  );

  /// Il mio scontro nell'ultima giornata calcolata, `null` se non ne ho uno.
  H2HRisultato? get mioUltimoScontro => ultimaGiornata?.risultatoDi(currentUid);

  /// Il mio prossimo avversario, `null` se non e' proiettabile.
  String? get mioProssimoAvversario =>
      prossimoTurno?.incontroDi(currentUid)?.avversarioDi(currentUid);

  /// La mia riga di classifica head-to-head.
  H2HVoceClassifica? get miaVoceH2H => classificaH2H?.voceDi(currentUid);

  /// Nome da mostrare per un uid del tabellone.
  ///
  /// **I documenti della competizione portano soli uid**, e il nome si risolve
  /// dalla membership viva che questa pagina sta gia' leggendo. Un uid senza
  /// membership e' un partecipante che se n'e' andato: si mostra l'uid, che e'
  /// esattamente cio' che deve comparire dopo una cancellazione dell'account —
  /// non si cerca un nome altrove, e non si scrive «Utente eliminato», che
  /// sarebbe un'affermazione che il client non puo' fare.
  String nomePerUid(String uid) {
    for (final m in membri) {
      if (m.uid == uid) {
        if (m.teamName.isNotEmpty) return m.teamName;
        if (m.username.isNotEmpty) return m.username;
        return uid;
      }
    }
    return uid;
  }

  /// Avatar da mostrare per un uid del tabellone, stringa vuota se non c'e'.
  /// Stessa regola di [nomePerUid]: si guarda la membership viva e basta.
  String avatarPerUid(String uid) {
    for (final m in membri) {
      if (m.uid == uid) return m.profileImageUrl ?? '';
    }
    return '';
  }

  /// `true` se l'uid non ha (piu') una membership nella lega.
  bool senzaMembership(String uid) => !membri.any((m) => m.uid == uid);

  LeagueDetailReady copyWith({
    League? league,
    List<LeagueMember>? membri,
    List<LeagueStanding>? standings,
    bool? standingsInCorso,
    String? standingsErrore,
    bool? invitoInCorso,
    LeagueInvite? invitoGenerato,
    List<LeagueInviteSummary>? inviti,
    bool? invitiInCorso,
    String? invitiErrore,
    bool? invitiTroncati,
    Set<String>? revocheInCorso,
    bool? rinominaInCorso,
    String? rinominaErrore,
    bool? logoInCorso,
    String? logoErrore,
    H2HCalendario? calendario,
    H2HClassifica? classificaH2H,
    List<H2HGiornata>? giornate,
    bool? h2hInCorso,
    String? h2hErrore,
    bool? trasferimentoInCorso,
    String? trasferimentoErrore,
    bool? scioglimentoInCorso,
    String? errore,
    bool azzeraErrore = false,
    bool azzeraStandingsErrore = false,
    bool azzeraLogoErrore = false,
    bool azzeraInvito = false,
    bool azzeraInvitiErrore = false,
    bool azzeraRinominaErrore = false,
    bool azzeraH2HErrore = false,
    bool azzeraTrasferimentoErrore = false,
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
    inviti: inviti ?? this.inviti,
    invitiInCorso: invitiInCorso ?? this.invitiInCorso,
    invitiErrore: azzeraInvitiErrore
        ? null
        : (invitiErrore ?? this.invitiErrore),
    invitiTroncati: invitiTroncati ?? this.invitiTroncati,
    revocheInCorso: revocheInCorso ?? this.revocheInCorso,
    rinominaInCorso: rinominaInCorso ?? this.rinominaInCorso,
    rinominaErrore: azzeraRinominaErrore
        ? null
        : (rinominaErrore ?? this.rinominaErrore),
    logoInCorso: logoInCorso ?? this.logoInCorso,
    logoErrore: azzeraLogoErrore ? null : (logoErrore ?? this.logoErrore),
    calendario: calendario ?? this.calendario,
    classificaH2H: classificaH2H ?? this.classificaH2H,
    giornate: giornate ?? this.giornate,
    h2hInCorso: h2hInCorso ?? this.h2hInCorso,
    h2hErrore: azzeraH2HErrore ? null : (h2hErrore ?? this.h2hErrore),
    trasferimentoInCorso: trasferimentoInCorso ?? this.trasferimentoInCorso,
    trasferimentoErrore: azzeraTrasferimentoErrore
        ? null
        : (trasferimentoErrore ?? this.trasferimentoErrore),
    scioglimentoInCorso: scioglimentoInCorso ?? this.scioglimentoInCorso,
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
    inviti,
    invitiInCorso,
    invitiErrore,
    invitiTroncati,
    revocheInCorso,
    rinominaInCorso,
    rinominaErrore,
    logoInCorso,
    logoErrore,
    calendario,
    classificaH2H,
    giornate,
    h2hInCorso,
    h2hErrore,
    trasferimentoInCorso,
    trasferimentoErrore,
    scioglimentoInCorso,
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
  StreamSubscription<H2HCalendario?>? _calendarioSub;
  StreamSubscription<H2HClassifica?>? _classificaH2HSub;
  StreamSubscription<List<H2HGiornata>>? _giornateSub;

  League? _league;
  List<LeagueMember>? _membri;

  /// Prima risposta dei documenti head-to-head ancora attesa.
  bool _attesaH2H = false;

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

  /// Scioglimento già partito: come [_uscitaInCorso], ma per la lega intera.
  bool _scioglimentoPartito = false;

  /// I tre stream head-to-head sono già aperti.
  ///
  /// Si aprono alla PRIMA emissione che dice `mode == headToHead`, non in
  /// [avvia]: la modalita' arriva dal documento della lega, che al momento
  /// dell'avvio non e' ancora stato letto. Aprirli comunque su una lega
  /// `points` sarebbe pagare tre listener per tre documenti che non esistono.
  bool _h2hAscoltato = false;

  /// Identificativo del TENTATIVO di cessione. Uno per operazione, come vuole
  /// il registro condiviso: si riusa nei retry dello stesso tentativo e si
  /// rigenera dopo un rifiuto di merito, che e' un tentativo nuovo.
  String _richiestaTrasferimento = LeaguesService.nuovoClientRequestId();

  /// L'elenco degli inviti è già stato chiesto almeno una volta.
  ///
  /// Impedisce che [_pubblica] — che scatta a ogni evento dei DUE stream —
  /// paghi una callable per ogni membro che entra e per ogni cambio di nome.
  /// Non è una cache dell'esito: un fallimento lascia il comando «Riprova»,
  /// che passa da [ricaricaInviti].
  bool _invitiRichiesti = false;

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

    // Scontri diretti: i tre documenti della competizione si leggono solo per
    // le leghe che ne hanno uno, e una volta sola.
    if (!_h2hAscoltato && l.mode == LeagueMode.headToHead) {
      _h2hAscoltato = true;
      _ascoltaH2H();
    }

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
              h2hInCorso: _attesaH2H,
            ),
    );

    // Gli inviti si chiedono solo a chi può vederli, e solo quando si sa che
    // può: il ruolo arriva dai MEMBRI, cioè dal secondo stream, quindi qui e
    // non in `avvia()`. Una sola volta — vedi [_invitiRichiesti] — o ogni
    // ingresso in lega costerebbe una callable.
    final corrente = state;
    if (!_invitiRichiesti &&
        corrente is LeagueDetailReady &&
        corrente.possoAmministrare) {
      _invitiRichiesti = true;
      unawaited(_caricaInviti());
    }
  }

  /// (Ri)legge l'elenco degli inviti attivi.
  ///
  /// Non azzera l'elenco che c'è: durante una rilettura si continuano a vedere
  /// — e a revocare — gli inviti già noti, invece di guardare un vuoto che
  /// dura quanto la rete. `invitiInCorso` accende l'indicatore solo la PRIMA
  /// volta, quando davvero non c'è niente da mostrare.
  Future<void> _caricaInviti() async {
    final s = state;
    if (s is! LeagueDetailReady) return;
    emit(s.copyWith(invitiInCorso: s.inviti.isEmpty, azzeraInvitiErrore: true));
    try {
      final elenco = await _service.listInvites(_leagueId);
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          inviti: elenco.invites,
          invitiTroncati: elenco.troncato,
          invitiInCorso: false,
          azzeraInvitiErrore: true,
        ),
      );
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      // Cade l'elenco, non la pagina: la lega resta leggibile e il resto dei
      // comandi funziona.
      emit(
        corrente.copyWith(
          invitiInCorso: false,
          invitiErrore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Rilegge l'elenco degli inviti dopo un guasto, o su richiesta.
  Future<void> ricaricaInviti() {
    _invitiRichiesti = true;
    return _caricaInviti();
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
      // L'elenco si rilegge, ma il codice appena creato è GIÀ visibile:
      // `invitiVisibili` lo fonde subito. La rilettura serve solo a portargli
      // accanto la data e il contatore, e se fallisce non porta via niente.
      unawaited(_caricaInviti());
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

  /// Revoca un invito, il proprio o quello di un altro amministratore.
  ///
  /// `revokeLeagueInvite` non porta `clientRequestId` (V2): il doppio tocco lo
  /// ferma [LeagueDetailReady.revocheInCorso], che è un INSIEME per token —
  /// con più righe, una sola bandiera spegnerebbe i comandi di tutte.
  ///
  /// L'insieme si ricalcola sempre dallo stato CORRENTE, mai da quello
  /// catturato prima dell'`await`: fra la partenza e la risposta gli stream si
  /// muovono, e scrivere l'insieme di prima riaprirebbe una revoca ancora in
  /// volo o cancellerebbe quella di un'altra riga.
  Future<void> revocaInvito(String inviteId) async {
    final s = state;
    if (s is! LeagueDetailReady || s.revocheInCorso.contains(inviteId)) return;
    emit(s.copyWith(revocheInCorso: {...s.revocheInCorso, inviteId}));
    try {
      await _service.revokeInvite(leagueId: _leagueId, inviteId: inviteId);
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      // L'invito revocato sparisce dalla UI: lasciarlo condivisibile dopo la
      // revoca inviterebbe a mandare un codice che non funziona. Sparisce
      // QUELLO, però: ricostruire lo stato da zero spegneva anche un logo in
      // caricamento e riapriva la porta a un secondo invio della stessa
      // immagine. Era l'ultimo posto del cubit che lo faceva.
      //
      // Si toglie da DUE posti, perché l'invito può stare in entrambi: dalla
      // riga dell'elenco, e da `invitoGenerato` se è quello di questa
      // sessione. Toglierlo da uno solo lo lascerebbe ricomparire fuso
      // dall'altro.
      emit(
        corrente.copyWith(
          inviti: corrente.inviti
              .where((i) => i.inviteId != inviteId)
              .toList(growable: false),
          revocheInCorso: {...corrente.revocheInCorso}..remove(inviteId),
          azzeraInvito: corrente.invitoGenerato?.inviteId == inviteId,
        ),
      );
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return;
      emit(
        corrente.copyWith(
          revocheInCorso: {...corrente.revocheInCorso}..remove(inviteId),
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
    }
  }

  /// Rinomina la lega.
  ///
  /// **Il nome nuovo non si scrive nello stato.** Arriva dallo stream della
  /// lega, che è la stessa fonte da cui lo prende ogni altra superficie —
  /// esattamente come per il logo. Scriverlo qui a mano vorrebbe dire avere
  /// due verità, e la seconda resterebbe giusta solo finché nessun altro
  /// rinomina. Il server, nella stessa transazione, riscrive anche lo specchio
  /// `users/{uid}/leagues/{leagueId}` di OGNI membro: è per quello che
  /// «Le mie leghe» non ha bisogno di essere riconciliato dal client.
  ///
  /// Restituisce il nome normalizzato dal server a rinomina riuscita, `null`
  /// altrimenti: la pagina lo usa per confermare, non per disegnare.
  Future<String?> rinomina(String nome) async {
    final s = state;
    // `renameLeague` non ha `clientRequestId` da cui il server riconosca il
    // duplicato: la porta la chiude il client (V2).
    if (s is! LeagueDetailReady || s.rinominaInCorso) return null;

    // Validazione client PRIMA del viaggio di rete: è solo UX, il server
    // rivalida con `validaNome` e può rifiutare per motivi che qui non si
    // conoscono.
    final problema = validaNomeLega(nome);
    if (problema != null) {
      emit(s.copyWith(rinominaErrore: problema));
      return null;
    }

    emit(s.copyWith(rinominaInCorso: true, azzeraRinominaErrore: true));
    try {
      final normalizzato = await _service.renameLeague(
        leagueId: _leagueId,
        name: nome,
      );
      final corrente = state;
      if (corrente is! LeagueDetailReady) return normalizzato;
      emit(
        corrente.copyWith(rinominaInCorso: false, azzeraRinominaErrore: true),
      );
      return normalizzato;
    } catch (e) {
      final corrente = state;
      if (corrente is! LeagueDetailReady) return null;
      emit(
        corrente.copyWith(
          rinominaInCorso: false,
          rinominaErrore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
      return null;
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

  // --- SCONTRI DIRETTI -----------------------------------------------------

  /// Apre i tre stream della competizione.
  ///
  /// Tre documenti e tre listener, non una lettura sola: il calendario NASCE
  /// mentre la pagina puo' essere aperta (la lega si avvia alla prima
  /// fantagiornata pubblicata, senza che nessuno prema niente), la classifica
  /// si riscrive a ogni giornata, e le giornate si aggiungono. Con dei `.get()`
  /// il tabellone sarebbe corretto solo all'apertura della schermata.
  void _ascoltaH2H() {
    _attesaH2H = true;
    _calendarioSub = _service
        .h2hCalendarioStream(_leagueId)
        .listen((c) => _aggiornaH2H(calendario: c), onError: _h2hFallito);
    _classificaH2HSub = _service
        .h2hClassificaStream(_leagueId)
        .listen((c) => _aggiornaH2H(classifica: c), onError: _h2hFallito);
    _giornateSub = _service
        .h2hGiornateStream(_leagueId)
        .listen((g) => _aggiornaH2H(giornate: g), onError: _h2hFallito);
  }

  /// Un pezzo del tabellone e' arrivato.
  ///
  /// I tre stream emettono in tempi diversi e l'attesa si spegne al PRIMO che
  /// parla: il calendario e la classifica possono non esistere ancora — una
  /// lega appena avviata non ha classifica finche' la prima giornata non e'
  /// calcolata — e aspettarli tutti e tre lascerebbe girare l'indicatore su
  /// una lega che non ha semplicemente niente da mostrare.
  void _aggiornaH2H({
    H2HCalendario? calendario,
    H2HClassifica? classifica,
    List<H2HGiornata>? giornate,
  }) {
    _attesaH2H = false;
    final s = state;
    if (s is! LeagueDetailReady) return;
    emit(
      s.copyWith(
        calendario: calendario,
        classificaH2H: classifica,
        giornate: giornate,
        h2hInCorso: false,
        azzeraH2HErrore: true,
      ),
    );
  }

  void _h2hFallito(Object e) {
    _attesaH2H = false;
    final s = state;
    if (s is! LeagueDetailReady) return;
    // Cade il tabellone, non la pagina: membri e comandi restano.
    emit(s.copyWith(h2hInCorso: false, h2hErrore: friendlyError(e)));
  }

  // --- PROPRIETA' ----------------------------------------------------------

  /// Cede la lega a un altro membro.
  ///
  /// Restituisce `true` solo a conferma del server. Dopo, **non si scrive
  /// niente nello stato**: il ruolo nuovo — mio e suo — arriva dallo stream
  /// dei membri, che e' la sola fonte da cui questa pagina lo ha mai preso.
  /// Scriverlo a mano vorrebbe dire tenere in memoria un proprietario che il
  /// server potrebbe gia' aver cambiato di nuovo, ed e' esattamente il
  /// «caching locale del vecchio owner» che qui non deve esistere.
  ///
  /// L'identificativo di richiesta SOPRAVVIVE al guasto di rete, cosi' un
  /// «Riprova» ritrova il trasferimento gia' avvenuto (`idempotente: true`)
  /// invece di ricevere `NOT_AUTHORIZED` da un server che non ci riconosce
  /// piu' come proprietari. Si rigenera solo dopo un rifiuto di merito, che e'
  /// un tentativo nuovo: riusarlo li' varrebbe `REQUEST_ID_INVALID`, perche'
  /// il registro e' condiviso da tutte le callable di lega.
  Future<bool> trasferisciProprieta(String uid) async {
    final s = state;
    if (s is! LeagueDetailReady || s.trasferimentoInCorso) return false;
    if (uid.isEmpty || uid == s.currentUid) return false;
    emit(
      s.copyWith(trasferimentoInCorso: true, azzeraTrasferimentoErrore: true),
    );
    try {
      await _service.transferOwnership(
        leagueId: _leagueId,
        uid: uid,
        clientRequestId: _richiestaTrasferimento,
      );
      // Il tentativo e' chiuso: il prossimo trasferimento e' un'altra
      // operazione e vuole un'altra chiave.
      _richiestaTrasferimento = LeaguesService.nuovoClientRequestId();
      final corrente = state;
      if (corrente is! LeagueDetailReady) return true;
      emit(
        corrente.copyWith(
          trasferimentoInCorso: false,
          azzeraTrasferimentoErrore: true,
        ),
      );
      return true;
    } catch (e) {
      if (e is LeagueException && e.codice != null) {
        _richiestaTrasferimento = LeaguesService.nuovoClientRequestId();
      }
      final corrente = state;
      if (corrente is! LeagueDetailReady) return false;
      emit(
        corrente.copyWith(
          trasferimentoInCorso: false,
          trasferimentoErrore: e is LeagueException
              ? e.messaggio
              : friendlyError(e),
        ),
      );
      return false;
    }
  }

  /// Scioglie la lega. Restituisce `true` solo a conferma del server, ed e' il
  /// segnale con cui la pagina se ne va.
  ///
  /// A conferma avvenuta **tutti gli stream si chiudono**. Non e' pulizia
  /// anticipata: lo specchio `users/{uid}/leagues/{leagueId}` viene cancellato
  /// nella stessa transazione, e lasciare in ascolto una schermata che sta per
  /// sparire la fa lampeggiare sotto la navigazione appena avviata — o peggio,
  /// le fa raccontare come guasto un'operazione perfettamente riuscita.
  ///
  /// `giaSciolta: true` **non e' un errore**: e' l'idempotenza per natura, e
  /// per chi ha premuto significa la stessa cosa: la lega e' chiusa. Si va via
  /// lo stesso.
  Future<bool> sciogli() async {
    final s = state;
    if (s is! LeagueDetailReady || _scioglimentoPartito) return false;
    _scioglimentoPartito = true;
    emit(s.copyWith(scioglimentoInCorso: true, azzeraErrore: true));
    try {
      await _service.dissolveLeague(_leagueId);
      _chiudiStream();
      return true;
    } catch (e) {
      // Non si e' sciolta: la porta si riapre, o un guasto di rete lascerebbe
      // il proprietario senza piu' modo di riprovare.
      _scioglimentoPartito = false;
      final corrente = state;
      if (corrente is! LeagueDetailReady) return false;
      emit(
        corrente.copyWith(
          scioglimentoInCorso: false,
          errore: e is LeagueException ? e.messaggio : friendlyError(e),
        ),
      );
      return false;
    }
  }

  /// Chiude ogni ascolto. Le disdette NON si aspettano: `cancel()` smette di
  /// consegnare eventi all'istante, e il Future che restituisce riguarda la
  /// chiusura della sorgente a monte, che puo' non arrivare mai.
  void _chiudiStream() {
    for (final s in [
      _legaSub,
      _membriSub,
      _puntiSub,
      _calendarioSub,
      _classificaH2HSub,
      _giornateSub,
    ]) {
      unawaited(s?.cancel() ?? Future<void>.value());
    }
    _legaSub = null;
    _membriSub = null;
    _puntiSub = null;
    _calendarioSub = null;
    _classificaH2HSub = null;
    _giornateSub = null;
  }

  /// Esce dalla lega. Il fondatore non passa di qui: il server rifiuta con
  /// `OWNER_CANNOT_LEAVE`, e la sua via d'uscita e' un'altra — [trasferisciProprieta]
  /// oppure [sciogli]. Farlo uscire e basta lascerebbe una lega senza
  /// proprietario, che il modello non ammette.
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
      // Da qui in poi la lettura e' negata: tenere aperti gli stream fa
      // comunque lampeggiare questa schermata sotto la navigazione appena
      // avviata. Aspettare le disdette terrebbe fermo l'esito dell'uscita —
      // cioe' proprio il segnale con cui la pagina se ne va — dietro
      // qualcosa che non serve a nessuno qui.
      _chiudiStream();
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
    _chiudiStream();
    return super.close();
  }
}
