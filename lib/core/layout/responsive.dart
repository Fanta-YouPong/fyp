import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Classi di larghezza semantiche dell'app.
enum AppSize { compact, medium, expanded }

extension AppSizeContext on BuildContext {
  /// Classe di larghezza corrente, dai breakpoint di [AppBreakpoints].
  AppSize get appSize {
    final width = MediaQuery.sizeOf(this).width;
    if (width >= AppBreakpoints.expanded) return AppSize.expanded;
    if (width >= AppBreakpoints.medium) return AppSize.medium;
    return AppSize.compact;
  }

  bool get isCompact => appSize == AppSize.compact;
}

/// Vincola il contenuto di pagina a una larghezza leggibile e lo centra.
/// Da usare come wrapper del body: i componenti interni non conoscono i
/// breakpoint.
class ContentWidth extends StatelessWidget {
  final Widget child;

  /// Larghezza massima personalizzata (default: dalla classe di larghezza).
  final double? maxWidth;

  const ContentWidth({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final limit =
        maxWidth ??
        switch (context.appSize) {
          AppSize.compact => double.infinity,
          AppSize.medium => AppLayout.contentMaxWidthMedium,
          AppSize.expanded => AppLayout.contentMaxWidthExpanded,
        };
    return Align(
      alignment: Alignment.topCenter,
      // heightFactor 1: senza, l'Align si espande all'altezza MASSIMA
      // disponibile quando i vincoli sono loose (es. bottomNavigationBar di
      // Scaffold) — il footer del Mercato divorava l'intero schermo. Con il
      // fattore l'altezza segue il contenuto; dentro un Expanded i vincoli
      // sono tight e il riempimento resta invariato.
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit),
        child: child,
      ),
    );
  }
}
