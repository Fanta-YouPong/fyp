import 'package:flutter/material.dart';

import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/models/giornata_score_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/score_colors.dart';
import '../../../core/widgets/vote_badge.dart';
import 'pagella_widgets.dart';

/// Delta bonus/malus leggibile anche senza affidarsi al colore.
class VotoDeltaChip extends StatelessWidget {
  const VotoDeltaChip({super.key, required this.delta, this.semanticsLabel});

  final double delta;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final normalizedDelta = delta.abs() < 0.0000001 ? 0.0 : delta;
    final isBonus = normalizedDelta > 0;
    final isMalus = normalizedDelta < 0;
    final value = _formatNumber(normalizedDelta.abs());
    final text = isBonus
        ? '▲ +$value'
        : isMalus
        ? '▼ −$value'
        : '0';
    final defaultSemanticsLabel = isBonus
        ? 'Bonus totale più $value'
        : isMalus
        ? 'Malus totale meno $value'
        : 'Nessun bonus o malus';
    final color = isBonus
        ? scoreColor(8)
        : isMalus
        ? scoreColor(0)
        : scoreColor(null);
    final foregroundColor = isBonus
        ? AppColors.inkBonus
        : isMalus
        ? AppColors.inkMalus
        : AppColors.inkNeutro;

    // Fondo dai TOKEN (`votePill`), non dalla tinta con un'opacita' calcolata:
    // il design system dichiara che l'alpha non regge il contrasto AA su tutte
    // le fasce, ed e' il motivo per cui ogni famiglia ha il suo `-soft`.
    final pastiglia = AppColors.votePill(color);
    return Semantics(
      container: true,
      label: semanticsLabel ?? defaultSemanticsLabel,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: pastiglia.fondo,
            borderRadius: BorderRadius.circular(AppRadius.xs),
            border: Border.all(color: color),
          ),
          child: Text(
            text,
            // E' un NUMERO: Archivo tabulare, come ogni altra cifra dell'app.
            style: AppNumeric.delta.copyWith(
              fontSize: 12,
              color: foregroundColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Riepilogo compatto: voto autoritativo e, quando disponibile, delta.
class VotoBreakdownSummary extends StatelessWidget {
  const VotoBreakdownSummary({super.key, required this.slot});

  final ScoreDetail slot;

  @override
  Widget build(BuildContext context) {
    final breakdown = slot.breakdown;
    if (breakdown == null) {
      return VoteBadge(
        value: slot.votoFinale,
        variant: VoteBadgeVariant.pagella,
        votoPolitico: slot.votoPolitico,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        VoteBadge(
          value: slot.votoFinale,
          variant: VoteBadgeVariant.pagella,
          votoPolitico: slot.votoPolitico,
        ),
        const SizedBox(width: 8),
        VotoDeltaChip(delta: breakdown.delta),
      ],
    );
  }
}

Future<void> showVotoBreakdownSheet(BuildContext context, ScoreDetail slot) {
  return showAppBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    includeCloseButton: false,
    useSafeArea: true,
    builder: (context) => _VotoBreakdownSheet(slot: slot),
  );
}

class _VotoBreakdownSheet extends StatelessWidget {
  const _VotoBreakdownSheet({required this.slot});

  final ScoreDetail slot;

  @override
  Widget build(BuildContext context) {
    final breakdown = slot.breakdown;

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Material(
        color: AppColors.background,
        // Raggio del FOGLIETTO dal token (22): era 24, scritto a mano, e
        // questo era l'unico foglietto dell'app con una curvatura sua.
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppLayout.pagePadding,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Dettaglio voto',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  CloseButton(onPressed: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  children: [
                    if (slot.sostituito)
                      PagellaBadge(
                        'Subentrato per ${slot.titolareId}',
                        AppColors.info,
                        AppColors.infoSoft,
                      ),
                    if (slot.votoPolitico)
                      const PagellaBadge(
                        'Voto politico: nessun sostituto idoneo',
                        AppColors.warning,
                        AppColors.warningSoft,
                      ),
                    if (slot.overrideVoto)
                      const PagellaBadge(
                        "Voto assegnato d'ufficio dall'admin",
                        AppColors.silver,
                        AppColors.silverSoft,
                      ),
                    if (slot.sostituito ||
                        slot.votoPolitico ||
                        slot.overrideVoto)
                      const SizedBox(height: 12),
                    if (breakdown == null) ...[
                      const _FallbackMessage(),
                    ] else ...[
                      _ValueRow(
                        label: 'Voto base',
                        trailing: Text(_formatNumber(breakdown.base)),
                      ),
                      if (breakdown.eventi.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const _SectionTitle('Eventi'),
                        const SizedBox(height: 6),
                        for (final evento in breakdown.eventi)
                          _EventRow(evento: evento),
                      ],
                      const Divider(height: 28),
                      _ValueRow(
                        label: 'Subtotale pre-arrotondamento',
                        trailing: Text(
                          _formatNumber(breakdown.preArrotondamento),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ValueRow(
                        label: 'Arrotondamento',
                        trailing: VotoDeltaChip(
                          delta: slot.votoFinale - breakdown.preArrotondamento,
                          semanticsLabel: _roundingSemantics(
                            slot.votoFinale - breakdown.preArrotondamento,
                          ),
                        ),
                      ),
                    ],
                    const Divider(height: 28),
                    _ValueRow(
                      label: 'Voto finale',
                      trailing: VoteBadge(
                        value: slot.votoFinale,
                        variant: VoteBadgeVariant.pagella,
                        votoPolitico: slot.votoPolitico,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FallbackMessage extends StatelessWidget {
  const _FallbackMessage();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceDim,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Il dettaglio di bonus e malus non è disponibile per questa giornata.',
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    // Slot `label` del sistema: maiuscoletto con il tracking largo. Era un
    // 13/w900, cioe' un peso che nessun ruolo tipografico dell'app usa.
    return Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall,
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        DefaultTextStyle.merge(
          style: const TextStyle(fontWeight: FontWeight.w900),
          child: trailing,
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.evento});

  final VotoEvento evento;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(evento.label),
                if (evento.moltiplicatore != null)
                  Text(
                    '× ${_formatNumber(evento.moltiplicatore!)}',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          VotoDeltaChip(
            delta: evento.valore,
            semanticsLabel: _eventSemantics(evento),
          ),
        ],
      ),
    );
  }
}

String _eventSemantics(VotoEvento evento) {
  final delta = _normalizedDelta(evento.valore);
  final value = _formatNumber(delta.abs());
  if (delta > 0) return 'Bonus evento ${evento.label} più $value';
  if (delta < 0) return 'Malus evento ${evento.label} meno $value';
  return 'Evento ${evento.label} senza bonus o malus';
}

String _roundingSemantics(double value) {
  final delta = _normalizedDelta(value);
  final formatted = _formatNumber(delta.abs());
  if (delta > 0) return 'Arrotondamento più $formatted';
  if (delta < 0) return 'Arrotondamento meno $formatted';
  return 'Nessun arrotondamento';
}

double _normalizedDelta(double value) {
  return value.abs() < 0.0000001 ? 0.0 : value;
}

String _formatNumber(double value) {
  final normalized = _normalizedDelta(value);
  final fixed = normalized.toStringAsFixed(2);
  final withoutZeros = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  return withoutZeros.replaceAll('.', ',');
}
