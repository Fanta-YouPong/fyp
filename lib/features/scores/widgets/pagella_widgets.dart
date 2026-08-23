import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_avatar_circle.dart';
import '../../../core/widgets/vote_badge.dart';
import 'voto_breakdown_widgets.dart';

/// Widget condivisi delle pagelle, riusati da Home, Squadra, Dettaglio
/// Giornata e (Fase B) dettaglio Classifica: un'unica resa dei voti così
/// che le schermate restino coerenti.

/// Ruolo di uno slot nella pagella completa (Squadra).
enum RuoloPagella { titolare, panchina, riserva }

/// Card compatta orizzontale per lo slider Home "Le tue pagelle".
class PagellaCompactCard extends StatelessWidget {
  const PagellaCompactCard({
    super.key,
    required this.slot,
    required this.player,
  });

  final ScoreDetail slot;
  final PlayerModel? player;

  @override
  Widget build(BuildContext context) {
    final nome = player?.nome ?? slot.playerId;
    final avatar = player?.avatarUrl ?? '';
    final breakdown = slot.breakdown;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final maxVisibleWidth = MediaQuery.sizeOf(context).width > 122
        ? MediaQuery.sizeOf(context).width - 12
        : 110.0;
    final preferredBreakdownWidth = 184 * textScale;
    final larghezza = breakdown == null
        ? 110.0
        : preferredBreakdownWidth.clamp(110.0, maxVisibleWidth).toDouble();
    // Avatar CONDIVISO, tinto della categoria: era un CircleAvatar con
    // l'icona generica di una persona su fondo blu, cioè lo stesso disegno per
    // tutti e quattro i blocchi. Il ripiego sulle iniziali dice almeno chi è.
    final avatarWidget = PlayerAvatarCircle(
      avatarUrl: avatar,
      name: nome,
      radius: 22,
      categoria: player?.categoria,
    );
    final infoWidget = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          nome,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        Text(
          player != null
              ? '${player!.categoria}ª categoria'
              : (slot.sostituito ? 'Subentrato' : ''),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          // `textDisabled` indica un CONTROLLO DISABILITATO: usarlo come
          // grigio chiaro generico faceva sembrare spenta un'etichetta viva.
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
        ),
      ],
    );
    Widget breakdownSummary() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        VoteBadge(value: slot.votoFinale, variant: VoteBadgeVariant.riga),
        const SizedBox(width: 6),
        VotoDeltaChip(delta: breakdown!.delta),
      ],
    );
    final legacySummaryWidget = VoteBadge(
      value: slot.votoFinale,
      variant: VoteBadgeVariant.riga,
    );
    // spaceBetween + mainAxisSize.min sui blocchi: si adatta all'altezza del
    // ListView senza overflow (i "bottom overflowed by Npx" nascevano dalle
    // altezze fisse che superavano lo spazio disponibile).
    return _PagellaCardSurface(
      width: larghezza,
      margin: const EdgeInsets.only(right: 12),
      padding: breakdown == null
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 12)
          : const EdgeInsets.all(8),
      categoria: player?.categoria,
      semanticsLabel: 'Pagella di $nome',
      semanticsValue: _pagellaSemanticsValue(
        slot,
        ruolo: player != null ? '${player!.categoria}ª categoria' : 'Giocatore',
        statoSubentro: 'Subentrato',
      ),
      onTap: () => showVotoBreakdownSheet(context, slot),
      child: breakdown != null
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    avatarWidget,
                    const SizedBox(width: 10),
                    Expanded(child: infoWidget),
                  ],
                ),
                const SizedBox(height: 6),
                breakdownSummary(),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [avatarWidget, infoWidget, legacySummaryWidget],
            ),
    );
  }
}

/// Card piena di uno slot titolare (Squadra / Dettaglio Giornata): nome,
/// ruolo/subentro/politico/override e voto. [voto] è preso da [slot]; per
/// panchina/riserve senza slot si usa [PagellaRosterRow].
class PagellaSlotCard extends StatelessWidget {
  const PagellaSlotCard({
    super.key,
    required this.slot,
    required this.players,
    this.onPlayerTap,
  });

  final ScoreDetail slot;
  final Map<String, PlayerModel> players;
  final ValueChanged<PlayerModel>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    final effettivo = players[slot.playerId];
    final titolare = players[slot.titolareId];
    final nome = slot.votoPolitico
        ? (titolare?.nome ?? slot.titolareId)
        : (effettivo?.nome ?? slot.playerId);
    final displayedPlayer = slot.votoPolitico ? titolare : effettivo;
    final usaLayoutVerticale =
        slot.breakdown != null && MediaQuery.textScalerOf(context).scale(1) > 1;
    final avatarWidget = CircleAvatar(
      backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
      backgroundImage: effettivo != null && effettivo.avatarUrl.isNotEmpty
          ? NetworkImage(effettivo.avatarUrl)
          : null,
      child: effettivo == null || effettivo.avatarUrl.isEmpty
          ? const Icon(Icons.person, color: AppColors.brandBlue)
          : null,
    );
    final infoWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          nome,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        if (slot.votoPolitico)
          PagellaBadge(
            'Voto politico: nessun sostituto idoneo',
            AppColors.warning,
            AppColors.warningSoft,
          )
        else if (slot.sostituito)
          PagellaBadge(
            'Subentrato per ${titolare?.nome ?? slot.titolareId}',
            AppColors.info,
            AppColors.infoSoft,
          )
        else
          Text(
            effettivo != null
                ? '${effettivo.categoria}ª categoria'
                : 'Titolare',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        if (slot.overrideVoto)
          PagellaBadge(
            'Voto assegnato d\'ufficio dall\'admin',
            AppColors.silver,
            AppColors.silverSoft,
          ),
      ],
    );
    final summaryWidget = usaLayoutVerticale
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VoteBadge(
                value: slot.votoFinale,
                variant: VoteBadgeVariant.pagella,
                votoPolitico: slot.votoPolitico,
              ),
              const SizedBox(height: 6),
              VotoDeltaChip(delta: slot.breakdown!.delta),
            ],
          )
        : VotoBreakdownSummary(slot: slot);

    final playerWidget = displayedPlayer == null || onPlayerTap == null
        ? Row(
            children: [
              avatarWidget,
              const SizedBox(width: 16),
              Expanded(child: infoWidget),
            ],
          )
        : Semantics(
            container: true,
            button: true,
            label: 'Dettaglio giocatore $nome',
            excludeSemantics: true,
            onTap: () => onPlayerTap!(displayedPlayer),
            child: InkWell(
              key: Key('pagella-player-${displayedPlayer.id}'),
              onTap: () => onPlayerTap!(displayedPlayer),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    avatarWidget,
                    const SizedBox(width: 16),
                    Expanded(child: infoWidget),
                  ],
                ),
              ),
            ),
          );

    return _PagellaCardSurface(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      semanticsLabel: 'Pagella di $nome',
      semanticsValue: _pagellaSemanticsValue(
        slot,
        ruolo: effettivo != null
            ? '${effettivo.categoria}ª categoria'
            : 'Titolare',
        statoSubentro: 'Subentrato per ${titolare?.nome ?? slot.titolareId}',
      ),
      excludeChildSemantics: onPlayerTap == null,
      onTap: () => showVotoBreakdownSheet(context, slot),
      child: usaLayoutVerticale
          ? Column(
              children: [
                playerWidget,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: summaryWidget),
              ],
            )
          : Row(
              children: [
                Expanded(child: playerWidget),
                summaryWidget,
              ],
            ),
    );
  }
}

class _PagellaCardSurface extends StatelessWidget {
  const _PagellaCardSurface({
    this.width,
    required this.margin,
    required this.padding,
    required this.semanticsLabel,
    required this.semanticsValue,
    required this.onTap,
    required this.child,
    this.excludeChildSemantics = true,
    this.categoria,
  });

  final double? width;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final String semanticsLabel;
  final String semanticsValue;
  final VoidCallback onTap;
  final Widget child;
  final bool excludeChildSemantics;

  /// Categoria dell'atleta: disegna il **dorso** a sinistra della card.
  ///
  /// È lo stesso segno della riga atleta, e uno slot di pagella è uno dei tre
  /// posti in cui il design system lo ammette. Senza, la card della pagella
  /// era l'unico posto dove un atleta compariva senza la sua categoria.
  final int? categoria;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    final cat = categoria;
    return Container(
      width: width,
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        container: true,
        button: true,
        label: semanticsLabel,
        value: semanticsValue,
        hint: 'Apri il dettaglio del voto',
        onTap: onTap,
        explicitChildNodes: !excludeChildSemantics,
        excludeSemantics: excludeChildSemantics,
        child: Tooltip(
          message: 'Apri dettaglio voto',
          excludeFromSemantics: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              excludeFromSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                // Il dorso e' una striscia in OVERLAY: con
                // `Row(crossAxisAlignment: stretch)` riceverebbe vincoli di
                // altezza tight, che in un contesto non limitato valgono
                // infinito.
                child: cat == null
                    ? Padding(padding: padding, child: child)
                    : Stack(
                        children: [
                          Padding(
                            padding: padding.add(
                              const EdgeInsets.only(left: AppStroke.spine),
                            ),
                            child: child,
                          ),
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: AppStroke.spine,
                            child: ColoredBox(color: AppColors.categoria(cat)),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _pagellaSemanticsValue(
  ScoreDetail slot, {
  required String ruolo,
  required String statoSubentro,
}) {
  final parti = <String>[
    'Voto ${_formatSemanticsNumber(slot.votoFinale)}',
    if (slot.breakdown case final breakdown?) _deltaSemantics(breakdown.delta),
    ruolo,
    if (slot.sostituito) statoSubentro,
    if (slot.votoPolitico) 'Voto politico: nessun sostituto idoneo',
    if (slot.overrideVoto) "Voto assegnato d'ufficio dall'admin",
  ];
  return parti.join('; ');
}

String _deltaSemantics(double delta) {
  final value = _formatSemanticsNumber(delta.abs());
  if (delta > 0) return 'Bonus totale più $value';
  if (delta < 0) return 'Malus totale meno $value';
  return 'Nessun bonus o malus';
}

String _formatSemanticsNumber(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

/// Riga per un giocatore SENZA slot titolare (panchina non subentrata /
/// riserva / non schierato): voto informativo dalla vista pubblica.
class PagellaRosterRow extends StatelessWidget {
  const PagellaRosterRow({
    super.key,
    required this.player,
    required this.ruolo,
    required this.voto,
    this.order,
    this.nota,
    this.onPlayerTap,
  });

  final PlayerModel player;
  final RuoloPagella ruolo;
  final double? voto;
  final int? order;

  /// Annotazione opzionale (es. "Subentrato") mostrata accanto al ruolo.
  final String? nota;
  final ValueChanged<PlayerModel>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    final etichettaRuolo = switch (ruolo) {
      RuoloPagella.titolare => 'Titolare',
      RuoloPagella.panchina => 'Panchina',
      RuoloPagella.riserva => 'Non schierato',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('pagella-roster-player-${player.id}'),
          onTap: onPlayerTap == null ? null : () => onPlayerTap!(player),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (order != null) ...[
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$order',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
                  backgroundImage: player.avatarUrl.isNotEmpty
                      ? NetworkImage(player.avatarUrl)
                      : null,
                  child: player.avatarUrl.isEmpty
                      ? const Icon(
                          Icons.person,
                          color: AppColors.brandBlue,
                          size: 20,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.nome,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        nota != null
                            ? '$etichettaRuolo · $nota · ${player.categoria}ª cat'
                            : '$etichettaRuolo · ${player.categoria}ª cat',
                        style: TextStyle(
                          color: AppColors.textDisabled,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                VoteBadge(value: voto, variant: VoteBadgeVariant.riga),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vista d'ufficio (44): schermata "Formazione non inserita" + card 44 +
/// spiegazione. Usata da Squadra e dal dettaglio Classifica quando
/// `ufficio == true`. NON mostra giocatori né voti individuali.
class UfficioView extends StatelessWidget {
  /// [punteggio] è OBBLIGATORIO: era `= 44`, e un valore predefinito qui e'
  /// una bugia che aspetta. Entrambi i chiamanti passano gia' il punteggio
  /// reale dello score; il default sarebbe servito solo a mostrare 44 a
  /// qualcuno che ha ricevuto altro — per esempio dopo una correzione
  /// amministrativa. Reso obbligatorio, il caso non e' piu' rappresentabile.
  const UfficioView({super.key, required this.punteggio});

  final num punteggio;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 8),
        Icon(Icons.person_off_rounded, size: 56, color: AppColors.textDisabled),
        const SizedBox(height: 12),
        const Text(
          'Formazione non inserita',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.warningSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.warning),
          ),
          child: Row(
            children: [
              const Icon(Icons.gavel, color: AppColors.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${punteggio.toStringAsFixed(0)} punti d\'ufficio',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Nessuna formazione salvata entro la deadline: alla '
                      'squadra è stato assegnato automaticamente il punteggio '
                      'd\'ufficio (regolamento §8.7), senza voti per atleta.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Piccolo badge testuale (subentro/politico/override).
///
/// Prende una coppia esplicita testo/fondo e non un `MaterialColor` con
/// `.shade50`/`.shade800`: quelle sfumature non esistono nella palette
/// semantica, e prenderle da Material significava rientrare dalla finestra
/// nei colori hard-coded.
class PagellaBadge extends StatelessWidget {
  const PagellaBadge(this.testo, this.colore, this.coloreSoft, {super.key});

  final String testo;
  final Color colore;
  final Color coloreSoft;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: coloreSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(testo, style: TextStyle(fontSize: 11, color: colore)),
    );
  }
}
