import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/animations/fyp_loader/fyp_loader_spec.dart';
import '../../core/theme/app_colors.dart';

/// Schermata d'avvio: **una posa ferma, non una scena da guardare**.
///
/// ## Perché statica
///
/// L'animazione nativa ([FypLoaderAnimation]) resta nel repository ed è
/// interamente collaudata, ma non è più ciò che copre l'avvio. Il motivo non è
/// estetico, è strutturale: quella coreografia **non ha pose stabili
/// intermedie** — lo dichiara il suo stesso pacchetto di design, e per questo
/// il gate era obbligato a farla finire prima di uscire. Il costo era un
/// tempo minimo a schermo di circa 875 ms (la scena intera, accelerata di
/// 1,6×) anche quando il bootstrap si chiudeva in 340 ms. Un'attesa
/// fabbricata, sopra un'attesa reale già finita.
///
/// Una posa ferma non ha quel problema: si può togliere in **qualunque
/// istante** senza tagliare nulla a metà. Così la durata della schermata
/// d'avvio smette di essere una scelta di regia e torna a dipendere dal
/// lavoro vero.
///
/// Sopra a quel tempo c'è un solo pavimento dichiarato — la richiesta del
/// titolare del 18/09/2026 (#117), `FypLoaderSpec.durataMinimaSchermataAvvio`
/// — e lo applica il gate, non questa schermata: qui non si sa nulla di
/// quando l'avvio sia concluso, ed è giusto che resti così.
///
/// ## Il primo frame non dipende da alcun asset
///
/// Il gradiente si disegna subito, ed è la stessa tinta dello splash nativo
/// (`fyp_splash_bg` su Android, `LaunchScreen` su iOS, `body` su web): il
/// passaggio dal processo nativo a Flutter non produce alcun lampo. La scena
/// dipinta arriva quando la decodifica è pronta e si dissolve dentro; se il
/// bootstrap finisce prima, non la si vede affatto — ed è corretto così,
/// perché nessuno stava aspettando lei.
///
/// L'asset è [FypLoaderSpec.fallback], già nel bundle e già la resa statica
/// approvata di questa schermata: è la stessa che l'app mostra a chi ha
/// chiesto al sistema di ridurre le animazioni.
class FypStartupScreen extends StatefulWidget {
  const FypStartupScreen({super.key, this.precacheAssets = true});

  /// Chiave della scena dipinta, così i test possono verificarne la comparsa
  /// senza ispezionare i pixel.
  static const Key sceneKey = Key('fyp-startup-scene');

  /// Chiave dell'indicatore di caricamento sotto la scena.
  static const Key indicatoreKey = Key('fyp-startup-indicatore');

  /// Il precaching richiede `runAsync` nel binding di test: i widget test lo
  /// disattivano e la scena compare subito. Stessa scelta — e stesso motivo —
  /// di [FypLoaderAnimation].
  final bool precacheAssets;

  @override
  State<FypStartupScreen> createState() => _FypStartupScreenState();
}

/// Altezza riservata all'indicatore sotto la scena (e, uguale, sopra).
const double _spazioIndicatore = 56;

class _FypStartupScreenState extends State<FypStartupScreen> {
  bool _dipendenzeRisolte = false;
  bool _scenaPronta = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_dipendenzeRisolte) return;
    _dipendenzeRisolte = true;

    if (!widget.precacheAssets) {
      _scenaPronta = true;
      return;
    }
    _precarica();
  }

  /// Decodifica la scena fuori dal primo frame.
  ///
  /// Non c'è alcun budget né timeout, e non serve: **niente aspetta questo
  /// risultato**. Se la decodifica è lenta si resta sul gradiente, se fallisce
  /// pure. L'uscita dalla schermata d'avvio la decide il bootstrap, non
  /// l'immagine.
  Future<void> _precarica() async {
    final provider = _provider(context);
    try {
      await precacheImage(provider, context);
    } catch (_) {
      // Un asset non decodificabile è già coperto dall'`errorBuilder`: si
      // resta sul gradiente invece di far fallire l'avvio.
    }
    if (mounted) setState(() => _scenaPronta = true);
  }

  /// Ridimensiona in fase di decodifica: la sorgente è 600×600 e senza
  /// `cacheWidth` occuperebbe una bitmap molto più grande di quanto si disegni.
  ImageProvider _provider(BuildContext context) => ResizeImage(
    const AssetImage(FypLoaderSpec.fallback),
    width: (_lato(context) * MediaQuery.devicePixelRatioOf(context)).round(),
    allowUpscaling: false,
  );

  /// Lato della scena quadrata.
  ///
  /// La misura del pacchetto (≈337 px) è più larga di un telefono da 320 px:
  /// lì la scena uscirebbe dallo schermo. Si riduce al bisogno invece di
  /// lasciarla debordare.
  double _lato(BuildContext context) {
    final schermo = MediaQuery.sizeOf(context).shortestSide;
    return math.min(
      FypLoaderSpec.sceneSize(FypLoaderSpec.paddleCanvas),
      schermo * 0.72,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lato = _lato(context);
    // Chi ha chiesto di ridurre le animazioni non vede nemmeno la dissolvenza:
    // la scena c'è o non c'è.
    final senzaMovimento = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Caricamento di FantaYouPong',
      liveRegion: true,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 0.9,
            colors: [AppColors.loaderBgCenter, AppColors.loaderBgEdge],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Lo stesso ingombro dell'indicatore, sopra: la scena resta al
              // centro esatto dello schermo, dove la lascia lo splash nativo.
              const SizedBox(height: _spazioIndicatore),
              SizedBox(
                width: lato,
                height: lato,
                child: AnimatedOpacity(
                  opacity: _scenaPronta ? 1 : 0,
                  duration: senzaMovimento
                      ? Duration.zero
                      : const Duration(milliseconds: 120),
                  child: _scenaPronta
                      ? Image(
                          key: FypStartupScreen.sceneKey,
                          image: _provider(context),
                          width: lato,
                          height: lato,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        )
                      : null,
                ),
              ),
              // Il segno che l'app sta lavorando. La posa ferma, da sola,
              // per 2,5 secondi sembrava un'app bloccata (segnalazione del
              // titolare del 10/10/2026). Chi ha chiesto di ridurre le
              // animazioni non lo vede: un indicatore che gira è movimento.
              SizedBox(
                height: _spazioIndicatore,
                child: senzaMovimento
                    ? null
                    : Center(
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            key: FypStartupScreen.indicatoreKey,
                            strokeWidth: 2.5,
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimary.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
