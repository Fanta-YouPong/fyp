import 'package:flutter/material.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';

/// I crediti residui sulla superficie di comando della scelta atleti.
///
/// È il blocco più grande della testata: la cifra si legge prima di ogni
/// altra cosa, e la riga sotto dice se basta per gli slot ancora vuoti — non
/// solo quanto resta. «Ti restano 40 CR» non dice niente se ne servono 45.
class CreditiResidui extends StatelessWidget {
  const CreditiResidui({
    super.key,
    required this.residui,
    required this.minimoNecessario,
  });

  /// Crediti ancora da spendere.
  final int residui;

  /// Crediti minimi per riempire gli slot vuoti con gli atleti più
  /// economici; 0 a rosa completa.
  final int minimoNecessario;

  bool get insufficienti => residui < minimoNecessario;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final chiaro = schema.onInverseSurface;
    final attenuato = chiaro.withValues(alpha: 0.72);
    // Su navy il rosso pieno non regge il contrasto: si usa la sua tinta
    // chiara, come nella testata del Mercato.
    final cifra = insufficienti ? schema.errorContainer : chiaro;

    final String riga;
    if (minimoNecessario == 0) {
      riga =
          'Rosa completa · ${FypRules.maxBudget - residui} spesi su '
          '${FypRules.maxBudget}';
    } else if (insufficienti) {
      riga = 'Non bastano: ne servono $minimoNecessario per gli slot vuoti';
    } else {
      riga = 'Ne servono almeno $minimoNecessario per gli slot vuoti';
    }

    return Semantics(
      container: true,
      label: 'Fantapalline residue: $residui su ${FypRules.maxBudget}. $riga',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            insufficienti
                ? Icons.warning_amber_rounded
                : Icons.account_balance_wallet_rounded,
            color: cifra,
            size: 28,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'FANTAPALLINE RESIDUE',
                  style: testo.labelSmall?.copyWith(color: attenuato),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    // Gia' a 40 punti: oltre 1,3x la cifra non si legge
                    // meglio, spinge solo fuori dallo schermo l'unita'.
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Text(
                        '$residui',
                        key: const ValueKey('crediti-residui-cifra'),
                        style: AppNumeric.score.copyWith(
                          fontSize: 40,
                          color: cifra,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'FP su ${FypRules.maxBudget}',
                        style: testo.bodyMedium?.copyWith(
                          color: attenuato,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  riga,
                  style: testo.bodySmall?.copyWith(
                    color: insufficienti ? schema.errorContainer : attenuato,
                    fontWeight: insufficienti ? FontWeight.w700 : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rapporto fra il prezzo di un atleta e i crediti di chi sceglie.
enum PrezzoStato {
  /// Si può prendere.
  allaPortata,

  /// Costa più dei crediti residui.
  fuoriPortata,

  /// È già in rosa: il prezzo è già stato speso.
  giaInRosa,
}

/// Il prezzo di un atleta nella scelta di mercato, in una pastiglia a destra
/// della riga: è il numero su cui si decide, e stava in coda alla riga di
/// contesto, piccolo come la categoria e il genere.
///
/// Il colore non è l'unico segnale: fuori portata l'importo è barrato, e la
/// riga porta comunque il motivo per esteso («Ti mancano 4 CR»).
class PrezzoCrediti extends StatelessWidget {
  const PrezzoCrediti({super.key, required this.prezzo, required this.stato});

  final int prezzo;
  final PrezzoStato stato;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final (fondo, inchiostro) = switch (stato) {
      PrezzoStato.allaPortata => (schema.primaryContainer, schema.primary),
      PrezzoStato.fuoriPortata => (schema.errorContainer, schema.error),
      PrezzoStato.giaInRosa => (
        schema.surfaceContainerHighest,
        schema.onSurfaceVariant,
      ),
    };
    return Container(
      constraints: const BoxConstraints(minWidth: 64),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        '$prezzo FP',
        textAlign: TextAlign.center,
        style: AppNumeric.rank.copyWith(
          color: inchiostro,
          decoration: stato == PrezzoStato.fuoriPortata
              ? TextDecoration.lineThrough
              : null,
          decorationColor: inchiostro,
        ),
      ),
    );
  }
}
