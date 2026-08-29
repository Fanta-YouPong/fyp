import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// La **superficie di comando**: l'unico blocco navy della schermata.
///
/// «Ogni schermo ha al massimo un blocco navy: se ne compaiono due, uno dei due
/// non è importante.» Questo widget esiste perché quella regola sia visibile
/// nel codice e non solo nel documento: chi ne monta due nella stessa pagina
/// sta prendendo una decisione, non copiando uno stile.
///
/// Superficie **piatta**: niente gradienti, niente ombra. Raggio `xl` (18), un
/// gradino sopra la card normale — non un contenitore diverso. Il colore
/// arriva da `colorScheme.inverseSurface`, che è esattamente la semantica
/// «unica superficie scura con testo chiaro sopra».
class CommandSurface extends StatelessWidget {
  const CommandSurface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppLayout.pagePadding),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final navy = Theme.of(context).colorScheme.inverseSurface;
    final contenuto = Ink(
      padding: padding,
      decoration: BoxDecoration(
        color: navy,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: child,
    );
    if (onTap == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: navy,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Padding(padding: padding, child: child),
      );
    }
    return Material(
      color: navy,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: contenuto,
      ),
    );
  }
}

/// Etichetta maiuscoletta sopra il numero, dentro la superficie di comando.
/// `HAI FATTO`, `SI CHIUDE TRA`, `CREDITI`.
class CommandLabel extends StatelessWidget {
  const CommandLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: AppColors.onBrandMuted),
    );
  }
}
