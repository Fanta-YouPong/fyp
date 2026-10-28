import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'player_row_card.dart';
import 'skeleton_box.dart';

export 'skeleton_box.dart';

/// Skeleton di caricamento statici (nessuna animazione decorativa: la
/// struttura stabile comunica già "sta arrivando contenuto qui").

/// La stessa riga usata dagli atleti reali, con gli slot in caricamento.
class SkeletonPlayerTile extends StatelessWidget {
  const SkeletonPlayerTile({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: AppSpacing.sm),
    child: PlayerRowCard(
      name: '',
      meta: '',
      loading: true,
      trailing: [SkeletonBox(width: 48, height: 28)],
    ),
  );
}

/// Lista di skeleton per il primo caricamento di elenchi giocatori/classifica.
class SkeletonList extends StatelessWidget {
  final int count;
  final EdgeInsetsGeometry padding;

  const SkeletonList({
    super.key,
    this.count = 8,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      itemBuilder: (_, __) => const SkeletonPlayerTile(),
    );
  }
}
