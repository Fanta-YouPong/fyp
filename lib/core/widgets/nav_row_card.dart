import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Riga-card di navigazione verso una destinazione: pastiglia con l'icona,
/// titolo, riga di contesto, chevron.
///
/// È la forma con cui il design system presenta una destinazione dentro il
/// flusso di una pagina (la lega nella Home, l'accesso a una sezione): card
/// bianca con bordo, raggio `lg`, e a sinistra una **pastiglia quadrata a
/// raggio `md`**, non un cerchio. Il cerchio nel sistema è dell'avatar, e
/// usarlo anche qui faceva sembrare l'icona una persona.
///
/// [subtitleColor] esiste perché il contesto della riga può essere un esito —
/// «2ª su 12 · hai superato Marco» — e in quel caso è scritto in
/// `successInk`, non nel grigio dei metadati.
class NavRowCard extends StatelessWidget {
  const NavRowCard({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.subtitleColor,
    this.iconColor = AppColors.brandBlue,
    this.iconBackground = AppColors.brandBlueSoft,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Color iconColor;
  final Color iconBackground;
  final VoidCallback onTap;

  /// Sostituisce il chevron quando la riga porta un valore (un punteggio, una
  /// posizione) invece di essere solo un passaggio.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: testo.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: testo.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: subtitleColor ?? AppColors.textTertiary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              trailing ??
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textDisabled,
                    size: 20,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
