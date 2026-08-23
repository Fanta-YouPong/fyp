import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../models/app_notification.dart';

/// Riga del centro notifiche.
///
/// **Il non-letto si dice una volta sola.** Prima lo dicevano in tre: l'intera
/// riga tinta di `brandBlueSoft`, il titolo in peso 800, e un pallino blu in
/// coda. Tre segnali per lo stesso stato rendono la lista a chiazze e, quando
/// le non lette sono molte, il colore smette di distinguere alcunché. Resta il
/// **pallino** — che è il segnale del design, accanto al contenuto — più il
/// peso del titolo, che serve a chi non distingue le tinte.
///
/// **La categoria si dice una volta sola.** Era codificata nell'icona colorata
/// in testa *e* ripetuta come etichetta in coda. Ora sta nella riga di data,
/// dove accompagna il quando invece di aprire una terza riga.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    this.now,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  /// Orologio iniettabile per i test.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final nonLetta = !n.isRead;
    final testo = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label:
          '${n.type.categoryLabel}, ${n.title}, '
          '${nonLetta ? 'non letta' : 'letta'}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppLayout.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppLayout.pagePadding,
                vertical: AppSpacing.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pastiglia quadrata a raggio `md`, come ogni altra
                  // pastiglia d'icona del sistema: il cerchio è dell'avatar, e
                  // usarlo anche qui faceva sembrare la notifica una persona.
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceDim,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(n.type.icon, color: n.type.color, size: 21),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          n.title.isEmpty ? n.type.categoryLabel : n.title,
                          style: testo.titleMedium?.copyWith(
                            fontWeight: nonLetta
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        if (n.body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            n.body,
                            style: testo.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${n.type.categoryLabel} · '
                          '${formatNotificaData(n.createdAt, now: now)}',
                          style: testo.bodySmall?.copyWith(
                            fontSize: 11,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (nonLetta) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: const BoxDecoration(
                        color: AppColors.brandBlue,
                        shape: BoxShape.circle,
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
