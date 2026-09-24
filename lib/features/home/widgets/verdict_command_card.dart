import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/utils/score_format.dart';
import '../../../core/widgets/command_surface.dart';
import '../../scores/pagelle_logic.dart';

/// Verdetto dell'ultima giornata calcolata, sulla superficie di comando.
///
/// È il blocco che apre la Home quando c'è un risultato: la giornata, quando è
/// stata calcolata, quanto hai fatto, e il passaggio alla pagella. Il totale è
/// il numero più grande dell'app ([AppNumeric.score], 46) perché è il soggetto
/// della schermata.
///
/// Prima questa informazione era una riga bianca in mezzo alla pagina, con il
/// punteggio scritto come delta (`+ 57`) accanto a una freccia verde: si
/// leggeva come una variazione, non come il risultato della giornata, e la
/// superficie di comando era occupata dal countdown della giornata successiva —
/// cioè dall'unica delle due cose che si può ancora vedere altrove.
class VerdictCommandCard extends StatelessWidget {
  const VerdictCommandCard({
    super.key,
    required this.score,
    required this.onOpen,
    this.now,
  });

  final GiornataScoreModel score;

  /// Apre la pagella della giornata mostrata.
  final VoidCallback onOpen;

  /// Iniettabile per i test: `formatTempoFaIt` legge l'orologio di sistema.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final calcolatoAt = score.calcolatoAt;
    // Il voto d'ufficio non è un risultato conquistato e non si annuncia con
    // la spunta verde: il motore lo assegna per formazione o scheda mancante
    // alla deadline, o per iscrizione dopo la deadline (`ufficioMotivo`), ed è
    // un'informazione che l'utente deve capire, non un premio.
    final ufficio = score.ufficio;

    return CommandSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ufficio ? Icons.gavel_rounded : Icons.check_circle_rounded,
                size: 21,
                color: ufficio
                    ? AppColors.onBrandFaint
                    : AppColors.successBright,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  ufficio
                      ? '${etichettaGiornata(score.giornataId)} · voto d\'ufficio'
                      : '${etichettaGiornata(score.giornataId)} calcolata',
                  style: testo.titleMedium?.copyWith(
                    color: ufficio
                        ? AppColors.onBrandMuted
                        : AppColors.successBright,
                  ),
                ),
              ),
              if (calcolatoAt != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  formatTempoFaIt(calcolatoAt, now: now?.call()),
                  style: testo.bodySmall?.copyWith(
                    color: AppColors.onBrandFaint,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const CommandLabel('Hai fatto'),
          const SizedBox(height: 2),
          Text(
            formattaPunti(score.punteggioFinale),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppNumeric.score.copyWith(color: Colors.white),
          ),
          if (ufficio) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              sintesiUfficio(score.ufficioMotivo),
              style: testo.bodySmall?.copyWith(color: AppColors.onBrandMuted),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const ValueKey('verdict-open'),
              onPressed: onOpen,
              // Variante `onBrand`: superficie bianca e inchiostro navy. Un
              // bottone navy su fondo navy non esisterebbe.
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.brandDark,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 21),
              label: Text('Vedi il verdetto', style: testo.labelLarge),
            ),
          ),
        ],
      ),
    );
  }
}
