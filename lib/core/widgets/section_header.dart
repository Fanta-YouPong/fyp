import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Intestazione di sezione: titolo, contesto, conteggio.
///
/// Il conteggio sta **a destra**, in fondo alla riga, non appiccicato al
/// titolo: due sezioni una sotto l'altra allineano così le loro quote in
/// colonna, e si legge a colpo d'occhio quale è completa. Ed è un NUMERO,
/// quindi è scritto in Archivo con cifre tabulari — un `5 / 5` e un `11 / 11`
/// nella stessa colonna devono avere la stessa larghezza.
///
/// Verde quando l'obiettivo è raggiunto, e il colore non è l'unico segnale: la
/// cifra dice comunque quanti su quanti.
class SectionHeader extends StatelessWidget {
  final String title;

  /// Contesto breve dopo il titolo: «1ª e 2ª», «in ordine di subentro».
  /// Il puntino medio lo aggiunge il widget.
  final String? meta;

  final String? count;

  /// `true` quando la sezione ha raggiunto il suo obiettivo.
  final bool complete;

  const SectionHeader({
    super.key,
    required this.title,
    this.meta,
    this.count,
    this.complete = false,
  });

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.xs, 0, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: testo.titleMedium,
            ),
          ),
          if (meta != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                '· $meta',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: testo.bodySmall?.copyWith(color: AppColors.textTertiary),
              ),
            ),
          ],
          const Spacer(),
          if (count != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: complete
                    ? AppColors.successSoft
                    : AppColors.brandBlueSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                count!,
                style: AppNumeric.delta.copyWith(
                  fontSize: 12,
                  color: complete ? AppColors.successInk : AppColors.brandBlue,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
