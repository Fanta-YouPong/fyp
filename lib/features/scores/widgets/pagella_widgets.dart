import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/utils/score_format.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_avatar_circle.dart';
import '../../../core/widgets/player_row_card.dart';
import '../../../core/widgets/vote_badge.dart';
import '../pagelle_logic.dart';
import 'voto_breakdown_widgets.dart';

/// Widget condivisi delle pagelle, riusati da Home, Squadra, Dettaglio
/// Giornata e (Fase B) dettaglio Classifica: un'unica resa dei voti così
/// che le schermate restino coerenti.

/// Numero all'italiana con la virgola decimale, senza lo zero superfluo.
String _numeroIt(double v) =>
    v.toStringAsFixed(v % 1 == 0 ? 0 : 1).replaceAll('.', ',');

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
    final nome = player?.nome ?? 'Giocatore non disponibile';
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
      onTap: () => showVotoBreakdownSheet(context, slot, player: player),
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
    final titolare = slot.sostituito && slot.titolareId == slot.playerId
        ? null
        : players[slot.titolareId];
    final nome = slot.votoPolitico
        ? (titolare?.nome ?? 'Titolare non disponibile')
        : (effettivo?.nome ?? 'Giocatore non disponibile');
    final displayedPlayer = slot.votoPolitico ? titolare : effettivo;
    final usaLayoutVerticale =
        slot.breakdown != null && MediaQuery.textScalerOf(context).scale(1) > 1;
    // AVATAR con le iniziali tinte della categoria: era un `CircleAvatar` con
    // la stessa icona di persona per tutti e undici gli slot.
    final avatarWidget = PlayerAvatarCircle(
      avatarUrl: effettivo?.avatarUrl ?? '',
      name: nome,
      radius: 21,
      categoria: effettivo?.categoria,
    );

    // COME SI E' ARRIVATI A QUEL NUMERO, riga per riga.
    //
    // Il design chiama questo componente «slot di pagella con la sua
    // scomposizione»: sotto il nome sta il conto — voto di base, bonus, malus —
    // non un'etichetta di ruolo. Prima la riga sotto il nome diceva «1ª
    // categoria» (che si vede gia' dal dorso e dall'avatar) oppure una
    // pastiglia di stato, e il conto restava nascosto dietro un tap.
    final breakdown = slot.breakdown;
    final scomposizione = <InlineSpan>[];
    if (breakdown != null) {
      scomposizione.add(
        TextSpan(
          text: '${_numeroIt(breakdown.base)} voto',
          style: const TextStyle(color: AppColors.textTertiary),
        ),
      );
      if (breakdown.delta > 0) {
        scomposizione.add(
          TextSpan(
            text: '  ·  +${_numeroIt(breakdown.delta)} bonus',
            style: const TextStyle(color: AppColors.successInk),
          ),
        );
      } else if (breakdown.delta < 0) {
        // Meno TIPOGRAFICO (−), non il trattino: e' il segno che il design
        // system usa nei numeri.
        scomposizione.add(
          TextSpan(
            text: '  ·  −${_numeroIt(breakdown.delta.abs())} malus',
            style: const TextStyle(color: AppColors.error),
          ),
        );
      }
    }

    final infoWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          nome,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text.rich(
          TextSpan(
            children: scomposizione.isNotEmpty
                ? scomposizione
                : [
                    TextSpan(
                      text: effettivo != null
                          ? '${effettivo.categoria}ª categoria'
                          : 'Titolare',
                    ),
                  ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.textTertiary,
          ),
        ),
      ],
    );

    // Le NOTE stanno sotto la riga, non dentro il nome: sono spiegazioni di
    // cio' che e' successo allo slot, e schiacciate accanto al nome
    // rubavano la riga della scomposizione.
    final note = <(IconData, String, Color)>[
      if (slot.votoPolitico)
        (
          Icons.gavel_rounded,
          'Voto politico: nessun sostituto idoneo',
          AppColors.warning,
        ),
      if (slot.sostituito)
        (
          Icons.swap_vert_rounded,
          titolare == null
              ? 'Titolare non disponibile'
              : 'Subentrato per ${titolare.nome}',
          AppColors.brandBlue,
        ),
      if (slot.overrideVoto)
        (
          Icons.verified_rounded,
          'Voto assegnato d\'ufficio dall\'admin',
          AppColors.textSecondary,
        ),
    ];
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
      categoria: effettivo?.categoria,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      semanticsLabel: 'Pagella di $nome',
      semanticsValue: _pagellaSemanticsValue(
        slot,
        ruolo: effettivo != null
            ? '${effettivo.categoria}ª categoria'
            : 'Titolare',
        statoSubentro: titolare == null
            ? 'Titolare non disponibile'
            : 'Subentrato per ${titolare.nome}',
      ),
      excludeChildSemantics: onPlayerTap == null,
      onTap: () => showVotoBreakdownSheet(
        context,
        slot,
        player: effettivo,
        titolare: titolare,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (usaLayoutVerticale)
            Column(
              children: [
                playerWidget,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: summaryWidget),
              ],
            )
          else
            Row(
              children: [
                Expanded(child: playerWidget),
                summaryWidget,
              ],
            ),
          for (final (icona, testo, tinta) in note) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(icona, size: 18, color: tinta),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    testo,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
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
    this.mostraVoto = true,
  });

  final PlayerModel player;
  final RuoloPagella ruolo;
  final double? voto;
  final int? order;
  final bool mostraVoto;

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
    // RIGA ATLETA condivisa: dorso di categoria, avatar con le iniziali
    // tinte, pastiglia del voto in coda. Era una card a raggio 16 con la
    // solita icona di persona e la riga di contesto scritta con
    // `textDisabled`, il token del controllo DISABILITATO.
    return Padding(
      key: Key('pagella-roster-player-${player.id}'),
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlayerRowCard(
        name: player.nome,
        meta: nota != null
            ? '$etichettaRuolo · $nota · ${player.categoria}ª'
            : '$etichettaRuolo · ${player.categoria}ª',
        categoria: player.categoria,
        avatarUrl: player.avatarUrl,
        index: order == null ? null : '$orderº',
        onTap: onPlayerTap == null ? null : () => onPlayerTap!(player),
        trailing: [
          if (mostraVoto)
            VoteBadge(value: voto, variant: VoteBadgeVariant.riga),
        ],
      ),
    );
  }
}

/// Vista d'ufficio (44): titolo del motivo + card col punteggio +
/// spiegazione. Usata da Squadra e dal dettaglio Classifica quando
/// `ufficio == true`. NON mostra giocatori né voti individuali.
///
/// Titolo e spiegazione dipendono da [motivo] (`ufficioMotivo` dello score);
/// senza motivo — come nel dettaglio Classifica, dove l'entry pubblica non lo
/// porta — il testo resta neutro e non attribuisce alcuna causa (#105).
class UfficioView extends StatelessWidget {
  /// [punteggio] è OBBLIGATORIO: era `= 44`, e un valore predefinito qui e'
  /// una bugia che aspetta. Entrambi i chiamanti passano gia' il punteggio
  /// reale dello score; il default sarebbe servito solo a mostrare 44 a
  /// qualcuno che ha ricevuto altro — per esempio dopo una correzione
  /// amministrativa. Reso obbligatorio, il caso non e' piu' rappresentabile.
  const UfficioView({
    super.key,
    required this.punteggio,
    this.motivo,
    this.header,
  });

  final num punteggio;

  /// `ufficioMotivo` come lo scrive il motore: `formazioneMancante`,
  /// `iscrizioneTardiva`, `schedaMancante`, oppure `null` se non noto.
  final String? motivo;
  final Widget? header;

  static String _spiegazione(String? causa) => causa == null
      ? 'Per questa giornata alla squadra è stato assegnato il punteggio '
            'd\'ufficio, senza voti per atleta.'
      : '$causa: alla squadra è stato assegnato il punteggio d\'ufficio, '
            'senza voti per atleta.';

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (header != null) ...[header!, const SizedBox(height: AppSpacing.lg)],
        const SizedBox(height: 8),
        Icon(Icons.person_off_rounded, size: 56, color: AppColors.textDisabled),
        const SizedBox(height: 12),
        Text(
          titoloUfficio(motivo),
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
                      // NON si arrotonda: il mezzo punto esiste nel
                      // regolamento, e `toStringAsFixed(0)` mostrava 45 a chi
                      // aveva ricevuto 44,5 — un punteggio mai assegnato.
                      '${formattaPunti(punteggio.toDouble())} punti d\'ufficio',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _spiegazione(causaUfficio(motivo)),
                      style: const TextStyle(fontSize: 13),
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
