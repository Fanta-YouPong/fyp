import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'startup.dart';

/// Schermata di avvio fallito, sullo stesso sfondo del loader.
///
/// Usata sia quando cade l'inizializzazione di Firebase (prima che l'app
/// esista) sia quando il bootstrap supera il tempo massimo di attesa.
class BootstrapErrorView extends StatelessWidget {
  const BootstrapErrorView({
    super.key,
    required this.failure,
    required this.onRetry,
    this.retrying = false,
  });

  final BootstrapFailure failure;
  final VoidCallback onRetry;

  /// Disabilita il pulsante mentre un tentativo è già in corso: evita retry
  /// simultanei sullo stesso stato.
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    // SUPERFICIE MATERIAL, e non è una formalità: senza, il `DefaultTextStyle`
    // in vigore qui è il ripiego di Flutter — «fallback style; consider
    // putting your text in a Material», monospace 48px rosso con doppia
    // sottolineatura gialla. Ogni testo di questa schermata portava uno stile
    // esplicito e il ripiego non si vedeva, ma bastava aggiungere una riga
    // senza stile per ritrovarselo addosso nella PRIMA schermata che l'utente
    // incontra quando qualcosa non va.
    //
    // Trasparente di proposito: il fondo è il gradiente qui sotto, e questa
    // vista è montata anche SOPRA l'app (bootstrap_gate), dove un secondo
    // Scaffold sarebbe di troppo.
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 0.9,
            colors: [AppColors.loaderBgCenter, AppColors.loaderBgEdge],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    failure == BootstrapFailure.network
                        ? Icons.wifi_off_rounded
                        : Icons.error_outline_rounded,
                    color: Colors.white,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    bootstrapFailureMessage(failure),
                    textAlign: TextAlign.center,
                    // Dal tema, non a mano: questa schermata vive fuori dall'app
                    // ma è pur sempre l'app, e deve avere la sua tipografia. Il
                    // colore resta esplicito perché il fondo è scuro e quello
                    // del tema è pensato per superfici chiare.
                    style: testo.bodyLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: retrying ? null : onRetry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.metallicGold,
                      foregroundColor: Colors.black87,
                      disabledBackgroundColor: AppColors.metallicGold
                          .withValues(alpha: 0.5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      retrying ? 'RIPROVO…' : 'RIPROVA',
                      style: testo.labelLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
