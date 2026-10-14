import 'package:flutter/material.dart';

/// Uno stato vuoto (o un altro contenuto centrato) che col testo grande
/// scorre invece di uscire dallo spazio che ha.
///
/// `EmptyState` e' una colonna centrata alta quanto il suo genitore: al 200%,
/// su uno schermo piccolo, icona, frasi e bottone non ci stanno e la colonna
/// va in overflow. Qui resta centrata quando c'e' posto e scorre quando non
/// c'e'. Con [primary] si aggancia al controller interno di un
/// `NestedScrollView`, cosi' scorrerla fa uscire prima la testata.
class StatoVuotoScorrevole extends StatelessWidget {
  const StatoVuotoScorrevole({super.key, required this.child, this.primary});

  final Widget child;
  final bool? primary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        primary: primary,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: child,
        ),
      ),
    );
  }
}
