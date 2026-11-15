import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Avatar circolare con ripiego sulle iniziali.
///
/// **L'errore di rete non si mostra mai**: URL vuoto, immagine che non carica
/// (CORS sul web, offline) e caricamento in corso ricadono tutti sulle stesse
/// iniziali, senza icone rotte e senza spazio vuoto.
///
/// Il ripiego è tinto della **categoria** dell'atleta quando la si conosce:
/// fondo tenue della categoria, iniziali nel suo inchiostro. È lo stesso
/// linguaggio del dorso della riga atleta, e permette di riconoscere la
/// categoria anche dove la sigla non c'è. Senza [categoria] il ripiego resta
/// sul brand — il caso dell'utente stesso, che una categoria non ce l'ha.
///
/// Decorativo per gli screen reader: il nome è già nel testo della riga.
class PlayerAvatarCircle extends StatelessWidget {
  final String avatarUrl;
  final String name;
  final double radius;

  /// Categoria dell'atleta (1-4). `null` ⇒ tinta di brand.
  final int? categoria;

  /// Sovrascrive il fondo del ripiego. Serve sopra la superficie navy, dove i
  /// fondi tenui chiari non esistono e si usa il bianco velato.
  final Color? background;

  /// Sovrascrive il colore delle iniziali.
  final Color? foreground;

  const PlayerAvatarCircle({
    super.key,
    required this.avatarUrl,
    required this.name,
    this.radius = 20,
    this.categoria,
    this.background,
    this.foreground,
  });

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = categoria;
    final fondo =
        background ??
        (c == null ? AppColors.brandBlueSoft : AppColors.categoriaSoft(c));
    final inchiostro =
        foreground ??
        (c == null ? AppColors.brandDark : AppColors.categoriaInk(c));

    // Le iniziali stanno in un cerchio di misura fissa: col testo grande
    // andavano a capo («S» sopra «C», audit UI del 15/10/2026, intervento 8).
    // La loro misura è il 34% del diametro, quindi non seguono la scala del
    // testo: sono un segno d'identità, non testo da leggere.
    final fallback = DecoratedBox(
      decoration: BoxDecoration(color: fondo, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: radius * 2,
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Text(
              _initials,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: inchiostro,
                fontWeight: FontWeight.w800,
                // 34% del DIAMETRO, come nel design system. Era il 40%, e su due
                // iniziali larghe la coppia sfiorava il bordo del cerchio.
                fontSize: radius * 0.68,
                letterSpacing: radius * 0.04,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );

    if (avatarUrl.isEmpty) {
      return ExcludeSemantics(child: fallback);
    }

    return ExcludeSemantics(
      child: ClipOval(
        child: Image.network(
          avatarUrl,
          width: radius * 2,
          height: radius * 2,
          cacheWidth: (radius * 2 * MediaQuery.devicePixelRatioOf(context))
              .ceil()
              .clamp(1, 512),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : fallback,
        ),
      ),
    );
  }
}
