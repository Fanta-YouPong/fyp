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
