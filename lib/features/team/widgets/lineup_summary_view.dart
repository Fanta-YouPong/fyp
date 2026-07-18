import 'package:flutter/material.dart';
import '../../../core/constants/fyp_rules.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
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

  bool get _schierata =>
      draft.isTitolariCompleti && draft.isPanchinaCompleta;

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
          _sectionHeader(
              'Titolari', '${draft.titolari.length}/${FypRules.totalTitolari}'),
          for (final p in draft.titolari)
            PlayerRow(
              player: p,
              onTap: onPlayerTap == null ? null : () => onPlayerTap!(p),
            ),
          const SizedBox(height: 8),
          _sectionHeader(
              'Panchina', '${draft.panchina.length}/${FypRules.maxPanchina}'),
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
              style: TextStyle(color: Colors.grey.shade500, fontSize: 15),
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
    final colore = _schierata ? Colors.green : Colors.orange;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colore.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colore.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                  _schierata
                      ? Icons.check_circle_rounded
                      : Icons.pending_rounded,
                  color: colore.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    _schierata
                        ? 'Formazione schierata'
                        : 'Formazione da completare',
                    style: TextStyle(
                        color: colore.shade900,
                        fontWeight: FontWeight.w900,
                        fontSize: 15)),
              ),
            ],
          ),
          if (termine != null) ...[
            const SizedBox(height: 4),
            Text('Modificabile fino a ${formatScadenzaIt(termine)}.',
                style: TextStyle(color: colore.shade900, fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onModifica,
              icon: const Icon(Icons.edit_rounded, size: 18),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.electricBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              label: const Text('MODIFICA FORMAZIONE',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String count) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Colors.black87)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Text(count,
                style: const TextStyle(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w900,
                    fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
