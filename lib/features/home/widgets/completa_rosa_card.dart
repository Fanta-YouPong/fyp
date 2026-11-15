import 'package:flutter/material.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/command_surface.dart';

/// **Superficie di comando** di Oggi per chi non ha ancora completato la rosa.
///
/// Fino alla 2.1.1 l'invito era un riquadro giallo stretto, «Ultima
/// possibilità», col testo schiacciato su sei righe e «Vai al mercato» piccolo
/// in alto: allarmava anche a due giorni dalla scadenza, e l'unica cosa da
/// fare stava nel posto meno visibile (audit UI del 15/10/2026, intervento 4).
/// Ora è la card in testa: quanti atleti, quanti crediti, una barra di
/// avanzamento, entro quando, e un solo pulsante grande.
///
/// Occupa il posto navy della Home: la prossima giornata, sotto, scende a
/// striscia (una sola superficie di comando per schermata).
class CompletaRosaCard extends StatelessWidget {
  const CompletaRosaCard({
    super.key,
    required this.acquistati,
    required this.onVaiAlMercato,
    this.crediti,
    this.finestra,
    this.mercatoAperto,
  });

  /// Atleti già in rosa.
  final int acquistati;

  /// Crediti residui. `null` = non noti: la riga non li cita.
  final int? crediti;

  /// Per la scadenza della prossima giornata. Senza, la frase non c'è.
  final FinestraSchieramento? finestra;

  /// Tri-stato: `null` = non ancora saputo, e allora non si dice nulla del
  /// mercato. La prima rosa si crea anche a mercato chiuso.
  final bool? mercatoAperto;

  final VoidCallback onVaiAlMercato;

  /// «Entro sab 17/10 alle 12:00 per prendere punti nella giornata 2.»
  static String? scadenza(FinestraSchieramento? finestra) {
    final giornata = finestra?.giornataTarget;
    final termine = finestra?.termine;
    if (giornata == null || termine == null || finestra!.aPronostici) {
      return null;
    }
    return 'Entro ${formatScadenzaBreveIt(termine)} per prendere punti '
        'nella giornata ${giornata.numero}.';
  }

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    // Su navy: il bianco scrive, il blu chiaro accompagna.
    final forte = colori.onInverseSurface;
    final tenue = colori.inversePrimary;
    final totale = FypRules.totalRosterSize;
    final fatti = acquistati.clamp(0, totale);
    final nota = scadenza(finestra);
    return CommandSurface(
      key: const ValueKey('home-roster-incomplete'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const CommandLabel('Primo passo'),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Completa la tua rosa',
            style: testo.headlineSmall?.copyWith(color: forte),
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            label:
                '$fatti atleti su $totale'
                '${crediti == null ? '' : ', $crediti Fantapalline'}',
            excludeSemantics: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                Text(
                  '$fatti',
                  key: const ValueKey('completa-rosa-atleti'),
                  style: AppNumeric.score.copyWith(color: forte),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    [
                      '/ $totale atleti',
                      if (crediti != null) '$crediti Fantapalline',
                    ].join(' · '),
                    style: testo.titleMedium?.copyWith(color: tenue),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              key: const ValueKey('completa-rosa-avanzamento'),
              value: fatti / totale,
              minHeight: 8,
              color: forte,
              backgroundColor: colori.primary,
            ),
          ),
          if (nota != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(nota, style: testo.bodyMedium?.copyWith(color: tenue)),
          ],
          // A mercato chiuso la prima rosa si crea comunque: lo si dice senza
          // allarmare.
          if (mercatoAperto == false) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Il mercato è chiuso, ma la prima rosa puoi crearla ora.',
              style: testo.bodyMedium?.copyWith(color: tenue),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const ValueKey('completa-rosa-mercato'),
              onPressed: onVaiAlMercato,
              // Variante `onBrand`: bianco su navy.
              style: ElevatedButton.styleFrom(
                backgroundColor: colori.surface,
                foregroundColor: colori.inverseSurface,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 21),
              label: Text('Vai al mercato', style: testo.labelLarge),
            ),
          ),
        ],
      ),
    );
  }
}
