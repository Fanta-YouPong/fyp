import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/notification_preferences.dart';
import '../services/notification_permission_service.dart';
import '../services/notification_preferences_service.dart';
import '../services/notifications_coordinator.dart';
import '../services/push_notification_service.dart';

class NotificationsSettingsState extends Equatable {
  const NotificationsSettingsState({
    required this.permission,
    required this.enabled,
    this.busy = false,
  });

  /// Stato del permesso di sistema (verità del sistema operativo).
  final NotificationPermission permission;

  /// Preferenza dell'app (toggle). NON coincide col permesso: l'utente può aver
  /// attivato il toggle ma il sistema può bloccare la consegna.
  final bool enabled;

  /// Salvataggio/permesso in corso: la UI mostra un indicatore e disabilita
  /// l'interazione.
  final bool busy;

  /// Il sistema impedisce davvero le notifiche: il toggle non va mostrato attivo.
  bool get bloccatoDalSistema =>
      permission == NotificationPermission.negatoDefinitivo;

  bool get permessoConcesso =>
      permission == NotificationPermission.concesso ||
      permission == NotificationPermission.provvisorio;

  /// Ciò che il toggle deve mostrare: acceso solo se abilitato E il sistema lo
  /// consente. Così non mentiamo mostrandolo ON mentre il sistema blocca.
  bool get toggleAcceso => enabled && permessoConcesso;

  NotificationsSettingsState copyWith({
    NotificationPermission? permission,
    bool? enabled,
    bool? busy,
  }) {
    return NotificationsSettingsState(
      permission: permission ?? this.permission,
      enabled: enabled ?? this.enabled,
      busy: busy ?? this.busy,
    );
  }

  @override
  List<Object?> get props => [permission, enabled, busy];
}

/// Logica del toggle notifiche del Profilo. Coordina permesso di sistema,
/// preferenza server e registrazione del device, con aggiornamento ottimistico
/// e rollback su errore.
class NotificationsSettingsCubit extends Cubit<NotificationsSettingsState> {
  NotificationsSettingsCubit({
    required String uid,
    required NotificationPreferences preferenzeIniziali,
    required NotificationPermissionService permissionService,
    required NotificationPreferencesService preferencesService,
    required NotificationsCoordinator coordinator,
  }) : _uid = uid,
       _prefsCorrenti = preferenzeIniziali,
       _permission = permissionService,
       _preferences = preferencesService,
       _coordinator = coordinator,
       super(
         NotificationsSettingsState(
           permission: NotificationPermission.nonRichiesto,
           enabled: preferenzeIniziali.enabled,
         ),
       );

  final String _uid;
  final NotificationPermissionService _permission;
  final NotificationPreferencesService _preferences;
  final NotificationsCoordinator _coordinator;
  NotificationPreferences _prefsCorrenti;

  /// Legge il permesso corrente (all'apertura e al ritorno dalle impostazioni).
  Future<void> aggiornaPermesso() async {
    final p = await _permission.current();
    emit(state.copyWith(permission: p));
  }

  /// Se il permesso non è mai stato chiesto: la UI mostra prima la spiegazione,
  /// poi chiama [attiva]. Qui esponiamo il check per decidere.
  bool get serveSpiegazione =>
      state.permission == NotificationPermission.nonRichiesto;

  /// Attiva le notifiche: richiede il permesso se serve, poi salva la preferenza
  /// e registra il device. Ottimistico con rollback.
  ///
  /// Ritorna `null` se ok, altrimenti un messaggio d'errore da mostrare.
  Future<String?> attiva() async {
    var perm = state.permission;
    if (perm == NotificationPermission.nonRichiesto) {
      perm = await _permission.request();
      emit(state.copyWith(permission: perm));
    }
    if (perm != NotificationPermission.concesso &&
        perm != NotificationPermission.provvisorio) {
      // Negato: niente da salvare, il toggle resta spento. La UI mostra lo stato
      // (banner "apri impostazioni" se definitivo).
      emit(state.copyWith(enabled: false));
      return null;
    }

    // Ottimistico: acceso subito.
    emit(state.copyWith(enabled: true, busy: true));
    try {
      _prefsCorrenti = _prefsCorrenti.copyWith(enabled: true);
      await _preferences.salva(_prefsCorrenti);
      await _coordinator.registraDevice(_uid);
      emit(state.copyWith(busy: false));
      return null;
    } on PushTokenIndisponibile {
      // Terza causa, distinta dalle altre due. «Riprova» qui sarebbe una
      // bugia: finché il dispositivo non ottiene il token di Apple, nessun
      // numero di tentativi cambia l'esito.
      _prefsCorrenti = _prefsCorrenti.copyWith(enabled: false);
      emit(state.copyWith(enabled: false, busy: false));
      return 'Questo dispositivo non è ancora abilitato alle notifiche push. '
          'Riavvia l\'app; se il problema resta, scrivi al supporto.';
    } catch (e) {
      // Rollback visivo.
      _prefsCorrenti = _prefsCorrenti.copyWith(enabled: false);
      emit(state.copyWith(enabled: false, busy: false));
      return 'Non è stato possibile attivare le notifiche. Riprova.';
    }
  }

  /// Disattiva: salva la preferenza spenta e marca il device non abilitato, SENZA
  /// cancellare il token (riattivazione futura) e SENZA toccare le categorie.
  Future<String?> disattiva() async {
    emit(state.copyWith(enabled: false, busy: true));
    try {
      _prefsCorrenti = _prefsCorrenti.copyWith(enabled: false);
      await _preferences.salva(_prefsCorrenti);
      await _coordinator.disabilitaDevice(_uid);
      emit(state.copyWith(busy: false));
      return null;
    } catch (e) {
      _prefsCorrenti = _prefsCorrenti.copyWith(enabled: true);
      emit(state.copyWith(enabled: true, busy: false));
      return 'Non è stato possibile salvare la preferenza. Riprova.';
    }
  }

  Future<void> apriImpostazioniSistema() => _permission.openSystemSettings();
}
