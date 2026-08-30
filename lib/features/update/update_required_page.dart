import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_snackbar.dart';

/// Apre un indirizzo esterno. Iniettabile perché la pagina sia verificabile
/// senza plugin di piattaforma.
typedef ApriIndirizzo = Future<bool> Function(String indirizzo);

Future<bool> _apriConLauncher(String indirizzo) async {
  final uri = Uri.tryParse(indirizzo);
  if (uri == null) return false;
  try {
    // `externalApplication`: su Android questo fa scegliere l'app Play Store
    // invece della scheda del browser dentro l'app, che per un aggiornamento è
    // il posto sbagliato dove finire.
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // **`launchUrl` non riporta il fallimento con `false`: LANCIA.** Su un
    // dispositivo senza browser, o con lo store disabilitato, arriva una
    // `PlatformException`. Senza questa cattura l'eccezione risalirebbe dal
    // gestore del tocco, il ripiego sugli appunti — che è l'unica altra via
    // d'uscita dal muro — non verrebbe mai eseguito, e all'utente resterebbe
    // un pulsante che non fa niente.
    return false;
  }
}

/// Muro dell'aggiornamento obbligatorio: **l'unica schermata dell'app da cui
/// non si prosegue**.
///
/// Non ha "chiudi", non ha "più tardi" e non ha un ramo facoltativo: per questa
/// release esiste solo l'aggiornamento obbligatorio, e un muro che si può
/// scavalcare non è un muro. Chi arriva qui ha una versione che il backend non
/// serve più; l'unica azione sensata è quella che porta allo store.
///
/// Quando lo store non è raggiungibile — su iOS senza id numerico dichiarato,
/// su web, o se l'apertura fallisce — la pagina **non finge un pulsante**: dice
/// dove andare e offre di copiare l'indirizzo, che è la stessa soluzione già
/// adottata per il contatto di supporto.
class UpdateRequiredPage extends StatelessWidget {
  const UpdateRequiredPage({
    super.key,
    this.titolo,
    this.messaggio,
    this.indirizzoStore,
    this.versioneInstallata,
    this.apri = _apriConLauncher,
  });

  /// Testi dal documento di configurazione. Quando mancano valgono i nostri:
  /// l'admin può spiegare *cosa* cambia, non deve doverlo fare perché la
  /// schermata resti comprensibile.
  final String? titolo;
  final String? messaggio;

  /// Indirizzo dello store. `null` ⇒ nessun pulsante d'azione.
  final String? indirizzoStore;

  /// Riga tecnica in fondo: serve al supporto per capire da cosa si parte.
  final String? versioneInstallata;

  final ApriIndirizzo apri;

  static const Key ctaKey = Key('update-required-cta');
  static const Key copiaKey = Key('update-required-copia');

  Future<void> _aggiorna(BuildContext context) async {
    final indirizzo = indirizzoStore;
    if (indirizzo == null) return;
    final riuscito = await apri(indirizzo);
    if (riuscito || !context.mounted) return;
    // Lo store non si è aperto: invece di lasciare un pulsante che non fa
    // nulla, si consegna l'indirizzo.
    await Clipboard.setData(ClipboardData(text: indirizzo));
    if (!context.mounted) return;
    showAppSnack(
      context,
      'Non è stato possibile aprire lo store: l\'indirizzo è negli appunti.',
      kind: SnackKind.error,
    );
  }

  Future<void> _copia(BuildContext context) async {
    final indirizzo = indirizzoStore;
    if (indirizzo == null) return;
    await Clipboard.setData(ClipboardData(text: indirizzo));
    if (!context.mounted) return;
    showAppSnack(context, 'Indirizzo copiato.');
  }

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colori.surfaceContainerLow,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ContentWidth(
              maxWidth: AppLayout.formMaxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: colori.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.system_update_rounded,
                      size: 48,
                      color: colori.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    titolo ?? 'È necessario aggiornare FantaYouPong',
                    textAlign: TextAlign.center,
                    style: testo.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    messaggio ??
                        'Questa versione dell\'app non è più supportata.\n'
                            'Aggiornala per continuare a giocare: la tua rosa, '
                            'la formazione e i punti restano dove sono.',
                    textAlign: TextAlign.center,
                    style: testo.bodyMedium?.copyWith(
                      color: colori.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  if (indirizzoStore != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: ctaKey,
                        onPressed: () => _aggiorna(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppLayout.minTouchTarget,
                          ),
                        ),
                        child: const Text('Aggiorna l\'app'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      key: copiaKey,
                      onPressed: () => _copia(context),
                      child: const Text('Copia il link dello store'),
                    ),
                  ] else
                    Text(
                      'Apri lo store del tuo dispositivo e installa '
                      'l\'ultima versione di FantaYouPong.',
                      textAlign: TextAlign.center,
                      style: testo.bodySmall?.copyWith(
                        color: colori.onSurfaceVariant,
                      ),
                    ),
                  if (versioneInstallata != null) ...[
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Versione installata: $versioneInstallata',
                      textAlign: TextAlign.center,
                      style: testo.bodySmall?.copyWith(
                        color: colori.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
