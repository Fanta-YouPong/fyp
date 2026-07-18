abstract class UserDetailEvent {}

/// Avvia il caricamento: recupera le giornate calcolate e apre l'ultima.
class LoadUserDetail extends UserDetailEvent {
  LoadUserDetail(this.userId);

  final String userId;
}

/// Cambia la giornata mostrata nel dettaglio (selettore).
class ChangeUserGiornata extends UserDetailEvent {
  ChangeUserGiornata(this.gid);

  final String gid;
}
