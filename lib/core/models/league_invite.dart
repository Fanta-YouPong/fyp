import 'package:equatable/equatable.dart';

import 'league_model.dart';

/// Cosa può fare CHI STA GUARDANDO un invito, deciso dal server.
///
/// Il client non calcola questo stato: `resolveLeagueInvite` lo restituisce
/// già risolto, perché dipende da dati che il client non può leggere (numero
/// di leghe dell'utente, entitlement, appartenenza altrui).
enum InviteViewerState {
  /// L'invito è valido e l'utente può entrare.
  joinable,

  /// L'utente è già dentro questa lega.
  alreadyMember,

  /// La lega ha raggiunto i 50 membri.
  leagueFull,

  /// L'utente è già in 5 leghe.
  userAtLeagueLimit,

  /// L'utente non ha un abbonamento valido.
  entitlementMissing,

  /// Lega archiviata/disattivata/inesistente.
  leagueUnavailable;

  static InviteViewerState fromWire(Object? raw) => switch (raw) {
    'alreadyMember' => InviteViewerState.alreadyMember,
    'leagueFull' => InviteViewerState.leagueFull,
    'userAtLeagueLimit' => InviteViewerState.userAtLeagueLimit,
    'entitlementMissing' => InviteViewerState.entitlementMissing,
    'leagueUnavailable' => InviteViewerState.leagueUnavailable,
    _ => InviteViewerState.joinable,
  };
}

/// Anteprima di un invito risolta dal backend.
///
/// Contiene SOLO ciò che serve alla pagina di conferma: il token non torna
/// mai indietro e nessun dato qui dentro autorizza l'ingresso — l'ingresso lo
/// concede `joinLeague`, che rivalida tutto.
class LeagueInvitePreview extends Equatable {
  final String leagueId;
  final String name;
  final LeagueMode mode;
  final LeagueStatus status;
  final String? logoUrl;
  final int memberCount;
  final String? ownerUsername;
  final String? inviterUsername;
  final InviteViewerState viewerState;

  /// Prime posizioni della lega, se il backend le ha potute calcolare a costo
  /// basso. Lista vuota = nessuna anteprima, non "classifica a zero".
  final List<LeagueStanding> standingsPreview;

  const LeagueInvitePreview({
    required this.leagueId,
    required this.name,
    required this.mode,
    required this.status,
    required this.viewerState,
    this.logoUrl,
    this.memberCount = 0,
    this.ownerUsername,
    this.inviterUsername,
    this.standingsPreview = const [],
  });

  factory LeagueInvitePreview.fromCallable(Map<String, dynamic> map) {
    final preview = map['standingsPreview'];
    return LeagueInvitePreview(
      leagueId: map['leagueId']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      mode: LeagueMode.fromWire(map['mode']),
      status: LeagueStatus.fromWire(map['status']),
      viewerState: InviteViewerState.fromWire(map['viewerState']),
      logoUrl: map['logoUrl']?.toString(),
      memberCount: (map['memberCount'] as num?)?.toInt() ?? 0,
      ownerUsername: map['ownerUsername']?.toString(),
      inviterUsername: map['inviterUsername']?.toString(),
      standingsPreview: preview is List
          ? preview
                .whereType<Map>()
                .map(
                  (r) => LeagueStanding(
                    rank: (r['rank'] as num?)?.toInt() ?? 0,
                    uid: r['uid']?.toString() ?? '',
                    username: r['username']?.toString() ?? '',
                    punti: (r['punti'] as num?)?.toDouble(),
                  ),
                )
                .toList()
          : const [],
    );
  }

  @override
  List<Object?> get props => [
    leagueId,
    name,
    mode,
    status,
    logoUrl,
    memberCount,
    ownerUsername,
    inviterUsername,
    viewerState,
    standingsPreview,
  ];
}

/// Invito generato, come lo riceve chi lo condivide.
///
/// [inviteId] è opaco: non contiene informazioni sulla lega e non concede
/// nulla di per sé. Non va loggato.
class LeagueInvite extends Equatable {
  final String inviteId;
  final String url;

  const LeagueInvite({required this.inviteId, required this.url});

  factory LeagueInvite.fromCallable(Map<String, dynamic> map) => LeagueInvite(
    inviteId: map['inviteId']?.toString() ?? '',
    url: map['url']?.toString() ?? '',
  );

  @override
  List<Object?> get props => [inviteId, url];
}

/// Millisecondi dall'epoca in [DateTime], `null` se il campo non c'è.
///
/// Le callable non restituiscono `Timestamp`: sul filo diventerebbe un oggetto
/// senza significato per il client, quindi il server manda un numero. Un campo
/// assente resta assente — non diventa il 1° gennaio 1970, che è la data
/// sbagliata più facile da mostrare per errore.
DateTime? _dataDaMs(Object? raw) {
  if (raw is! num) return null;
  final ms = raw.toInt();
  if (ms <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(ms);
}

/// Un invito ATTIVO della lega, come lo elenca `listLeagueInvites`.
///
/// Non è [LeagueInvite] con qualche campo in più. Quello è l'ESITO di una
/// creazione — ciò che si è appena fatto e si sta per mandare a qualcuno.
/// Questa è una RIGA di un elenco, e risponde a un'altra domanda: **quali
/// codici stanno ancora funzionando?**
///
/// **Ogni riga che arriva è attiva, e quindi revocabile.** Il server scarta
/// revocati, scaduti ed esauriti prima di rispondere: non manda nessun campo
/// `status` e non c'è nessuno stato da dedurre. Una pastiglia «attivo» su
/// tutte le righe direbbe una cosa sola, ripetuta tante volte.
///
/// **[url] e `deepLink` arrivano dal server e restano fuori di qui.** Il
/// prodotto condivide il CODICE, non un indirizzo che trasporti il token: la
/// scelta è già fatta in `_InvitoGenerato` e questo elenco non la riapre.
/// Tenere l'URL in un modello che la UI disegna significherebbe soltanto
/// lasciarlo a portata del primo `Text` distratto.
class LeagueInviteSummary extends Equatable {
  /// Il token. È l'unica cosa che serve per revocare e per condividere.
  final String inviteId;

  /// Quando è stato creato. `null` se il server non l'ha mandato: la riga si
  /// disegna lo stesso, senza la riga di data.
  final DateTime? createdAt;

  /// Scadenza. **Oggi è sempre `null`**: il contratto rinvia la politica degli
  /// inviti e il backend scrive `expiresAt: null` su tutti. Si legge comunque,
  /// perché il giorno in cui verrà valorizzata il client non dovrà cambiare.
  final DateTime? expiresAt;

  /// Quante volte l'invito è stato usato per entrare.
  final int useCount;

  /// Tetto agli utilizzi. Come [expiresAt], oggi sempre `null`.
  final int? maxUses;

  /// Chi l'ha creato. Serve a un amministratore per riconoscere gli inviti di
  /// un ALTRO amministratore, che è esattamente il caso che l'elenco esiste
  /// per risolvere.
  final String? createdBy;

  const LeagueInviteSummary({
    required this.inviteId,
    this.createdAt,
    this.expiresAt,
    this.useCount = 0,
    this.maxUses,
    this.createdBy,
  });

  factory LeagueInviteSummary.fromCallable(Map<Object?, Object?> map) =>
      LeagueInviteSummary(
        inviteId: map['inviteId']?.toString() ?? '',
        createdAt: _dataDaMs(map['createdAt']),
        expiresAt: _dataDaMs(map['expiresAt']),
        useCount: (map['useCount'] as num?)?.toInt() ?? 0,
        maxUses: (map['maxUses'] as num?)?.toInt(),
        createdBy: map['createdBy']?.toString(),
      );

  @override
  List<Object?> get props => [
    inviteId,
    createdAt,
    expiresAt,
    useCount,
    maxUses,
    createdBy,
  ];
}

/// Risposta di `listLeagueInvites`: le righe e se la finestra era piena.
///
/// [troncato] non è un dettaglio da ignorare. Il server legge una FINESTRA sui
/// più recenti (50) e filtra lo stato dopo: quando la finestra è piena lo
/// dichiara, invece di lasciar credere che gli elencati siano tutti. La UI
/// deve dirlo, o mostrerebbe un elenco parziale come se fosse completo — che è
/// il modo esatto in cui un invito dimenticato resta aperto.
///
/// Il nome del campo sul filo è `troncato`, in italiano, come lo manda
/// gestfyp: qui non si traduce niente, si legge quello che arriva.
class LeagueInviteList extends Equatable {
  final List<LeagueInviteSummary> invites;
  final bool troncato;

  const LeagueInviteList({this.invites = const [], this.troncato = false});

  factory LeagueInviteList.fromCallable(Map<String, dynamic> map) {
    final righe = map['invites'];
    return LeagueInviteList(
      invites: righe is List
          ? righe
                .whereType<Map<Object?, Object?>>()
                .map(LeagueInviteSummary.fromCallable)
                // Un invito senza token non è revocabile né condivisibile:
                // sarebbe una riga con due bottoni che non fanno niente.
                .where((i) => i.inviteId.isNotEmpty)
                .toList(growable: false)
          : const [],
      troncato: map['troncato'] == true,
    );
  }

  @override
  List<Object?> get props => [invites, troncato];
}
