import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/user_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/status_banner.dart';
import '../bloc/notifications_settings_cubit.dart';
import '../models/notification_preferences.dart';
import '../services/notification_permission_service.dart';
import '../services/notification_preferences_service.dart';
import '../services/notifications_coordinator.dart';

/// Sezione "Notifiche" del Profilo: un'unica riga con toggle generale, coerente
/// con le altre sezioni (header + ListTile). NON trasforma il Profilo in una
/// pagina di impostazioni: niente switch per categoria qui.
///
/// Distingue chiaramente lo stato dell'app da quello del sistema: quando il
/// permesso è negato definitivamente mostra un banner con "Apri impostazioni" e
/// il toggle non appare acceso (il sistema impedisce davvero la consegna).
class NotificationsProfileSection extends StatelessWidget {
  const NotificationsProfileSection({
    super.key,
    required this.user,
    this.permissionService,
    this.preferencesService,
  });

  final UserModel user;

  /// Servizi iniettabili.
  ///
  /// Costruiti qui dentro senza argomenti, arrivavano a
  /// `FirebaseMessaging.instance` e `FirebaseFirestore.instance`: essendo
  /// questa sezione montata dentro il Profilo, bastava a rendere l'INTERA
  /// pagina impossibile da montare in un widget test. I due servizi erano già
  /// predisposti per l'iniezione — mancava solo il passaggio da qui.
  final NotificationPermissionService? permissionService;
  final NotificationPreferencesService? preferencesService;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsSettingsCubit(
        uid: user.id,
        preferenzeIniziali: NotificationPreferences(
          enabled: user.notificationsEnabled,
          categories: NotificationPreferences.defaults().categories,
        ),
        permissionService: permissionService ?? NotificationPermissionService(),
        preferencesService:
            preferencesService ?? NotificationPreferencesService(),
        coordinator: NotificationsScope.of(context),
      )..aggiornaPermesso(),
      child: const _SezioneView(),
    );
  }
}

class _SezioneView extends StatefulWidget {
  const _SezioneView();

  @override
  State<_SezioneView> createState() => _SezioneViewState();
}

class _SezioneViewState extends State<_SezioneView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al ritorno da un'app esterna (le impostazioni di sistema) rileggiamo il
    // permesso: potrebbe essere cambiato mentre eravamo fuori.
    if (state == AppLifecycleState.resumed) {
      context.read<NotificationsSettingsCubit>().aggiornaPermesso();
    }
  }

  Future<void> _onToggle(bool value) async {
    final cubit = context.read<NotificationsSettingsCubit>();
    if (!value) {
      final err = await cubit.disattiva();
      if (err != null && mounted) {
        showAppSnack(context, err, kind: SnackKind.error);
      }
      return;
    }
    // Attivazione: se il permesso non è mai stato chiesto, prima la spiegazione.
    if (cubit.serveSpiegazione) {
      final procedi = await _mostraSpiegazione();
      if (procedi != true) return;
    }
    final err = await cubit.attiva();
    if (!mounted) return;
    if (err != null) {
      showAppSnack(context, err, kind: SnackKind.error);
    } else {
      final st = cubit.state;
      if (st.bloccatoDalSistema) {
        showAppSnack(
          context,
          'Le notifiche sono disattivate nelle impostazioni di sistema.',
          kind: SnackKind.info,
        );
      }
    }
  }

  Future<bool?> _mostraSpiegazione() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Attiva le notifiche'),
        content: const Text(
          'Ti avviseremo per:\n'
          '• apertura e chiusura del mercato\n'
          '• scadenza della formazione\n'
          '• pubblicazione dei punteggi\n'
          '• aggiornamenti della classifica\n'
          '• comunicazioni importanti della lega\n\n'
          'Puoi disattivarle quando vuoi da qui.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non ora'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Attiva'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsSettingsCubit, NotificationsSettingsState>(
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Notifiche',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.brandBlue,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: AppColors.brandBlueSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_rounded,
                  color: AppColors.brandBlue,
                ),
              ),
              title: const Text(
                'Notifiche',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'Ricevi promemoria e aggiornamenti importanti',
              ),
              trailing: state.busy
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Switch(
                      value: state.toggleAcceso,
                      activeThumbColor: AppColors.brandBlue,
                      // Se il sistema blocca, il toggle non è azionabile verso
                      // ON: l'unica via è aprire le impostazioni (banner sotto).
                      onChanged: state.bloccatoDalSistema
                          ? null
                          : (v) => _onToggle(v),
                    ),
            ),
            if (state.bloccatoDalSistema) ...[
              const SizedBox(height: 8),
              StatusBanner(
                kind: StatusKind.warning,
                title: 'Notifiche bloccate dal sistema',
                message:
                    'Le hai disattivate nelle impostazioni di Android. Per '
                    'riceverle, riattivale da lì.',
                action: OutlinedButton.icon(
                  onPressed: () => context
                      .read<NotificationsSettingsCubit>()
                      .apriImpostazioniSistema(),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Apri impostazioni'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
