import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Avatar circolare del giocatore con fallback alle iniziali quando l'URL è
/// vuoto o l'immagine non carica (es. CORS su web). Decorativo per gli screen
/// reader: il nome è già nel testo della riga.
class PlayerAvatarCircle extends StatelessWidget {
  final String avatarUrl;
  final String name;
  final double radius;

  const PlayerAvatarCircle({
    super.key,
    required this.avatarUrl,
    required this.name,
    this.radius = 20,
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
    final fallback = Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.brandBlueSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials,
        style: TextStyle(
          color: AppColors.brandDark,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.8,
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
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : fallback,
        ),
      ),
    );
  }
}
