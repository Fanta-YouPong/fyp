import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Voce del pannello contatori: etichetta, valore ("3 / 5"), completamento.
typedef CounterItem = ({String label, String value, bool complete});

/// Header dati su superficie di enfasi navy, condiviso tra il selettore
/// formazione e la pagina acquisti del mercato. Il completamento è segnalato
/// da icona + colore (mai solo colore).
class CountersHeader extends StatelessWidget {
  final List<CounterItem> items;

  /// Widget opzionale a destra (es. budget residuo nel mercato).
  final Widget? trailing;

  const CountersHeader({super.key, required this.items, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.brandDark,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (final item in items) ...[
            Expanded(
              child: Semantics(
                label:
                    '${item.label}: ${item.value}'
                    '${item.complete ? ', completo' : ''}',
                excludeSemantics: true,
                child: Column(
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (item.complete) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Text(
                          item.value,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
