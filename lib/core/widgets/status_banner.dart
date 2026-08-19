import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

enum StatusKind { success, warning, error, info }

/// Banner di stato contestuale (successo/attenzione/errore/informazione):
/// icona + titolo + messaggio + azione opzionale. Sostituisce i vari box
/// arancio/verdi costruiti a mano nelle pagine.
class StatusBanner extends StatelessWidget {
  final StatusKind kind;
  final String title;
  final String? message;
  final Widget? action;
  final IconData? icon;

  const StatusBanner({
    super.key,
    required this.kind,
    required this.title,
    this.message,
    this.action,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final (color, softColor, defaultIcon) = switch (kind) {
      StatusKind.success => (
        AppColors.successInk,
        AppColors.successSoft,
        Icons.check_circle_rounded,
      ),
      StatusKind.warning => (
        AppColors.warning,
        AppColors.warningSoft,
        Icons.error_outline_rounded,
      ),
      StatusKind.error => (
        AppColors.error,
        AppColors.errorSoft,
        Icons.error_outline_rounded,
      ),
      StatusKind.info => (
        AppColors.brandBlue,
        AppColors.brandBlueSoft,
        Icons.info_outline_rounded,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: softColor,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon ?? defaultIcon, color: color, size: 22),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(color: color),
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        message!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(width: double.infinity, child: action),
          ],
        ],
      ),
    );
  }
}
