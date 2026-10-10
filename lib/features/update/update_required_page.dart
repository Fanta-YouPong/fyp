import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';

import '../../core/animations/fyp_loader/fyp_loader_spec.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/brand_scene.dart';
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
/// **Il tono è quello di una buona notizia, non di un errore.** Lo sfondo è la
/// scena di marca dell'avvio, il disegno è la stessa racchetta, e il testo
/// parla di novità: chi la vede deve pensare «c'è qualcosa di nuovo», non «si
/// è rotto qualcosa». Titolo, messaggio e novità arrivano dal pannello
/// (gestfyp, Manutenzione → Aggiornamento obbligatorio); senza, valgono i
/// nostri.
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
    this.novita = const [],
    this.indirizzoStore,
    this.versioneInstallata,
    this.apri = _apriConLauncher,
  });

  /// Testi dal documento di configurazione. Quando mancano valgono i nostri:
  /// l'admin può spiegare *cosa* cambia, non deve doverlo fare perché la
  /// schermata resti comprensibile.
  final String? titolo;
  final String? messaggio;

  /// Righe «Cosa c'è di nuovo». Vuoto ⇒ il riquadro non c'è.
  final List<String> novita;

  /// Indirizzo dello store. `null` ⇒ nessun pulsante d'azione.
  final String? indirizzoStore;

  /// Riga tecnica in fondo: serve al supporto per capire da cosa si parte.
  final String? versioneInstallata;

  final ApriIndirizzo apri;

  static const Key ctaKey = Key('update-required-cta');
  static const Key copiaKey = Key('update-required-copia');
  static const Key novitaKey = Key('update-required-novita');

  /// Testi predefiniti, gli stessi dell'anteprima nel pannello.
  static const String titoloPredefinito = 'È arrivata una nuova versione!';
  static const String messaggioPredefinito =
      'Abbiamo preparato qualche novità per te. Aggiorna l\'app per '
      'continuare a giocare: ci vuole un minuto, e rosa, formazione e punti '
      'restano dove sono.';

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
    final testo = Theme.of(context).textTheme;
    // La scena cede spazio sui telefoni piccoli: il pulsante deve restare a
    // portata senza scorrere.
    final lato = (MediaQuery.sizeOf(context).shortestSide * 0.48).clamp(
      120.0,
      220.0,
    );

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: BrandScene.sfondo),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.xxl,
              ),
              child: ContentWidth(
                maxWidth: AppLayout.formMaxWidth,
                child: _Entrata(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Etichetta(testo: testo),
                      const SizedBox(height: AppSpacing.lg),
                      ExcludeSemantics(
                        child: Image.asset(
                          FypLoaderSpec.fallback,
                          width: lato,
                          height: lato,
                          cacheWidth:
                              (lato * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          errorBuilder: (_, _, _) =>
                              SizedBox.square(dimension: lato),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        titolo ?? titoloPredefinito,
                        textAlign: TextAlign.center,
                        style: testo.headlineSmall?.copyWith(
                          color: BrandScene.inchiostro,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        messaggio ?? messaggioPredefinito,
                        textAlign: TextAlign.center,
                        style: testo.bodyLarge?.copyWith(
                          color: BrandScene.inchiostroTenue,
                          height: 1.45,
                        ),
                      ),
                      if (novita.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xl),
                        _Novita(righe: novita, testo: testo),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                      if (indirizzoStore != null) ...[
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: ctaKey,
                            onPressed: () => _aggiorna(context),
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Aggiorna ora'),
                            style: FilledButton.styleFrom(
                              backgroundColor: BrandScene.azione,
                              foregroundColor: BrandScene.suAzione,
                              minimumSize: const Size.fromHeight(56),
                              textStyle: testo.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.xl,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(
                          key: copiaKey,
                          onPressed: () => _copia(context),
                          style: TextButton.styleFrom(
                            foregroundColor: BrandScene.inchiostroTenue,
                            textStyle: testo.labelLarge,
                          ),
                          child: const Text('Copia il link dello store'),
                        ),
                      ] else
                        Text(
                          'Apri lo store del tuo telefono e installa '
                          'l\'ultima versione di FantaYouPong.',
                          textAlign: TextAlign.center,
                          style: testo.bodyMedium?.copyWith(
                            color: BrandScene.inchiostro,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (versioneInstallata != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Versione installata: $versioneInstallata',
                          textAlign: TextAlign.center,
                          style: testo.bodySmall?.copyWith(
                            color: BrandScene.inchiostroDebole,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastiglia «Nuova versione» sopra la scena.
class _Etichetta extends StatelessWidget {
  const _Etichetta({required this.testo});

  final TextTheme testo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: BrandScene.riquadro,
      border: Border.all(color: BrandScene.bordoRiquadro),
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.auto_awesome_rounded,
          size: 16,
          color: BrandScene.inchiostro,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          'Nuova versione',
          style: testo.labelLarge?.copyWith(color: BrandScene.inchiostro),
        ),
      ],
    ),
  );
}

/// Riquadro «Cosa c'è di nuovo».
class _Novita extends StatelessWidget {
  const _Novita({required this.righe, required this.testo});

  final List<String> righe;
  final TextTheme testo;

  @override
  Widget build(BuildContext context) => Container(
    key: UpdateRequiredPage.novitaKey,
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: BrandScene.riquadro,
      border: Border.all(color: BrandScene.bordoRiquadro),
      borderRadius: BorderRadius.circular(AppRadius.xl),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cosa c\'è di nuovo',
          style: testo.titleSmall?.copyWith(
            color: BrandScene.inchiostro,
            fontWeight: FontWeight.w700,
          ),
        ),
        for (final riga in righe)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: BrandScene.spunta,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    riga,
                    style: testo.bodyMedium?.copyWith(
                      color: BrandScene.inchiostroTenue,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Ingresso morbido: dissolvenza e piccola salita. Chi ha chiesto di ridurre
/// le animazioni vede la schermata subito, ferma.
class _Entrata extends StatelessWidget {
  const _Entrata({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 16),
          child: child,
        ),
      ),
    );
  }
}
