import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Riga di impostazione: icona, etichetta, valore, chevron.
///
/// Va montata dentro un [SettingsGroup], che le raccoglie in una card e mette
/// il divisore fra una e l'altra. Da sola non ha bordo: il perimetro è del
/// gruppo, non della riga — e un elenco di card separate, una per voce, è
/// esattamente ciò che il design system evita in una pagina di impostazioni.
///
/// [tone] `danger` è per le azioni che tolgono qualcosa (uscire, eliminare):
/// l'icona e l'etichetta passano al rosso e **il chevron sparisce**, perché
/// non si sta andando da nessuna parte.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.danger = false,
    this.trailing,
  });

  final IconData icon;
  final String label;

  /// Valore a destra dell'etichetta: la versione, «3 attive», lo stato.
  final String? value;

  final VoidCallback? onTap;
  final bool danger;

  /// Sostituisce il chevron: uno switch, uno spinner.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final colore = danger ? AppColors.error : AppColors.textPrimary;
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              Icon(icon, size: 21, color: colore),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  label,
                  style: testo.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colore,
                  ),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  value!,
                  style: testo.bodySmall?.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                trailing!,
              ] else if (!danger && onTap != null) ...[
                const SizedBox(width: AppSpacing.sm),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textDisabled,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Gruppo di righe di impostazione: **una card, non una card per voce**.
///
/// Il perimetro appartiene al gruppo e il divisore separa le righe al suo
/// interno. Prima erano `ListTile` sciolte su fondo pagina, separate da
/// `Divider(height: 32)` e da intestazioni in blu peso 700: la pagina si
/// leggeva come un elenco piatto, senza che si capisse dove finisse una
/// sezione e cominciasse l'altra.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: AppColors.border),
            children[i],
          ],
        ],
      ),
    );
  }
}
