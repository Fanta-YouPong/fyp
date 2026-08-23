import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Testata di pagina del design system: superficie bianca, bordo inferiore,
/// titolo, sottotitolo e azioni.
///
/// **Non è una `AppBar`.** Non è un elemento fisso della piattaforma con
/// altezza imposta, non porta il pulsante indietro automatico e non scorre via
/// col contenuto: è la prima delle tre fasce fisse della schermata (barra di
/// stato, testata, barra d'azione in fondo). Le pagine che hanno bisogno del
/// comportamento Material di `AppBar` — scroll-under, azioni di sistema —
/// continuano a usarla; questa serve dove il design mostra una testata con
/// titolo grande e sottotitolo di contesto.
///
/// Il titolo è nello slot `headline` (22/800, tracking negativo): la
/// compattezza dei titoli è parte dell'identità del sistema. Il sottotitolo
/// porta il contesto temporale — «Giornata 6 · 78,5 punti», «Giornata 7 · dalla
/// tua rosa» — ed è la ragione per cui esiste questo componente invece del
/// solo `title` dell'AppBar.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.gap = AppSpacing.md,
    this.padding = const EdgeInsets.fromLTRB(
      AppLayout.pagePadding,
      10,
      AppLayout.pagePadding,
      14,
    ),
    this.prominentSubtitle = false,
  });

  final String title;
  final String? subtitle;

  /// Elemento a sinistra del titolo: un pulsante di chiusura, una freccia
  /// indietro, oppure l'avatar dell'utente.
  final Widget? leading;

  /// Azioni a destra: un bottone ghost, una campanella, una ricerca.
  final Widget? trailing;

  final double gap;
  final EdgeInsetsGeometry padding;

  /// Il sottotitolo sale allo slot `body` (15) invece di `body-sm` (13).
  ///
  /// Serve alla Home, dove sotto «Oggi» c'è il nome della squadra: è
  /// l'identità dell'utente, non un metadato della pagina.
  final bool prominentSubtitle;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              if (leading != null) ...[leading!, SizedBox(width: gap)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: testo.headlineMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style:
                            (prominentSubtitle
                                    ? testo.bodyLarge
                                    : testo.bodySmall)
                                ?.copyWith(color: AppColors.textTertiary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[SizedBox(width: gap), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
