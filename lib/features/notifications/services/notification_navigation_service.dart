import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/auth_notifier.dart';
import '../models/app_notification.dart';
import 'notification_route.dart';

/// Centralizza la navigazione al tap di una notifica (da push di sistema o dal
/// centro notifiche interno). Un solo punto decide la destinazione, così le due
/// sorgenti non divergono.
///
/// Gestisce tutti gli stati: app in primo piano, in background, terminata, e
/// utente non ancora autenticato o con Firebase in caricamento (redirect su
/// /splash). In quel caso conserva UNA destinazione pendente, validata e con
/// scadenza, e la apre appena l'utente è autenticato — così una notifica
/// vecchia non riapre una schermata in una sessione futura.
class NotificationNavigationService {
  NotificationNavigationService({
    required GoRouter router,
    required AuthNotifier auth,
    Duration pendingTtl = const Duration(minutes: 2),
  }) : _router = router,
       _auth = auth,
       _pendingTtl = pendingTtl {
    _auth.addListener(_flushPending);
  }

  final GoRouter _router;
  final AuthNotifier _auth;
  final Duration _pendingTtl;

  String? _pendingLocation;
  DateTime? _pendingSetAt;

  /// Entry point dal push (riceve i `data` grezzi del messaggio).
  void handleTapData(Map<String, dynamic> data) {
    final dest = NotificationRoute.daData(data);
    if (dest == null) return; // payload non mappabile: non navighiamo
    _vaiOppureRinvia(dest);
  }

  /// Entry point dal centro notifiche interno (modello già tipizzato).
  void handleTapNotification(AppNotification n) {
    final dest = NotificationRoute.daNotifica(n);
    if (dest == null) return;
    _vaiOppureRinvia(dest);
  }

  void _vaiOppureRinvia(String location) {
    // Firebase/auth non pronti o utente non loggato ⇒ conserva e rimanda.
    if (!_auth.initialized || !_auth.isLoggedIn) {
      _pendingLocation = location;
      _pendingSetAt = DateTime.now();
      return;
    }
    _naviga(location);
  }

  void _naviga(String location) {
    // Evita la doppia navigazione: se siamo già lì, non ripartiamo.
    final corrente = _router.routerDelegate.currentConfiguration.uri.toString();
    if (corrente == location) return;
    // `push` per ciò che sta FUORI dalla shell, `go` per i rami della barra.
    // Prima era `go` per tutto: su una rotta fuori shell — e da quando il
    // Profilo ha lasciato la barra ce n'è una in più — la shell veniva
    // smontata, e l'utente atterrava dalla notifica in una pagina senza barra
    // e senza ritorno gestito.
    if (NotificationRoute.daImpilare(location)) {
      _router.push(location);
    } else {
      _router.go(location);
    }
  }

  void _flushPending() {
    final loc = _pendingLocation;
    final at = _pendingSetAt;
    if (loc == null || at == null) return;
    // Logout: la destinazione non deve sopravvivere alla sessione.
    if (_auth.initialized && !_auth.isLoggedIn) {
      _clearPending();
      return;
    }
    // Scaduta ⇒ scarta (una notifica vecchia non deve aprire schermate dopo).
    if (DateTime.now().difference(at) > _pendingTtl) {
      _clearPending();
      return;
    }
    if (_auth.initialized && _auth.isLoggedIn) {
      _clearPending();
      _naviga(loc);
    }
  }

  void _clearPending() {
    _pendingLocation = null;
    _pendingSetAt = null;
  }

  /// Da annullare quando l'utente esce (la destinazione pendente non deve
  /// sopravvivere al logout).
  void cancellaPending() => _clearPending();

  void dispose() {
    _auth.removeListener(_flushPending);
  }
}

/// Espone il [NotificationNavigationService] all'albero, così il centro notifiche
/// usa la STESSA logica di routing del tap sulle push (un solo punto di verità).
class NotificationNavigationScope extends InheritedWidget {
  const NotificationNavigationScope({
    super.key,
    required this.service,
    required super.child,
  });

  final NotificationNavigationService service;

  static NotificationNavigationService of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NotificationNavigationScope>();
    assert(scope != null, 'NotificationNavigationScope non trovato');
    return scope!.service;
  }

  @override
  bool updateShouldNotify(NotificationNavigationScope oldWidget) =>
      service != oldWidget.service;
}
