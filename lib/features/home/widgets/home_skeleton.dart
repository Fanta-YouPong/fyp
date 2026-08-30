import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/skeletons.dart';

/// La Home mentre il profilo sta arrivando.
///
/// Sostituisce uno spinner centrato a tutta pagina. Non è una questione di
/// gusto: quello spinner cancellava anche le parti che **non dipendono da
/// alcuna lettura** — la testata, la struttura della pagina, la posizione di
/// ogni blocco — e poi le faceva ricomparire tutte insieme, spostando il
/// contenuto sotto il dito di chi aveva già iniziato a scorrere.
///
/// Qui la geometria è la stessa della Home vera, blocco per blocco: quando i
/// dati arrivano nulla si sposta, si riempie e basta.
///
/// Lo scheletro è **fermo**, come tutti gli altri del progetto: la struttura
/// stabile dice già «sta arrivando contenuto qui», e un luccichio animato
/// costerebbe un'animazione continua su una schermata che per definizione è di
/// passaggio.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Testata: stessa altezza e stesse spaziature di PageHeader, così la
          // riga non si muove quando il nome della squadra arriva.
          Container(
            color: colori.surface,
            padding: const EdgeInsets.fromLTRB(AppLayout.pagePadding, 6, 6, 14),
            child: const Row(
              children: [
                SkeletonBox(width: 52, height: 52, radius: 26),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 72, height: 20),
                      SizedBox(height: AppSpacing.sm),
                      SkeletonBox(width: 150, height: 16),
                    ],
                  ),
                ),
                SizedBox(width: AppSpacing.md),
                SkeletonBox(width: 40, height: 40, radius: 20),
                SizedBox(width: 6),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppLayout.pagePadding,
                AppSpacing.lg,
                AppLayout.pagePadding,
                AppSpacing.xl,
              ),
              child: ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.md,
                  children: const [
                    // Superficie di comando: è il blocco più grande della
                    // pagina, ed è quello il cui arrivo si nota di più.
                    SkeletonBox(height: 168, radius: AppRadius.lg),
                    Row(
                      spacing: AppSpacing.md,
                      children: [
                        Expanded(
                          child: SkeletonBox(height: 96, radius: AppRadius.lg),
                        ),
                        Expanded(
                          child: SkeletonBox(height: 96, radius: AppRadius.lg),
                        ),
                      ],
                    ),
                    SkeletonBox(height: 76, radius: AppRadius.lg),
                    SkeletonBox(height: 132, radius: AppRadius.lg),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
