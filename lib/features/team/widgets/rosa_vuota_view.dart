import 'package:flutter/material.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/category_badge.dart';

/// Squadra · Rosa per chi **non ha ancora nessun atleta**.
///
/// Fino alla 2.1.1 un nuovo iscritto vedeva «Nessun atleta con questi filtri ·
/// Azzera i filtri» senza aver toccato un filtro: lo stato vuoto della ricerca
/// usato per una rosa che semplicemente non esiste ancora. È il primo momento
/// in cui conta spiegare cosa fare (audit UI del 15/10/2026, intervento 3):
/// quanti crediti, quanti atleti per categoria, dove si comprano, e entro
/// quando.
///
/// I numeri arrivano da [FypRules]: la composizione è regolamento, non testo.
class RosaVuotaView extends StatelessWidget {
  const RosaVuotaView({
    super.key,
    required this.finestra,
    required this.onVaiAlMercato,
  });

  /// Per la nota sulla prossima scadenza. Senza giornata in calendario la
  /// nota non c'è: non si inventa una data.
  final FinestraSchieramento finestra;
  final VoidCallback onVaiAlMercato;

  static String get composizione {
    final l = FypRules.rosterCategoryLimits;
    return 'Hai ${FypRules.maxBudget} Fantapalline per '
        '${FypRules.totalRosterSize} atleti: ${l[1]} di 1ª categoria, '
        '${l[2]} di 2ª, ${l[3]} di 3ª e ${l[4]} di 4ª.';
  }

  /// «Senza rosa completa la giornata 2 (sab 17/10 alle 12:00) non ti dà
  /// punti.» `null` senza una giornata con una scadenza nota.
  static String? notaScadenza(FinestraSchieramento finestra) {
    final giornata = finestra.giornataTarget;
    final termine = finestra.termine;
    if (giornata == null || termine == null || finestra.aPronostici) {
      return null;
    }
    return 'Senza rosa completa la giornata ${giornata.numero} '
        '(${formatScadenzaBreveIt(termine)}) non ti dà punti.';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final testo = tema.textTheme;
    final nota = notaScadenza(finestra);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        // `primary`: sta nel corpo del `NestedScrollView` della pagina, e al
        // 200% non entra nell'altezza che resta.
        primary: true,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xl,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - AppSpacing.xl * 2,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.contentMaxWidthMedium,
              ),
              child: Column(
                key: const Key('rosa-vuota'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colori.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${FypRules.totalRosterSize}',
                        style: AppNumeric.price.copyWith(color: colori.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'La tua rosa è ancora vuota',
                    textAlign: TextAlign.center,
                    style: testo.headlineSmall?.copyWith(
                      color: colori.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    composizione,
                    textAlign: TextAlign.center,
                    style: testo.bodyMedium?.copyWith(
                      color: colori.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    key: const Key('rosa-vuota-contatori'),
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final MapEntry(key: cat, value: quota)
                          in FypRules.rosterCategoryLimits.entries)
                        Semantics(
                          label: '$catª categoria: 0 su $quota',
                          excludeSemantics: true,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CategoryBadge(categoria: cat),
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                '0/$quota',
                                style: AppNumeric.vote.copyWith(
                                  fontSize: 15,
                                  color: colori.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('rosa-vuota-mercato'),
                      onPressed: onVaiAlMercato,
                      child: const Text('Vai al mercato'),
                    ),
                  ),
                  if (nota != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      nota,
                      key: const Key('rosa-vuota-scadenza'),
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
