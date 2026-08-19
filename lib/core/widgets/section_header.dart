import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Intestazione di sezione condivisa: titolo + eventuale conteggio ("8/11").
/// Sostituisce le implementazioni duplicate di team_page e lineup_summary_view.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? count;

  /// `true` quando la sezione ha raggiunto il suo obiettivo (conteggio verde).
  final bool complete;

  const SectionHeader({
    super.key,
    required this.title,
    this.count,
    this.complete = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = complete ? AppColors.successInk : AppColors.brandBlue;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (count != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: complete
                    ? AppColors.successSoft
                    : AppColors.brandBlueSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                count!,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
