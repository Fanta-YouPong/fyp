import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/user_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../bloc/notifications_settings_cubit.dart';
import '../models/notification_preferences.dart';
import '../services/notification_permission_service.dart';
import '../services/notification_preferences_service.dart';
import '../services/notifications_coordinator.dart';

/// Invito ad attivare le notifiche, in cima alla Home.
///
/// PERCHE' UN BANNER E NON IL PROMPT DI SISTEMA ALL'AVVIO
///
/// Il permesso Android si puo' chiedere una volta sola: se l'utente nega, il
/// prompt non ricompare piu' e l'unica via restano le impostazioni di
/// sistema. Chiederlo al primo avvio, prima che si capisca cosa fa l'app,
/// e' il modo piu' rapido per raccogliere un "no" definitivo. Il banner
/// spiega prima, chiede dopo, e solo quando l'utente tocca "Attiva".
///
/// QUANDO NON COMPARE
///
/// - notifiche gia' attive;
/// - permesso negato in modo definitivo (chiedere di nuovo non farebbe
///   comparire alcun prompt: si rimanda alle impostazioni);
/// - l'utente l'ha chiuso (scelta ricordata su questo dispositivo).
///
/// Chiuderlo non e' un rifiuto delle notifiche: resta la sezione Notifiche
/// del Profilo, che e' il posto dove si va a cercarle.
class NotificationsPromptBanner extends StatelessWidget {
  const NotificationsPromptBanner({super.key, required this.user});

  final UserModel user;

  /// Chiave del "non mostrarmelo piu'". Per dispositivo, non per account:
  /// il permesso e' del dispositivo.
  static const chiaveNascosto = 'fyp.notifiche.bannerNascosto';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsSettingsCubit(
        uid: user.id,
        preferenzeIniziali: NotificationPreferences(
          enabled: user.notificationsEnabled,
          categories: NotificationPreferences.defaults().categories,
        ),
        permissionService: NotificationPermissionService(),
        preferencesService: NotificationPreferencesService(),
        coordinator: NotificationsScope.of(context),
      )..aggiornaPermesso(),
      child: const _BannerView(),
    );
  }
}

class _BannerView extends StatefulWidget {
  const _BannerView();

  @override
  State<_BannerView> createState() => _BannerViewState();
}

class _BannerViewState extends State<_BannerView> {
  bool _nascostoDaUtente = false;
  bool _prontoLettura = false;

  @override
  void initState() {
    super.initState();
    _leggiPreferenza();
  }

  Future<void> _leggiPreferenza() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _nascostoDaUtente =
            prefs.getBool(NotificationsPromptBanner.chiaveNascosto) ?? false;
        _prontoLettura = true;
      });
    } catch (_) {
      // Preferenze illeggibili: si mostra il banner. Un invito di troppo e'
      // meno grave di un utente che non sa di poterle attivare.
      if (mounted) setState(() => _prontoLettura = true);
    }
  }

  Future<void> _nascondi() async {
    setState(() => _nascostoDaUtente = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(NotificationsPromptBanner.chiaveNascosto, true);
    } catch (_) {
      // Se non si riesce a ricordarlo, tornera' al prossimo avvio: fastidioso,
      // non dannoso.
    }
  }

  Future<void> _attiva(BuildContext context) async {
    final cubit = context.read<NotificationsSettingsCubit>();
    final errore = await cubit.attiva();
    if (!context.mounted) return;
    if (errore != null) {
      showAppSnack(context, errore, kind: SnackKind.error);
      return;
    }
    showAppSnack(context, 'Notifiche attivate.');
  }

  @override
  Widget build(BuildContext context) {
    if (!_prontoLettura || _nascostoDaUtente) return const SizedBox.shrink();

    return BlocBuilder<NotificationsSettingsCubit, NotificationsSettingsState>(
      builder: (context, state) {
        if (state.toggleAcceso) return const SizedBox.shrink();

        // Negato per sempre: l'unica via sono le impostazioni di sistema.
        // Chiedere "Attiva" qui non farebbe comparire alcun prompt, e sembrerebbe
        // un pulsante rotto.
        final bloccato = state.bloccatoDalSistema;
        if (bloccato && !state.enabled) {
          return _cornice(
            icona: Icons.notifications_off_rounded,
            colore: AppColors.textSecondary,
            titolo: 'Notifiche disattivate dal sistema',
            testo:
                'Android le sta bloccando per FantaYouPong. Puoi riattivarle '
                'dalle impostazioni del telefono.',
            azione: TextButton(
              onPressed: context
                  .read<NotificationsSettingsCubit>()
                  .apriImpostazioniSistema,
              child: const Text('Apri impostazioni'),
            ),
          );
        }

        return _cornice(
          icona: Icons.notifications_active_rounded,
          colore: AppColors.brandBlue,
          titolo: 'Non perdere la deadline',
          testo:
              'Attiva le notifiche per sapere quando apre il mercato e quando '
              'sta per scadere il tempo per schierare la formazione.',
          azione: state.busy
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : FilledButton(
                  onPressed: () => _attiva(context),
                  child: const Text('Attiva'),
                ),
        );
      },
    );
  }

  Widget _cornice({
    required IconData icona,
    required Color colore,
    required String titolo,
    required String testo,
    required Widget azione,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colore.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icona, color: colore),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        titolo,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: colore,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Non mostrare più',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: AppColors.textSecondary,
                      onPressed: _nascondi,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                Text(
                  testo,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerLeft, child: azione),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
