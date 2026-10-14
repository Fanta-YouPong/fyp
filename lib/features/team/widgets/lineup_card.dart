import 'package:flutter/material.dart';

import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/score_colors.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/fascia_badge.dart';
import '../../../core/widgets/player_avatar_circle.dart';

/// Card compatta dello schierato: **la griglia della formazione**, non una
/// riga di elenco.
///
/// È la differenza di composizione più visibile della pagina Squadra. Undici
/// righe a piena larghezza raccontano una lista; una griglia a tre colonne
/// racconta una formazione — si vede *quanti sono* e *come sono distribuiti*
/// fra blocco alto e blocco basso senza contare le righe.
///
/// La media qui è la **cifra sola** nell'inchiostro della sua fascia, non una
/// pastiglia: in una griglia fitta undici pastiglie complete pesano più dei
/// nomi che dovrebbero accompagnare. La pastiglia intera resta nelle righe
/// d'elenco, dove il voto è il soggetto della riga.
class LineupCard extends StatelessWidget {
  const LineupCard({super.key, required this.player, this.onTap});

  final PlayerModel player;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final media = player.media;
    // Le soglie restano in `scoreColor()`: qui si prende la tinta già decisa e
    // se ne ricava solo l'inchiostro accoppiato.
    final inchiostro = AppColors.votePill(scoreColor(media)).inchiostro;

    final contenuto = Padding(
      padding: const EdgeInsets.fromLTRB(11 + AppStroke.spine, 10, 11, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PlayerAvatarCircle(
                avatarUrl: player.avatarUrl,
                name: player.nome,
                radius: 15,
                categoria: player.categoria,
              ),
              // La fascia al posto della sigla di categoria: ne porta la
              // tinta e, come primo numero, la categoria stessa. Pastiglia
              // limitata a 1,3x: in una colonna da un terzo di schermo, oltre
              // quella scala usciva dalla card accanto all'avatar.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: player.fascia != null
                    ? FasciaBadge(
                        fascia: player.fascia!,
                        size: FasciaBadgeSize.compatta,
                      )
                    : CategoryBadge(categoria: player.categoria),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            player.nome,
            // Due righe, non una. In una griglia a tre colonne un nome come
            // «STOYANOV NIAGOL IVAN» su una riga sola diventa «STOYANO…»:
            // sparisce il cognome, cioe' l'unica parte che identifica
            // l'atleta. Il design mostra nomi corti; i nostri non lo sono.
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: testo.titleMedium?.copyWith(fontSize: 14, height: 1.15),
          ),
          const SizedBox(height: 2),
          Text(
            // Numeri all'italiana: la virgola decimale, e S.V. con i punti.
            media == null
                ? 'S.V.'
                : media.toStringAsFixed(1).replaceAll('.', ','),
            style: AppNumeric.vote.copyWith(fontSize: 15, color: inchiostro),
          ),
        ],
      ),
    );

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          children: [
            contenuto,
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: AppStroke.spine,
              child: ColoredBox(color: AppColors.categoria(player.categoria)),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return card;
    // Chiave storica della riga giocatore: `player_detail_sheet_test.dart` e il
    // selettore ci contano, e la formazione ora e' una griglia di card invece
    // che una lista di righe. La chiave segue il giocatore, non il widget.
    return Semantics(
      key: Key('lineup-player-${player.id}'),
      button: true,
      label: player.nome,
      child: Stack(
        children: [
          card,
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
