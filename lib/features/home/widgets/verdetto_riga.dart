import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';
import '../../scores/pagelle_logic.dart';

/// Il verdetto della giornata precedente **in una riga**, sotto la prossima
/// giornata: «Giornata 1 · calcolata — 83 punti · 11° in classifica ·
/// Verdetto ›».
///
/// A formazioni aperte la card grande in testa è la giornata da preparare
/// (audit UI del 15/10/2026, intervento 9); il risultato già giocato resta
/// subito sotto e porta alla sua pagella. Dopo la deadline, fino alla
/// pubblicazione, la card in testa torna a essere il verdetto.
class VerdettoRiga extends StatelessWidget {
  const VerdettoRiga({
    super.key,
    required this.score,
    required this.onOpen,
    this.posizione,
  });

  final GiornataScoreModel score;

  /// Posizione nella classifica di quella giornata, se nota.
  final int? posizione;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final testo = tema.textTheme;
    final etichetta =
        '${etichettaGiornata(score.giornataId)} · '
        '${score.ufficio ? 'voto d\'ufficio' : 'calcolata'}';
    final esito = [
      '${formattaPunti(score.punteggioFinale)} punti',
      if (posizione != null) '$posizione° in classifica',
    ].join(' · ');
    return Material(
      key: const ValueKey('home-verdetto-riga'),
      color: colori.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colori.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etichetta.toUpperCase(),
                      style: testo.labelSmall?.copyWith(
                        color: colori.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(esito, style: testo.titleMedium),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Verdetto ›',
                style: testo.labelLarge?.copyWith(color: colori.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
