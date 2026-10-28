import 'package:flutter/material.dart';

import '../moderation/blocked_users_store.dart';
import 'app_snackbar.dart';

/// Il blocco è locale e reversibile: applica subito e offre otto secondi
/// per tornare allo stato precedente senza una conferma intermedia.
void setLocalBlockWithUndo(
  BuildContext context,
  BlockedUsersStore store,
  String uid, {
  required bool blocked,
}) {
  final previous = store.bloccato(uid);
  if (previous == blocked || uid.isEmpty) return;
  if (blocked) {
    store.blocca(uid);
  } else {
    store.sblocca(uid);
  }
  showAppSnack(
    context,
    blocked ? 'Utente nascosto su questo dispositivo.' : 'Utente sbloccato.',
    onUndo: () {
      if (previous) {
        store.blocca(uid);
      } else {
        store.sblocca(uid);
      }
    },
  );
}
