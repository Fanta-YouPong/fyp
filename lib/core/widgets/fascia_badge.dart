import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../theme/fascia_colors.dart';

const List<String> _ordinali = [
  'prima',
  'seconda',
  'terza',
  'quarta',
  'quinta',
  'sesta',
];

/// La fascia detta a parole: «2.3» → «terza fascia della 2ª categoria».
/// Un'etichetta malformata torna com'è.
String fasciaPerEsteso(String fascia) {
  final parti = fascia.split('.');
  final cat = parti.isNotEmpty ? int.tryParse(parti[0]) : null;
  final n = parti.length > 1 ? int.tryParse(parti[1]) : null;
  if (cat == null || n == null || n < 1) return fascia;
  final ord = n <= _ordinali.length ? _ordinali[n - 1] : '$nª';
  return '$ord fascia della $catª categoria';
}

/// Quanto è grande la pastiglia di fascia.
enum FasciaBadgeSize {
  /// Nella riga atleta, accanto ai metadati: «Fascia 2.3».
  riga,

  /// Nella griglia della formazione, al posto della sigla di categoria: solo
  /// «2.3», perché in una card da tre per riga «Fascia 2.3» non entra. Il
  /// primo numero È la categoria, e la tinta resta la sua.
  compatta,

  /// Il risultato della spiegazione interattiva: solo l'etichetta, grande.
  grande,
}

/// **Pastiglia di fascia** — la fascia ufficiale dell'atleta (es. «2.3»),
/// piena nella tinta della sua categoria.
///
/// Nella riga dice «Fascia 2.3» per intero: un «2.3» da solo accanto al voto
/// si leggerebbe come un altro voto. Il colore viene da [fasciaColor], unica
/// mappatura fascia → tinta.
class FasciaBadge extends StatelessWidget {
  const FasciaBadge({
    super.key,
    required this.fascia,
    this.size = FasciaBadgeSize.riga,
  });

  final String fascia;
  final FasciaBadgeSize size;

  @override
  Widget build(BuildContext context) {
    final grande = size == FasciaBadgeSize.grande;
    final testo = size == FasciaBadgeSize.riga ? 'Fascia $fascia' : fascia;
    return Semantics(
      label: 'Fascia $fascia',
      excludeSemantics: true,
      child: Container(
        padding: grande
            ? const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              )
            : const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: fasciaColor(fascia),
          borderRadius: BorderRadius.circular(
            grande ? AppRadius.md : AppRadius.xs,
          ),
        ),
        child: Text(
          testo,
          maxLines: 1,
          style: (grande ? AppNumeric.price : AppNumeric.delta).copyWith(
            color: fasciaOnColor(),
          ),
        ),
      ),
    );
  }
}
