import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/player_row_card.dart';
import '../../../core/widgets/vote_badge.dart';

/// Riga giocatore dell'area Squadra: **adattatore** del componente condiviso
/// [PlayerRowCard] al modello [PlayerModel].
///
/// Prima era una riga a sé, con la sua superficie bianca, il suo raggio 16, la
/// sua ombra e la sua pastiglia della media disegnata a mano. Erano quattro
/// scelte che il design system prende già — dorso di categoria, raggio `lg`,
/// ombra di riga, `VoteBadge` — e averle duplicate qui significava che la rosa
/// e il selettore mostravano lo stesso atleta in due modi diversi dal resto
/// dell'app.
///
/// **Cosa è cambiato con il redesign**, dichiarato perché il test di
/// regressione lo esige invece di assorbirlo in silenzio:
///
/// | Prima | Ora | Perché |
/// |---|---|---|
/// | nessun segno di categoria | **dorso** di 3px nella tinta della categoria | è il dispositivo visivo del redesign, e la riga atleta è il suo posto |
/// | avatar = icona generica di persona | iniziali su fondo tenue della categoria | la stessa icona per tutti non dice chi è |
/// | `Cat: 1ª M` | `1ª · M` | il puntino medio è il separatore del sistema; «Cat:» è rumore |
/// | media inline nei metadati, `7.5` col punto | `VoteBadge` in coda, `7,5` con la virgola | il design mette il voto in coda come elemento a sé, e i numeri si scrivono all'italiana |
/// | selezionata = verde di riuscita | verde **owned** (`ownedSoft` / `ownedBorder`) | «ce l'hai già» è uno stato permanente, non l'esito di un'azione appena compiuta |
/// | riga non selezionabile = solo opacità | opacità **più il motivo scritto** | ogni divieto porta il suo motivo |
class PlayerRow extends StatelessWidget {
  final PlayerModel player;
  final List<Widget> actions;
  final int? orderIndex;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Media voto viva in coda alla riga: serve a scegliere la formazione senza
  /// uscire dalla schermata.
  final bool showMedia;

  /// Perché questa riga non è selezionabile. Quando c'è, la riga è spenta e
  /// **lo dice**: prima l'unico segnale era un'opacità al 40% e un'icona di
  /// divieto, cioè un rifiuto senza spiegazione.
  final String? disabledReason;

  const PlayerRow({
    super.key,
    required this.player,
    this.actions = const [],
    this.orderIndex,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.showMedia = false,
    this.disabledReason,
  });

  @override
  Widget build(BuildContext context) {
    final bloccato = disabledReason != null;
    return Padding(
      key: Key('lineup-player-${player.id}'),
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlayerRowCard(
        name: player.nome,
        meta: '${player.categoria}ª · ${player.sesso}',
        reason: disabledReason,
        categoria: player.categoria,
        fascia: player.fascia,
        avatarUrl: player.avatarUrl,
        index: orderIndex == null ? null : '$orderIndexº',
        state: bloccato
            ? PlayerRowState.bloccato
            : selected
            ? PlayerRowState.scelto
            : PlayerRowState.normale,
        onTap: bloccato ? null : onTap,
        onLongPress: onLongPress,
        // Nelle liste della Squadra il nome e' il soggetto: per intero.
        nomeIntero: true,
        trailing: [
          if (showMedia)
            VoteBadge(value: player.media, variant: VoteBadgeVariant.riga),
          ...actions,
        ],
      ),
    );
  }
}
