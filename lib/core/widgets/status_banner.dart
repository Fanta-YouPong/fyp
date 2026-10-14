import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

enum StatusKind { success, warning, error, info }

/// Avviso contestuale nei quattro toni: **sta nel flusso accanto a ciò che
/// descrive, non in cima alla pagina**.
///
/// Geometria del design system: fondo tenue, **bordo pieno di 1px nella
/// tinta** (non la tinta velata, che su alcuni toni spariva), raggio `lg`,
/// icona nella tinta a 21, testo nell'**inchiostro** del tono.
///
/// I tre ruoli di colore sono distinti di proposito: la TINTA fa bordo, icona
/// e titolo; l'INCHIOSTRO scrive il testo. Erano un colore solo — la tinta
/// anche sul corpo — e su `warning` e `error` il testo non reggeva il contrasto
/// AA sul proprio fondo tenue.
///
/// L'azione ha due forme, e non sono intercambiabili:
/// - [actionLabel] + [onAction] è il **link in linea** a destra del testo, la
///   forma canonica del sistema: un rimando, dentro la frase che lo motiva;
/// - [action] è un **widget a piena larghezza sotto il testo**, per quando
///   l'avviso porta l'azione principale del momento («Vai al mercato»).
///
/// La striscia globale di sessione/sola lettura **non è questo componente**: il
/// design system lo dichiara esplicitamente e quel pattern resta nei suoi
/// widget dedicati.
class StatusBanner extends StatelessWidget {
  final StatusKind kind;

  /// Prima riga, in grassetto e nella tinta del tono. Opzionale: il design
  /// system mostra il banner **senza titolo** come forma normale, e col titolo
  /// solo quando l'avviso è il soggetto del blocco.
  final String? title;

  final String? message;

  /// Azione a piena larghezza sotto il testo.
  final Widget? action;

  /// Testo del link in linea a destra.
  final String? actionLabel;
  final VoidCallback? onAction;

  final IconData? icon;

  /// Chevron a destra: la riga intera è toccabile e porta altrove.
  final VoidCallback? onTap;

  /// X in alto a destra: chi legge l'avviso lo può togliere di mezzo. Lo
  /// stato «chiuso» lo tiene chi monta il banner. Solo per avvisi il cui
  /// contenuto resta leggibile altrove: un errore che chiede un'azione non
  /// si chiude, si risolve.
  final VoidCallback? onClose;

  /// Chiave della X, per i test.
  final Key? closeKey;

  const StatusBanner({
    super.key,
    required this.kind,
    this.title,
    this.message,
    this.action,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.onTap,
    this.onClose,
    this.closeKey,
  }) : assert(
         title != null || message != null,
         'Un avviso senza titolo e senza messaggio non dice nulla.',
       );

  ({Color tinta, Color fondo, Color inchiostro, Color bordo, IconData icona})
  get _tono => switch (kind) {
    StatusKind.success => (
      tinta: AppColors.successInk,
      fondo: AppColors.successSoft,
      inchiostro: AppColors.successInk,
      bordo: AppColors.success,
      icona: Icons.check_circle_rounded,
    ),
    StatusKind.warning => (
      tinta: AppColors.warning,
      fondo: AppColors.warningSoft,
      inchiostro: AppColors.warningInk,
      bordo: AppColors.warning,
      icona: Icons.schedule_rounded,
    ),
    StatusKind.error => (
      tinta: AppColors.error,
      fondo: AppColors.errorSoft,
      inchiostro: AppColors.errorInk,
      bordo: AppColors.error,
      icona: Icons.error_outline_rounded,
    ),
    StatusKind.info => (
      tinta: AppColors.brandBlue,
      fondo: AppColors.infoSoft,
      inchiostro: AppColors.infoInk,
      // `infoSoft` è quasi bianco: senza un bordo proprio il banner
      // informativo non avrebbe perimetro.
      bordo: AppColors.infoBorder,
      icona: Icons.info_outline_rounded,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final t = _tono;
    final testo = Theme.of(context).textTheme;

    final corpo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Text(title!, style: testo.titleMedium?.copyWith(color: t.tinta)),
        if (message != null) ...[
          if (title != null) const SizedBox(height: 1),
          Text(
            message!,
            style: testo.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: t.inchiostro,
            ),
          ),
        ],
      ],
    );

    final riga = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon ?? t.icona, color: t.tinta, size: 21),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: corpo),
        if (actionLabel != null) ...[
          const SizedBox(width: AppSpacing.md),
          _AzioneInLinea(
            label: actionLabel!,
            color: t.inchiostro,
            onPressed: onAction,
          ),
        ] else if (onTap != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(Icons.chevron_right_rounded, color: t.tinta, size: 20),
        ],
        if (onClose != null) ...[
          const SizedBox(width: AppSpacing.xs),
          ChiudiAvvisoButton(key: closeKey, color: t.tinta, onPressed: onClose),
        ],
      ],
    );

    final contenuto = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.fondo,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: t.bordo),
      ),
      child: action == null
          ? riga
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                riga,
                const SizedBox(height: AppSpacing.md),
                SizedBox(width: double.infinity, child: action),
              ],
            ),
    );

    if (onTap == null) return contenuto;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: contenuto,
      ),
    );
  }
}

/// Link in linea dell'avviso. È un `TextButton` e non un `Text` con
/// `GestureDetector`: così ha il suo target da 48dp, il ripple e il nodo di
/// accessibilità, senza che il disegno cresca.
class _AzioneInLinea extends StatelessWidget {
  const _AzioneInLinea({
    required this.label,
    required this.color,
    this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        minimumSize: const Size(0, AppLayout.minTouchTarget),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w800,
          decoration: TextDecoration.underline,
        ),
      ),
      child: Text(label),
    );
  }
}

/// La X che chiude un avviso. Piccola nel disegno (icona da 20) ma con
/// l'area di presa piena da 48dp dell'`IconButton`: il bersaglio non si
/// restringe insieme all'icona.
class ChiudiAvvisoButton extends StatelessWidget {
  const ChiudiAvvisoButton({super.key, required this.color, this.onPressed});

  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.close_rounded),
      iconSize: 20,
      color: color,
      tooltip: 'Chiudi avviso',
      onPressed: onPressed,
    );
  }
}
