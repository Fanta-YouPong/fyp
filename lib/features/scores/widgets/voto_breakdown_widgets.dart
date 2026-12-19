import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/player_model.dart';
import '../../../core/services/players_query.dart';
import '../../../core/widgets/player_detail_sheet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/score_colors.dart';
import '../../../core/widgets/vote_badge.dart';
import 'pagella_widgets.dart';

/// Variazione di arrotondamento leggibile anche senza affidarsi al colore.
class VotoDeltaChip extends StatelessWidget {
  const VotoDeltaChip({
    super.key,
    required this.delta,
    this.semanticsLabel,
    this.uniform = false,
  });

  final double delta;
  final String? semanticsLabel;
  final bool uniform;

  @override
  Widget build(BuildContext context) {
    final normalizedDelta = !delta.isFinite || delta.abs() < 0.0000001
        ? 0.0
        : delta;
    final isPositive = normalizedDelta > 0;
    final isNegative = normalizedDelta < 0;
    final value = _formatNumber(normalizedDelta.abs());
    final text = !delta.isFinite
        ? '—'
        : isPositive
        ? '+$value'
        : isNegative
        ? '−$value'
        : '0';
    final defaultSemanticsLabel = roundingSemantics(delta);
    final color = isPositive
        ? scoreColor(8)
        : isNegative
        ? scoreColor(0)
        : scoreColor(null);
    final foregroundColor = isPositive
        ? AppColors.inkBonus
        : isNegative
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
          padding: uniform
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
          alignment: uniform ? Alignment.center : null,
          decoration: BoxDecoration(
            color: pastiglia.fondo,
            borderRadius: BorderRadius.circular(uniform ? 8 : AppRadius.xs),
            border: Border.all(color: color),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((isPositive || isNegative) && (!uniform || text.length <= 6))
                Icon(
                  isPositive
                      ? Icons.arrow_drop_up_rounded
                      : Icons.arrow_drop_down_rounded,
                  color: foregroundColor,
                  size: MediaQuery.textScalerOf(context).scale(16),
                ),
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: AppNumeric.delta.copyWith(
                    fontSize: 12,
                    color: foregroundColor,
                  ),
                ),
              ),
            ],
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
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0);
    final width = 62.0 * scale;
    final height = 34.0 * scale;
    Widget metric(String label, Widget value) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 3),
        SizedBox(width: width, height: height, child: value),
      ],
    );
    final vote = metric(
      'Voto',
      VoteBadge(
        value: slot.votoFinale,
        variant: VoteBadgeVariant.pagella,
        votoPolitico: slot.votoPolitico,
      ),
    );
    final delta =
        breakdown != null && breakdown.datiCompleti && breakdown.delta.isFinite
        ? VotoDeltaChip(delta: breakdown.delta, uniform: true)
        : Semantics(
            label: 'Arrotondamento non disponibile',
            child: const DecoratedBox(
              decoration: BoxDecoration(
                border: Border.fromBorderSide(
                  BorderSide(color: AppColors.voteGrey),
                ),
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: Center(child: Text('—')),
            ),
          );
    final adjustment = metric(
      'Arrot.',
      Tooltip(message: 'Variazione dovuta all’arrotondamento', child: delta),
    );
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [vote, adjustment],
    );
  }
}

String roundingSemantics(double delta) {
  if (!delta.isFinite) return 'Arrotondamento non disponibile';
  final value = _formatNumber(delta.abs());
  if (delta > 0) return 'Arrotondamento più $value';
  if (delta < 0) return 'Arrotondamento meno $value';
  return 'Nessun arrotondamento';
}

Future<void> showVotoBreakdownSheet(
  BuildContext context,
  ScoreDetail slot, {
  String? subtitle,
  PlayerModel? player,
  PlayerModel? titolare,
  bool mostraSubentro = true,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _VotoBreakdownSheet(
      slot: slot,
      subtitle: subtitle,
      subentro: mostraSubentro && slot.sostituito
          ? _Subentro(slot: slot, player: player, titolare: titolare)
          : null,
    ),
  );
}

const _coefficiente = 'coefficienteCampionato';

typedef _RigaVoto = ({String label, String value, int tone, String? note});

_RigaVoto _riga(
  String label,
  double value, {
  bool signed = false,
  String? note,
}) {
  if (!value.isFinite) return (label: label, value: '—', tone: 0, note: note);
  final numero = _normalizedDelta(value);
  final compatto = numero
      .abs()
      .toStringAsFixed(6)
      .replaceFirst(RegExp(r'0+$'), '');
  final testo = (compatto.endsWith('.') ? '${compatto}0' : compatto).replaceAll(
    '.',
    ',',
  );
  final segno = numero < 0
      ? '−'
      : signed && numero > 0
      ? '+'
      : '';
  return (
    label: label,
    value: '$segno$testo',
    tone: signed ? numero.sign.toInt() : 0,
    note: note,
  );
}

// Il breakdown GOV-005 registra valori in milionesimi. Queste somme
// rappresentano i contributi registrati, senza applicare nuove regole.
int _micro(double value) => (value * 1000000).round();
String _senzaRiferimenti(String label) => label
    .replaceAllMapped(
      RegExp(r'\b([ABC][12]?)([MF])\b'),
      (m) => "${m[1]} ${m[2] == 'M' ? 'maschile' : 'femminile'}",
    )
    .replaceAllMapped(
      RegExp(r'\s*—\s*(?:\d+/)*\d{4,}(?:,\s*(\d{1,2}/\d{1,2}))?\s*$'),
      (m) => m[1] == null ? '' : ' · ${m[1]}',
    )
    .trim();

String _eventoBreve(VotoEvento evento) {
  final label = _senzaRiferimenti(evento.label)
      .replaceFirst(RegExp(r' · \d{1,2}/\d{1,2}$'), '')
      .replaceAll('fascia/e', 'fasce')
      .replaceAll('1 fasce', '1 fascia')
      .replaceAllMapped(
        RegExp(r'— (\d+\.\d+):'),
        (m) => '— avversario fascia ${m[1]}:',
      );
  return switch (evento.codice) {
    'jolly' => 'Bonus Jolly',
    'flop' => 'Malus Flop',
    'vittoria' when label == 'Vittoria — avversario fuori listone' =>
      'Vittoria fuori listone',
    'sconfitta' when label == 'Sconfitta — avversario fuori listone' =>
      'Sconfitta fuori listone',
    _ => label.isEmpty ? (evento.valore < 0 ? 'Malus' : 'Bonus') : label,
  };
}

String _conQuantita(String label, int count) {
  if (count == 1) return label;
  final plurale = label == 'Vittoria fuori listone'
      ? 'Vittorie fuori listone'
      : label == 'Sconfitta fuori listone'
      ? 'Sconfitte fuori listone'
      : label;
  return '$plurale ×$count';
}

/// Sintesi visuale degli eventi registrati, senza ricostruire il voto.
class VotoEventSummary extends StatelessWidget {
  const VotoEventSummary({super.key, required this.breakdown});

  final VotoBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = <(String, IconData, Color), int>{};
    final coefficients = <String>{};
    for (final event in breakdown.eventi) {
      final label = _eventoBreve(event);
      final isCoefficient =
          event.codice == _coefficiente || event.codice == 'COEF';
      if (isCoefficient) {
        final factor = event.moltiplicatore;
        final name = label.replaceFirst('Coefficiente ', '');
        coefficients.add(
          factor == null ? name : '$name ×${_formatNumber(factor)}',
        );
        continue;
      }
      final tavolino = label.toLowerCase().contains('a tavolino');
      final key = switch (event.codice) {
        'vittoria' || 'V' => (
          tavolino ? 'Vittoria a tavolino' : 'Vittoria',
          Icons.check_circle_outline,
          AppColors.successInk,
        ),
        'sconfitta' || 'S' => (
          tavolino ? 'Sconfitta a tavolino' : 'Sconfitta',
          Icons.cancel_outlined,
          AppColors.error,
        ),
        'jolly' ||
        'J' => ('Jolly', Icons.add_circle_outline, AppColors.successInk),
        'flop' => ('Flop', Icons.remove_circle_outline, AppColors.error),
        _ => (label, Icons.info_outline, theme.colorScheme.onSurfaceVariant),
      };
      events.update(key, (n) => n + 1, ifAbsent: () => 1);
    }
    Widget item(String label, IconData icon, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: theme.textTheme.bodySmall)),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (events.isNotEmpty)
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final entry in events.entries)
                item(
                  entry.value == 1
                      ? entry.key.$1
                      : '${entry.value} × ${entry.key.$1}',
                  entry.key.$2,
                  entry.key.$3,
                ),
            ],
          ),
        if (coefficients.isNotEmpty) ...[
          if (events.isNotEmpty) const SizedBox(height: 8),
          for (final coefficient in coefficients)
            item(
              'Coefficiente · $coefficient',
              Icons.tune_rounded,
              theme.colorScheme.onSurfaceVariant,
            ),
        ],
        if (!breakdown.datiCompleti)
          Text('Dettaglio parziale', style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _VotoBreakdownSheet extends StatelessWidget {
  const _VotoBreakdownSheet({required this.slot, this.subtitle, this.subentro});

  final ScoreDetail slot;
  final String? subtitle;
  final Widget? subentro;

  @override
  Widget build(BuildContext context) {
    final breakdown = slot.breakdown;
    final breve = <_RigaVoto>[];
    final avanzato = <_RigaVoto>[];
    var incompleto = false;
    if (breakdown != null) {
      if (breakdown.baseDisponibile) {
        breve.add(_riga('Voto base', breakdown.base));
      }
      var totaleEventi = 0;
      var coefficienti = 0;
      final gruppi = <(String, String, int, double?), int>{};
      VotoEvento? precedente;
      for (final evento in breakdown.eventi) {
        final contributo = _micro(evento.valore);
        totaleEventi += contributo;
        final avanzatoLabel = _senzaRiferimenti(evento.label)
            .replaceAll('fascia/e', 'fasce')
            .replaceAll('1 fasce', '1 fascia')
            .replaceAllMapped(
              RegExp(r'— (\d+\.\d+):'),
              (m) => '— avversario fascia ${m[1]}:',
            );
        final fattore = evento.moltiplicatore;
        var nota = fattore == null ? null : '× ${_formatNumber(fattore)}';
        // Il coefficiente specifico di gara segue il proprio evento nel
        // breakdown. Il coefficiente storico globale ha una voce autonoma.
        if (evento.codice == _coefficiente &&
            evento.label.contains(' — ') &&
            precedente != null &&
            const {
              'vittoria',
              'sconfitta',
              'jolly',
              'flop',
            }.contains(precedente.codice)) {
          final applicato = (_micro(precedente.valore) + contributo) / 1000000;
          nota = [
            if (nota != null) nota,
            'Contributo applicato ${_riga('', applicato, signed: true).value}',
          ].join(' · ');
        }
        avanzato.add(
          _riga(
            avanzatoLabel.isEmpty ? _eventoBreve(evento) : avanzatoLabel,
            evento.valore,
            signed: true,
            note: nota,
          ),
        );
        if (evento.codice == _coefficiente) {
          coefficienti += contributo;
        } else {
          final chiave = (
            evento.codice,
            _eventoBreve(evento),
            contributo,
            evento.moltiplicatore,
          );
          gruppi.update(chiave, (n) => n + 1, ifAbsent: () => 1);
        }
        precedente = evento;
      }
      for (final entry in gruppi.entries) {
        final (_, label, contributo, _) = entry.key;
        breve.add(
          _riga(
            _conQuantita(label, entry.value),
            contributo * entry.value / 1000000,
            signed: true,
          ),
        );
      }
      final pre = _micro(breakdown.preArrotondamento);
      final rounding = _micro(breakdown.delta);
      final subtotaleValido =
          breakdown.datiCompleti &&
          _micro(breakdown.base) + totaleEventi == pre;
      final riconciliato =
          subtotaleValido &&
          slot.votoFinale.isFinite &&
          pre + rounding == _micro(slot.votoFinale);
      incompleto = !riconciliato;
      if (riconciliato) {
        breve.add(
          _riga(
            'Adeguamento voto',
            (coefficienti + rounding) / 1000000,
            signed: true,
          ),
        );
      }
      if (subtotaleValido) {
        avanzato.add(
          _riga('Prima dell’arrotondamento', breakdown.preArrotondamento),
        );
      }
      if (riconciliato) {
        avanzato.add(
          _riga(
            'Arrotondamento',
            breakdown.delta,
            signed: true,
            note:
                'Da ${_riga('', breakdown.preArrotondamento).value} '
                'a ${_riga('', slot.votoFinale).value}. '
                'Al mezzo punto più vicino. A metà, al mezzo punto superiore.',
          ),
        );
      }
    }
    final finale = _riga('Voto finale', slot.votoFinale);
    final tema = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: .9,
      child: Material(
        color: tema.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              'Dettaglio voto',
                              style: tema.textTheme.headlineSmall,
                            ),
                          ),
                          if (subtitle case final testo?)
                            Text(testo, style: tema.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(1);
                    final width = (74 * scale)
                        .clamp(0.0, constraints.maxWidth * .46)
                        .toDouble();
                    Widget row(_RigaVoto data, {bool total = false}) =>
                        _ValueRow(data: data, width: width, total: total);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (subentro case final widget?) widget,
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
                          if (breakdown == null)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                'Il dettaglio di bonus e malus non è disponibile per questa giornata.',
                              ),
                            ),
                          for (final data in breve) row(data),
                          const Divider(),
                          row(finale, total: true),
                          if (incompleto)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Il calcolo registrato è incompleto per questo voto.',
                              ),
                            ),
                          if (breakdown != null && avanzato.isNotEmpty)
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              shape: const Border(),
                              collapsedShape: const Border(),
                              expansionAnimationStyle:
                                  MediaQuery.disableAnimationsOf(context)
                                  ? AnimationStyle.noAnimation
                                  : null,
                              title: const Text('Mostra calcolo completo'),
                              children: [
                                if (breakdown.baseDisponibile)
                                  row(_riga('Voto base', breakdown.base)),
                                for (final data in avanzato) row(data),
                                row(finale, total: true),
                                if (breakdown.eventi.any(
                                  (e) =>
                                      e.codice == 'vittoria' ||
                                      e.codice == 'sconfitta',
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      'Avversari e risultati degli incontri non disponibili in questa scheda.',
                                      style: tema.textTheme.bodySmall,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Subentro extends StatefulWidget {
  const _Subentro({required this.slot, this.player, this.titolare});
  final ScoreDetail slot;
  final PlayerModel? player;
  final PlayerModel? titolare;

  @override
  State<_Subentro> createState() => _SubentroState();
}

class _SubentroState extends State<_Subentro> {
  late final Future<List<PlayerModel>>? _giocatori = _caricaMancanti();

  bool get _haTitolare =>
      widget.slot.titolareId.isNotEmpty &&
      widget.slot.titolareId != widget.slot.playerId;

  Future<List<PlayerModel>>? _caricaMancanti() {
    final ids = {
      if (widget.player == null) widget.slot.playerId,
      if (_haTitolare && widget.titolare == null) widget.slot.titolareId,
    }..remove('');
    return ids.isEmpty
        ? null
        : Future.sync(
            () => fetchPlayersByIds(FirebaseFirestore.instance, ids.toList()),
          );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PlayerModel>>(
    future: _giocatori,
    builder: (context, snap) {
      PlayerModel? atleta(String id) =>
          snap.data?.where((p) => p.id == id).firstOrNull;
      final player = widget.player ?? atleta(widget.slot.playerId);
      final titolare = _haTitolare
          ? widget.titolare ?? atleta(widget.slot.titolareId)
          : null;
      final schema = Theme.of(context).colorScheme;
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: schema.primaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              player?.nome.trim().isNotEmpty == true
                  ? player!.nome
                  : 'Subentrato',
              style: TextStyle(
                color: schema.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (titolare != null && titolare.nome.trim().isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: AlignmentDirectional.centerStart,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => showPlayerDetailSheet(context, titolare),
                child: Text('Subentrato per ${titolare.nome}'),
              )
            else
              Text(
                snap.connectionState == ConnectionState.waiting
                    ? 'Caricamento giocatori…'
                    : 'Titolare non disponibile',
                style: TextStyle(color: schema.onPrimaryContainer),
              ),
          ],
        ),
      );
    },
  );
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.data,
    required this.width,
    required this.total,
  });
  final _RigaVoto data;
  final double width;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final tinta = data.tone > 0
        ? scoreColor(8)
        : data.tone < 0
        ? scoreColor(0)
        : colori.outline;
    final fondo = total
        ? colori.primaryContainer
        : data.tone == 0
        ? colori.surfaceContainerHighest
        : AppColors.votePill(tinta).fondo;
    final inchiostro = total
        ? colori.onPrimaryContainer
        : data.tone > 0
        ? AppColors.inkBonus
        : data.tone < 0
        ? AppColors.inkMalus
        : colori.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  style: total
                      ? tema.textTheme.titleMedium
                      : tema.textTheme.bodyMedium,
                ),
                if (data.note case final note?)
                  Text(note, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            key: const ValueKey('voto-sheet-chip'),
            width: width,
            constraints: BoxConstraints(minHeight: total ? 38 : 29),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            decoration: BoxDecoration(
              color: fondo,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: tinta),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                data.value,
                style: AppNumeric.delta.copyWith(
                  color: inchiostro,
                  fontSize: total ? 17 : 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

double _normalizedDelta(double value) {
  return value.abs() < 0.0000001 ? 0.0 : value;
}

String _formatNumber(double value) {
  if (!value.isFinite) return '—';
  final normalized = _normalizedDelta(value);
  final fixed = normalized.toStringAsFixed(6);
  final withoutZeros = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  return withoutZeros.replaceAll('.', ',');
}
