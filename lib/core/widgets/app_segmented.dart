import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Una voce del selettore.
class SegmentedItem {
  const SegmentedItem({required this.id, required this.label, this.key});

  final String id;
  final String label;

  /// Chiave stabile del bottone, per i test e per l'automazione.
  final Key? key;
}

/// Forma del selettore.
enum SegmentedVariant {
  /// Sottolineatura: sta appeso alla testata e divide **il contenuto della
  /// pagina** (Formazione | Rosa | Pagelle). Occupa tutta la larghezza e ha
  /// il bordo inferiore della testata.
  sottolineatura,

  /// Pastiglia: sta **dentro** il contenuto e cambia la vista di un elenco
  /// (Utenti | Atleti). Vive su una traccia attenuata.
  pastiglia,
}

/// Selettore a due o tre voci: **una sola scelta attiva**.
///
/// Le due forme non sono uno stile a scelta. La sottolineatura è la
/// navigazione di primo livello della schermata e sta attaccata alla testata;
/// la pastiglia è un filtro di vista e sta nel flusso. Usarle al contrario fa
/// sembrare un filtro una sezione, e viceversa.
///
/// L'altezza minima è quella del target touch: il disegno del design system è
/// più basso, e l'accessibilità prevale.
class AppSegmented extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.variant = SegmentedVariant.pastiglia,
    this.enabled = true,
  });

  final List<SegmentedItem> items;
  final String value;
  final ValueChanged<String> onChanged;
  final SegmentedVariant variant;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return variant == SegmentedVariant.sottolineatura
        ? _sottolineatura(context)
        : _pastiglia(context);
  }

  Widget _sottolineatura(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          for (final i in items)
            Expanded(
              child: _Voce(
                item: i,
                attiva: i.id == value,
                enabled: enabled,
                onTap: () => onChanged(i.id),
                builder: (attiva, colore) => Container(
                  height: AppLayout.minTouchTarget,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: attiva
                            ? AppColors.brandBlue
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    i.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: attiva ? FontWeight.w800 : FontWeight.w500,
                      color: colore,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pastiglia(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceDim,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          for (final i in items)
            Expanded(
              child: _Voce(
                item: i,
                attiva: i.id == value,
                enabled: enabled,
                onTap: () => onChanged(i.id),
                builder: (attiva, colore) => Container(
                  height: AppLayout.minTouchTarget - 2 * AppSpacing.xs,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: attiva ? AppColors.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    boxShadow: attiva
                        ? const [
                            BoxShadow(
                              color: Color(0x140F172A),
                              blurRadius: 2,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    i.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: attiva ? FontWeight.w800 : FontWeight.w600,
                      color: colore,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Voce extends StatelessWidget {
  const _Voce({
    required this.item,
    required this.attiva,
    required this.enabled,
    required this.onTap,
    required this.builder,
  });

  final SegmentedItem item;
  final bool attiva;
  final bool enabled;
  final VoidCallback onTap;
  final Widget Function(bool attiva, Color colore) builder;

  @override
  Widget build(BuildContext context) {
    final colore = !enabled
        ? AppColors.textDisabled
        : attiva
        ? AppColors.brandBlue
        : AppColors.textSecondary;
    return Semantics(
      key: item.key,
      button: true,
      selected: attiva,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: builder(attiva, colore),
        ),
      ),
    );
  }
}
