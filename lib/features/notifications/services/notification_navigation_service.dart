import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/auth_notifier.dart';
import '../models/app_notification.dart';
import '../models/notification_type.dart';

/// Destinazione derivata da una notifica: una location go_router già validata.
@immutable
class _Destinazione {
  const _Destinazione(this.location);
  final String location;
}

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

  /// Sola location autorizzate come destinazione di una notifica: mai navigare
  /// verso un percorso arbitrario ricevuto nel payload. Le tab passano da go().
  static const _tabRoutes = {
    '/home',
    '/team',
    '/market',
    '/leaderboard',
    '/profile',
  };
  static const _rootRoutes = {'/top-players', '/calendar', '/notifications'};

  String? _pendingLocation;
  DateTime? _pendingSetAt;

  /// Entry point dal push (riceve i `data` grezzi del messaggio).
  void handleTapData(Map<String, dynamic> data) {
    final dest = _destinazioneDaData(data);
    if (dest == null) return; // payload non mappabile: non navighiamo
    _vaiOppureRinvia(dest);
  }

  /// Entry point dal centro notifiche interno (modello già tipizzato).
  void handleTapNotification(AppNotification n) {
    final dest = _destinazioneDaNotifica(n);
    if (dest == null) return;
    _vaiOppureRinvia(dest);
  }

  void _vaiOppureRinvia(_Destinazione dest) {
    // Firebase/auth non pronti o utente non loggato ⇒ conserva e rimanda.
    if (!_auth.initialized || !_auth.isLoggedIn) {
      _pendingLocation = dest.location;
      _pendingSetAt = DateTime.now();
      return;
    }
    _naviga(dest.location);
  }

  void _naviga(String location) {
    // Evita la doppia navigazione: se siamo già lì, non ripartiamo.
    final corrente = _router.routerDelegate.currentConfiguration.uri.toString();
    if (corrente == location) return;
    _router.go(location);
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

  _Destinazione? _destinazioneDaData(Map<String, dynamic> data) {
    // targetRoute esplicito dal backend ha priorità, ma solo se è una rotta
    // reale e consentita (mai un percorso arbitrario).
    final esplicita = data['targetRoute']?.toString();
    if (esplicita != null && _consentita(esplicita)) {
      return _Destinazione(esplicita);
    }
    final type = NotificationType.fromId(data['type']?.toString());
    return _perTipo(type, data['matchdayId']?.toString());
  }

  _Destinazione? _destinazioneDaNotifica(AppNotification n) {
    if (n.targetRoute != null && _consentita(n.targetRoute!)) {
      return _Destinazione(n.targetRoute!);
    }
    return _perTipo(n.type, n.matchdayId);
  }

  _Destinazione _perTipo(NotificationType type, String? matchdayId) {
    switch (type) {
      case NotificationType.mercatoAperto:
      case NotificationType.mercatoInChiusura:
      case NotificationType.mercatoChiuso:
      case NotificationType.rosaIncompleta:
        return const _Destinazione('/market');
      case NotificationType.formazioneAperta:
      case NotificationType.formazioneMancante:
      case NotificationType.formazioneScadenza:
      case NotificationType.formazioneSalvata:
      case NotificationType.formazioneChiusa:
        return const _Destinazione('/team');
      case NotificationType.punteggiPubblicati:
      case NotificationType.giornataCalcolata:
        // Dettaglio della giornata: la vista squadra accetta ?giornata=.
        // Senza id, il calendario è la destinazione reale più vicina.
        return matchdayId != null && matchdayId.isNotEmpty
            ? _Destinazione('/team?giornata=$matchdayId')
            : const _Destinazione('/calendar');
      case NotificationType.classificaAggiornata:
        return const _Destinazione('/leaderboard');
      case NotificationType.comunicazioneAdmin:
      case NotificationType.promemoria:
      case NotificationType.generico:
        // Nessuna schermata di dettaglio dedicata: l'apertura dell'app basta.
        return const _Destinazione('/home');
    }
  }

  bool _consentita(String location) {
    final path = Uri.tryParse(location)?.path ?? location;
    return _tabRoutes.contains(path) || _rootRoutes.contains(path);
  }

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
