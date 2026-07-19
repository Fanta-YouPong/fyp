import 'package:flutter/material.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_banner.dart';
import '../../../core/utils/date_format_it.dart';
import '../models/lineup_draft.dart';
import 'player_row.dart';

/// Vista di riepilogo READ-ONLY della formazione: titolari e panchina,
/// senza azioni sulle righe. A finestra chiusa non espone messaggi o azioni.
class LineupSummaryView extends StatelessWidget {
  final LineupDraft draft;
  final FinestraSchieramento finestra;

  /// Callback del bottone di modifica; null quando la finestra è chiusa.
  final VoidCallback? onModifica;
  final VoidCallback? onInserisci;
  final ValueChanged<PlayerModel>? onPlayerTap;

  const LineupSummaryView({
    super.key,
    required this.draft,
    required this.finestra,
    this.onModifica,
    this.onInserisci,
    this.onPlayerTap,
  });

  bool get _schierata => draft.isTitolariCompleti && draft.isPanchinaCompleta;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (draft.titolari.isEmpty && draft.panchina.isEmpty)
          _buildEmptyState()
        else ...[
          if (onModifica != null) ...[
            _buildHeaderAperta(),
            const SizedBox(height: 16),
          ],
          SectionHeader(
            title: 'Titolari',
            count: '${draft.titolari.length}/${FypRules.totalTitolari}',
            complete: draft.isTitolariCompleti,
          ),
          for (final p in draft.titolari)
            PlayerRow(
              player: p,
              onTap: onPlayerTap == null ? null : () => onPlayerTap!(p),
            ),
          const SizedBox(height: 8),
          SectionHeader(
            title: 'Panchina',
            count: '${draft.panchina.length}/${FypRules.maxPanchina}',
            complete: draft.isPanchinaCompleta,
          ),
          for (var i = 0; i < draft.panchina.length; i++)
            PlayerRow(
              player: draft.panchina[i],
              orderIndex: i + 1,
              onTap: onPlayerTap == null
                  ? null
                  : () => onPlayerTap!(draft.panchina[i]),
            ),
        ],
      ],
    );
  }

  Widget _buildEmptyState() => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(
          'Nessuna formazione inserita',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textDisabled, fontSize: 15),
        ),
        if (onInserisci != null) ...[
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onInserisci,
            child: const Text('INSERISCI FORMAZIONE'),
          ),
        ],
      ],
    ),
  );

  Widget _buildHeaderAperta() {
    final termine = finestra.termine;
    // Era un Container che leggeva shade50/300/700/900 da un MaterialColor:
    // sfumature che nella palette semantica non esistono. La forma e' quella
    // di StatusBanner (icona + titolo + messaggio + azione), quindi usa
    // quello invece di ricostruirla.
    return StatusBanner(
      kind: _schierata ? StatusKind.success : StatusKind.warning,
      icon: _schierata ? Icons.check_circle_rounded : Icons.pending_rounded,
      title: _schierata ? 'Formazione schierata' : 'Formazione da completare',
      message: termine == null
          ? null
          : 'Modificabile fino a ${formatScadenzaIt(termine)}.',
      action: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onModifica,
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('MODIFICA FORMAZIONE'),
        ),
      ),
    );
  }
}
