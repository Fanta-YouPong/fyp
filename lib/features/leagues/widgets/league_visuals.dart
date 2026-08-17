import 'package:flutter/material.dart';

import '../../../core/models/league_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';

/// Stemma della lega: immagine quando c'è, iniziali quando manca.
///
/// Sorella di `PlayerAvatarCircle` ma quadrata con angoli morbidi: uno stemma
/// di lega non è una persona, e la forma è l'indizio più economico per
/// distinguerli in una lista che contiene entrambi.
class LeagueLogo extends StatelessWidget {
  const LeagueLogo({
    super.key,
    required this.name,
    this.logoUrl,
    this.size = 48,
  });

  final String name;
  final String? logoUrl;
  final double size;

  String get _iniziali {
    final parti = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parti.isEmpty) return '?';
    if (parti.length == 1) return parti.first[0].toUpperCase();
    return (parti.first[0] + parti[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final raggio = BorderRadius.circular(AppRadius.md);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.brandBlueSoft,
        borderRadius: raggio,
      ),
      child: Text(
        _iniziali,
        style: TextStyle(
          color: AppColors.brandBlue,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.36,
        ),
      ),
    );

    final url = logoUrl;
    if (url == null || url.isEmpty) return ExcludeSemantics(child: fallback);

    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: raggio,
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          // Il fallback vale anche per l'immagine che non carica (CORS su web,
          // file rimosso): mai un riquadro rotto.
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}

/// Etichetta della modalità di gioco.
class LeagueModeChip extends StatelessWidget {
  const LeagueModeChip({super.key, required this.mode});

  final LeagueMode mode;

  @override
  Widget build(BuildContext context) {
    final h2h = mode == LeagueMode.headToHead;
    return _Pillola(
      icona: h2h ? Icons.sports_kabaddi_rounded : Icons.leaderboard_rounded,
      testo: mode.etichetta,
      colore: h2h ? AppColors.accentGiornata : AppColors.brandBlue,
    );
  }
}

/// Etichetta di stato della lega. `active` non si mostra: è la normalità, e
/// un'etichetta che c'è sempre non informa nessuno.
class LeagueStatusChip extends StatelessWidget {
  const LeagueStatusChip({super.key, required this.status});

  final LeagueStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      LeagueStatus.forming => const _Pillola(
        icona: Icons.hourglass_top_rounded,
        testo: 'In formazione',
        colore: AppColors.warning,
      ),
      LeagueStatus.archived => const _Pillola(
        icona: Icons.inventory_2_outlined,
        testo: 'Archiviata',
        colore: AppColors.textSecondary,
      ),
      LeagueStatus.active => const SizedBox.shrink(),
    };
  }
}

/// Conteggio membri, con il limite reso esplicito quando ci si avvicina.
class LeagueMembersChip extends StatelessWidget {
  const LeagueMembersChip({super.key, required this.memberCount});

  final int memberCount;

  @override
  Widget build(BuildContext context) {
    final pieno = memberCount >= LeagueRules.maxMembri;
    // Il limite compare solo quando è a portata: dirlo a tre membri su
    // cinquanta è rumore, dirlo a quarantacinque è un'informazione.
    final vicino = memberCount >= LeagueRules.maxMembri - 5;
    return _Pillola(
      icona: Icons.group_outlined,
      testo: pieno || vicino
          ? '$memberCount/${LeagueRules.maxMembri}'
          : '$memberCount',
      colore: pieno ? AppColors.error : AppColors.textSecondary,
    );
  }
}

class _Pillola extends StatelessWidget {
  const _Pillola({
    required this.icona,
    required this.testo,
    required this.colore,
  });

  final IconData icona;
  final String testo;
  final Color colore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icona, size: 14, color: colore),
          const SizedBox(width: AppSpacing.xs),
          Text(
            testo,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colore,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
