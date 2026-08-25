import 'dart:async';
import 'dart:typed_data';

import 'package:fyp/core/models/league_invite.dart';
import 'package:fyp/core/models/league_model.dart';
import 'package:fyp/core/services/leagues_service.dart';

/// Fake che non tocca Firestore né le Cloud Functions.
///
/// Registra le chiamate e i loro argomenti: gran parte di quello che va
/// verificato qui non è il valore di ritorno ma COSA è stato mandato al server
/// — per esempio che due tentativi di creazione dopo un guasto di rete
/// riusino lo stesso `clientRequestId`, che è l'unica cosa che impedisce due
/// leghe identiche.
class FakeLeaguesService implements LeaguesService {
  FakeLeaguesService({
    this.leghe = const [],
    this.lega,
    this.membri = const [],
    this.punti = const {},
    this.preview,
  });

  List<LeagueMembershipSummary> leghe;
  League? lega;
  List<LeagueMember> membri;

  /// Punteggi come li vede la classifica generale: la stessa mappa che il
  /// client riceve dal vero `puntiStream`.
  Map<String, double> punti;
  LeagueInvitePreview? preview;

  /// Errori da sollevare, per operazione.
  Object? erroreCreate;
  Object? erroreResolve;
  Object? erroreJoin;
  Object? erroreInvite;
  Object? errorePunti;
  Object? erroreLogo;
  Object? erroreUscita;
  Object? erroreRevoca;

  /// Identificativi e byte di ogni `setLogo`, in ordine.
  final List<String> logoRequestIds = [];
  final List<Uint8List> logoBytesInviati = [];
  int logoRimozioni = 0;
  String logoUrlDaRestituire = 'https://esempio.invalid/logo.png';

  LeagueInvite invitoDaGenerare = const LeagueInvite(
    inviteId: 'inv0000000000000001',
    url: 'https://fantayoupong.it/invito/inv0000000000000001',
  );

  final List<String> createRequestIds = [];
  final List<String> inviteRequestIds = [];
  final List<String> joinRequestIds = [];
  final List<String> revocati = [];
  final List<String> rimossi = [];
  int usciteChiamate = 0;

  /// Elenco che risponde a `listInvites`, e quante volte è stato chiesto.
  ///
  /// Il CONTEGGIO conta quanto l'elenco: dopo una generazione o una revoca la
  /// lista va riletta una volta sola, e una pagina che la rilegge a ogni
  /// emissione dello stream pagherebbe una callable per ogni membro che entra.
  LeagueInviteList elencoInviti = const LeagueInviteList();
  int elenchiInvitiChiesti = 0;
  Object? erroreElencoInviti;
  Completer<void>? cancelloElencoInviti;

  /// Nomi passati a `renameLeague`, in ordine, e l'esito da restituire.
  final List<String> rinominati = [];
  Object? erroreRinomina;
  Completer<void>? cancelloRinomina;

  /// Nome che il server restituisce: `null` = restituisce quello ricevuto,
  /// già ripulito. Valorizzarlo serve a provare che il client mostra il nome
  /// NORMALIZZATO dal server e non quello digitato.
  String? nomeNormalizzatoDaRestituire;

  /// Quante volte è stato APERTO l'ascolto dei punteggi, e su quali uid.
  ///
  /// Non è un dettaglio: la query `whereIn` porta dentro un elenco fisso, e
  /// riaprirla a ogni evento della lega significherebbe pagare due letture per
  /// un cambio di nome.
  int ascoltiPunti = 0;
  final List<List<String>> uidsAscoltati = [];

  /// Cancelli per tenere una chiamata IN VOLO quanto serve.
  ///
  /// Servono a riprodurre l'unico momento in cui i difetti di concorrenza
  /// esistono: mentre la callable non ha ancora risposto. Senza, ogni `await`
  /// si risolve subito e la finestra in cui lo stream può calpestare lo stato
  /// dell'operazione non si apre mai.
  Completer<void>? cancelloInvito;
  Completer<void>? cancelloUscita;
  Completer<void>? cancelloLogo;
  Completer<void>? cancelloRevoca;

  final _legaController = StreamController<League?>.broadcast();
  final _membriController = StreamController<List<LeagueMember>>.broadcast();
  final _puntiController = StreamController<Map<String, double>>.broadcast();

  /// Emette una nuova versione della lega, per provare gli aggiornamenti in
  /// tempo reale (un membro entra e il conteggio si muove).
  void emettiLega(League? l) {
    lega = l;
    _legaController.add(l);
  }

  void emettiMembri(List<LeagueMember> m) {
    membri = m;
    _membriController.add(m);
  }

  /// La pipeline ha pubblicato una giornata: i punteggi cambiano senza che sia
  /// cambiato niente della lega.
  void emettiPunti(Map<String, double> p) {
    punti = p;
    _puntiController.add(p);
  }

  @override
  Stream<List<LeagueMembershipSummary>> myLeaguesStream(String uid) =>
      Stream.value(leghe);

  @override
  Stream<League?> leagueStream(String leagueId) async* {
    yield lega;
    yield* _legaController.stream;
  }

  @override
  Stream<List<LeagueMember>> membersStream(String leagueId) async* {
    yield membri;
    yield* _membriController.stream;
  }

  @override
  Stream<Map<String, double>> puntiStream(List<String> uids) async* {
    ascoltiPunti++;
    uidsAscoltati.add(List.of(uids));
    if (errorePunti != null) throw errorePunti!;
    yield punti;
    yield* _puntiController.stream;
  }

  @override
  Future<String> createLeague({
    required String name,
    required LeagueMode mode,
    required String clientRequestId,
    String? logoUrl,
  }) async {
    createRequestIds.add(clientRequestId);
    if (erroreCreate != null) throw erroreCreate!;
    return 'lega-nuova';
  }

  @override
  Future<LeagueInvite> createInvite({
    required String leagueId,
    required String clientRequestId,
  }) async {
    inviteRequestIds.add(clientRequestId);
    if (cancelloInvito != null) await cancelloInvito!.future;
    if (erroreInvite != null) throw erroreInvite!;
    return invitoDaGenerare;
  }

  @override
  Future<void> revokeInvite({
    required String leagueId,
    required String inviteId,
  }) async {
    revocati.add(inviteId);
    if (cancelloRevoca != null) await cancelloRevoca!.future;
    if (erroreRevoca != null) throw erroreRevoca!;
  }

  @override
  Future<LeagueInviteList> listInvites(String leagueId) async {
    elenchiInvitiChiesti++;
    if (cancelloElencoInviti != null) await cancelloElencoInviti!.future;
    if (erroreElencoInviti != null) throw erroreElencoInviti!;
    return elencoInviti;
  }

  @override
  Future<String> renameLeague({
    required String leagueId,
    required String name,
  }) async {
    rinominati.add(name);
    if (cancelloRinomina != null) await cancelloRinomina!.future;
    if (erroreRinomina != null) throw erroreRinomina!;
    return nomeNormalizzatoDaRestituire ?? name.trim();
  }

  @override
  Future<LeagueInvitePreview> resolveInvite(String inviteId) async {
    if (erroreResolve != null) throw erroreResolve!;
    return preview!;
  }

  @override
  Future<String> joinLeague({
    required String inviteId,
    required String clientRequestId,
  }) async {
    joinRequestIds.add(clientRequestId);
    if (erroreJoin != null) throw erroreJoin!;
    return preview?.leagueId ?? 'lega-1';
  }

  @override
  Future<String> setLogo({
    required String leagueId,
    required Uint8List bytes,
    required String clientRequestId,
  }) async {
    // Si registrano gli identificativi e non solo il conteggio: quel che va
    // dimostrato è che un RETRY riusi lo stesso, altrimenti un rinvio dopo una
    // risposta persa carica una seconda immagine e lascia la prima orfana.
    logoRequestIds.add(clientRequestId);
    logoBytesInviati.add(bytes);
    if (cancelloLogo != null) await cancelloLogo!.future;
    if (erroreLogo != null) throw erroreLogo!;
    return logoUrlDaRestituire;
  }

  @override
  Future<void> removeLogo(String leagueId) async {
    logoRimozioni++;
    if (erroreLogo != null) throw erroreLogo!;
  }

  @override
  Future<void> leaveLeague(String leagueId) async {
    usciteChiamate++;
    if (cancelloUscita != null) await cancelloUscita!.future;
    if (erroreUscita != null) throw erroreUscita!;
  }

  @override
  Future<void> removeMember({
    required String leagueId,
    required String uid,
  }) async => rimossi.add(uid);

  void dispose() {
    _legaController.close();
    _membriController.close();
    _puntiController.close();
  }
}

// --- Costruttori di comodo per i test ------------------------------------

League legaDiProva({
  String id = 'lega-1',
  String name = 'Amici del ping pong',
  LeagueMode mode = LeagueMode.points,
  LeagueStatus status = LeagueStatus.active,
  int memberCount = 3,
  String ownerUid = 'u1',
  String? logoUrl,
}) => League(
  id: id,
  name: name,
  mode: mode,
  status: status,
  memberCount: memberCount,
  ownerUid: ownerUid,
  logoUrl: logoUrl,
);

LeagueMember membroDiProva(
  String uid, {
  LeagueRole role = LeagueRole.member,
  String? username,
}) => LeagueMember(
  uid: uid,
  role: role,
  username: username ?? uid.toUpperCase(),
  teamName: 'Team $uid',
);

LeagueMembershipSummary sommarioDiProva(
  String id, {
  String name = 'Lega',
  LeagueMode mode = LeagueMode.points,
  LeagueStatus status = LeagueStatus.active,
  LeagueRole role = LeagueRole.member,
  int memberCount = 4,
}) => LeagueMembershipSummary(
  leagueId: id,
  name: name,
  mode: mode,
  status: status,
  role: role,
  memberCount: memberCount,
);

LeagueInvitePreview anteprimaDiProva({
  InviteViewerState viewerState = InviteViewerState.joinable,
  LeagueMode mode = LeagueMode.points,
  LeagueStatus status = LeagueStatus.active,
  int memberCount = 3,
  String? inviterUsername = 'Marco',
  List<LeagueStanding> standingsPreview = const [],
}) => LeagueInvitePreview(
  leagueId: 'lega-1',
  name: 'Amici del ping pong',
  mode: mode,
  status: status,
  viewerState: viewerState,
  memberCount: memberCount,
  inviterUsername: inviterUsername,
  standingsPreview: standingsPreview,
);

/// Una riga di `listLeagueInvites`, come la manda il server.
///
/// [creatoDa] è l'uid: la pagina lo risolve in un nome cercando fra i membri,
/// e lo mostra solo se NON è chi sta guardando.
LeagueInviteSummary invitoAttivoDiProva(
  String inviteId, {
  DateTime? createdAt,
  int useCount = 0,
  String? creatoDa,
}) => LeagueInviteSummary(
  inviteId: inviteId,
  createdAt: createdAt,
  useCount: useCount,
  createdBy: creatoDa,
);

/// Token con la forma giusta (16–64 caratteri base64url), come quelli veri.
const String tokenValido = 'aB3dE5fG7hJ9kL1mN3pQ5r';
