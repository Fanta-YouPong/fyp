import 'package:flutter/material.dart';

import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/player_tile.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_banner.dart';
import '../models/lineup_draft.dart';
import 'lineup_lock_badge.dart';

/// Vista di riepilogo READ-ONLY della formazione: titolari, panchina
/// ordinata e riserve, senza azioni sulle righe. In testa lo stato con il
/// bottone "Modifica formazione" (finestra aperta) o il badge di blocco.
class LineupSummaryView extends StatelessWidget {
  final LineupDraft draft;
  final FinestraSchieramento finestra;

  /// Callback del bottone di modifica; null quando la finestra è chiusa
  /// (al suo posto compare il badge di blocco).
  final VoidCallback? onModifica;

  const LineupSummaryView({
    super.key,
    required this.draft,
    required this.finestra,
    this.onModifica,
  });

  bool get _schierata => draft.isTitolariCompleti && draft.isPanchinaCompleta;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (onModifica != null)
          _buildHeaderAperta()
        else
          LineupLockBadge(finestra: finestra),
        const SizedBox(height: AppSpacing.lg),
        if (draft.titolari.isEmpty && draft.panchina.isEmpty)
          const EmptyState(
            icon: Icons.groups_outlined,
            title: 'Nessuna formazione schierata',
            message: 'Per questo turno non hai ancora schierato la squadra.',
          )
        else ...[
          SectionHeader(
            title: 'Titolari',
            count: '${draft.titolari.length}/${FypRules.totalTitolari}',
            complete: draft.isTitolariCompleti,
          ),
          for (final p in draft.titolari)
            PlayerTile(player: p, showAverage: true),
          const SizedBox(height: AppSpacing.sm),
          SectionHeader(
            title: 'Panchina',
            count: '${draft.panchina.length}/${FypRules.maxPanchina}',
            complete: draft.isPanchinaCompleta,
          ),
          for (var i = 0; i < draft.panchina.length; i++)
            PlayerTile(
              player: draft.panchina[i],
              orderIndex: i + 1,
              showAverage: true,
            ),
          const SizedBox(height: AppSpacing.sm),
          SectionHeader(title: 'Riserve', count: '${draft.riserve.length}'),
          for (final p in draft.riserve) PlayerTile(player: p),
        ],
      ],
    );
  }

  Widget _buildHeaderAperta() {
    final termine = finestra.termine;
    return StatusBanner(
      kind: _schierata ? StatusKind.success : StatusKind.warning,
      icon: _schierata ? Icons.check_circle_rounded : Icons.pending_rounded,
      title: _schierata ? 'Formazione schierata' : 'Formazione da completare',
      message: termine != null
          ? 'Modificabile fino a ${formatScadenzaIt(termine)}.'
          : null,
      action: FilledButton.icon(
        onPressed: onModifica,
        icon: const Icon(Icons.edit_rounded, size: 18),
        label: const Text('Modifica formazione'),
      ),
    );
  }
}
