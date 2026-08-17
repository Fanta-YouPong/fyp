abstract final class LeagueContract {
  static const schemaVersion = 1;
  static const initialMemberLimit = 20;
  static const defaultInviteLifetime = Duration(days: 7);

  static const authoritativeCollections = <String>[
    'leagues/{leagueId}',
    'leagues/{leagueId}/members/{uid}',
    'leagues/{leagueId}/invites/{inviteId}',
    'leagues/{leagueId}/joinRequests/{uid}',
  ];

  static const derivedCollections = <String>[
    'leagues/{leagueId}/standings/{uid}',
    'users/{uid}/leagueMemberships/{leagueId}',
  ];
}
