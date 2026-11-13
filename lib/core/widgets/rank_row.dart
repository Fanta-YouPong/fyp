import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'player_avatar_circle.dart';

/// Tono della riga di contesto sotto il nome.
enum RankMetaTone { neutro, riuscita, errore, brand }

/// **Riga di classifica**: posizione, squadra, punteggio.
///
/// La riga «sei tu» **non è una riga diversa**: è la stessa riga su superficie
/// navy. È il modo in cui il design system la fa risaltare senza inventarle una
/// forma propria — chi scorre riconosce la struttura e vede solo che quella lì
/// è la sua.
///
/// Il podio ha i suoi tre inchiostri, **separati dalle categorie atleta**: la
/// 1ª categoria è un attributo permanente dell'atleta, il primo posto è un
/// esito che cambia ogni giornata. Coincidevano, e la coincidenza faceva sì che
/// ritoccare il podio ridipingesse le categorie.
class RankRow extends StatelessWidget {
  const RankRow({
    super.key,
    required this.position,
    required this.name,
    required this.score,
    this.meta,
    this.nameBadge,
    this.metaTone = RankMetaTone.neutro,
    this.scoreSub,
    this.avatarUrl = '',
    this.isMe = false,
    this.dim = false,
    this.accent,
    this.onTap,
  });

  final int position;
  final String name;

  /// Punteggio, **già formattato**: la riga non decide come si scrive un
  /// numero, e all'italiana lo scrive `formattaPunti`.
  final String score;

  final String? meta;
  final Widget? nameBadge;
  final RankMetaTone metaTone;

  /// Seconda riga sotto il punteggio (il distacco, la variazione).
  final String? scoreSub;

  final String avatarUrl;

  /// La riga dell'utente che sta guardando.
  final bool isMe;

  /// Riga attenuata: c'è, ma non è il soggetto (i vicini di classifica).
  final bool dim;

  /// Tinta della vista: il blu di brand per la generale, l'accento viola per la
  /// classifica di giornata. Serve a non confondere due classifiche diverse.
  final Color? accent;

  final VoidCallback? onTap;

  ({Color fondo, Color inchiostro}) get _casella {
    if (isMe) {
      return (fondo: AppColors.onBrandVeil, inchiostro: Colors.white);
    }
    return switch (position) {
      1 => (fondo: AppColors.podiumGoldSoft, inchiostro: AppColors.podiumGold),
      2 => (
        fondo: AppColors.podiumSilverSoft,
        inchiostro: AppColors.podiumSilver,
      ),
      3 => (
        fondo: AppColors.podiumBronzeSoft,
        inchiostro: AppColors.podiumBronze,
      ),
      _ => (fondo: Colors.transparent, inchiostro: AppColors.textTertiary),
    };
  }

  Color _tonoMeta(Color tinta) => switch (metaTone) {
    RankMetaTone.riuscita => AppColors.successInk,
    RankMetaTone.errore => AppColors.error,
    RankMetaTone.brand => tinta,
    RankMetaTone.neutro => AppColors.textTertiary,
  };

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    final tinta = accent ?? AppColors.brandBlue;
    final casella = _casella;
    final inchiostroTesto = isMe
        ? Colors.white
        : dim
        ? AppColors.textSecondary
        : AppColors.textPrimary;

    final contenuto = Padding(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: isMe ? 12 : 11),
      child: Row(
        children: [
          Container(
            height: isMe ? 34 : 28,
            constraints: BoxConstraints(minWidth: isMe ? 34 : 28),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: casella.fondo,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                '$position',
                style: AppNumeric.rank.copyWith(
                  fontSize: isMe ? 16 : 14,
                  color: casella.inchiostro,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          PlayerAvatarCircle(
            avatarUrl: avatarUrl,
            name: name,
            radius: isMe ? 18 : 15,
            background: isMe ? AppColors.onBrandVeil : null,
            foreground: isMe ? Colors.white : null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: testo.titleMedium?.copyWith(
                          color: inchiostroTesto,
                        ),
                      ),
                    ),
                    if (nameBadge != null) ...[
                      const SizedBox(width: 4),
                      nameBadge!,
                    ],
                  ],
                ),
                if (meta != null)
                  Text(
                    meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: testo.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isMe ? AppColors.successBright : _tonoMeta(tinta),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score,
                style: AppNumeric.rank.copyWith(color: inchiostroTesto),
              ),
              if (scoreSub != null) ...[
                const SizedBox(height: 3),
                Text(
                  scoreSub!,
                  style: AppNumeric.delta.copyWith(
                    fontSize: 12,
                    color: isMe
                        ? AppColors.onBrandFaint
                        : AppColors.textTertiary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      selected: isMe,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: isMe
              ? const [
                  BoxShadow(
                    color: Color(0x140F172A),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: isMe
              ? AppColors.brandDark
              : dim
              ? AppColors.surfaceDim
              : AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(
              color: isMe ? AppColors.brandDark : AppColors.border,
            ),
          ),
          // L'InkWell avvolge il contenuto e non ci sta sopra: cosi' eventuali
          // controlli in riga continuano a ricevere i tocchi.
          child: onTap == null
              ? contenuto
              : InkWell(onTap: onTap, child: contenuto),
        ),
      ),
    );
  }
}
