import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Chip di filtro dell'app, con lo stesso aspetto ovunque.
///
/// Prima Rosa e Migliori giocatori usavano ChoiceChip e FilterChip grezzi con
/// colori impostati caso per caso, quindi lo stato "selezionato" era diverso da
/// una schermata all'altra. Qui la selezione è un pieno tenue di marca con
/// bordo pieno: leggibile a colpo d'occhio, e distinta dal non selezionato
/// (superficie neutra, bordo sottile) senza affidarsi al solo colore — cambia
/// anche lo spessore del bordo e il peso del testo, per chi distingue male le
/// tinte.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.accent,
    this.accentSoft,
    this.wrapLabel = false,
  });

  final String label;
  final bool selected;

  /// `null` per disabilitare (es. le categorie finché non si sceglie il sesso).
  /// Uno stato disabilitato esplicito è meglio di una chip che sembra premibile
  /// e non fa nulla.
  final VoidCallback? onTap;
  final bool enabled;

  /// Tinta propria del filtro: categoria (oro/argento/bronzo/ardesia, le stesse
  /// degli avatar) o genere (M/F). `null` ⇒ blu di marca, com'era prima.
  ///
  /// Non è decorazione: è l'unico modo per riconoscere a colpo d'occhio *quale*
  /// categoria si sta filtrando senza leggere l'etichetta. Il colore però non
  /// porta mai da solo l'informazione di stato — selezionato resta distinto
  /// anche per spunta, spessore del bordo e peso del testo.
  final Color? accent;

  /// Fondo tenue abbinato ad [accent]. Ignorato se [accent] è `null`.
  final Color? accentSoft;

  /// Nei gruppi che vanno a capo permette di ripiegare anche un'etichetta
  /// lunga quando il singolo chip occupa l'intera riga.
  final bool wrapLabel;

  static const double labelFontSize = 13.5;

  static const double _horizontalPadding = 14;

  /// Spazio riservato a bordo, padding e spunta di selezione.
  static const double selectedLabelInset = 2 * _horizontalPadding + 4 + 21;

  @override
  Widget build(BuildContext context) {
    final attivabile = enabled && onTap != null;
    final tinta = accent ?? AppColors.brandBlue;
    final tintaSoft = accent == null
        ? AppColors.brandBlueSoft
        : (accentSoft ?? AppColors.brandBlueSoft);
    final Color sfondo;
    final Color bordo;
    final Color testo;

    if (!attivabile) {
      sfondo = AppColors.surfaceDim;
      bordo = AppColors.border;
      testo = AppColors.textDisabled;
    } else if (selected) {
      sfondo = tintaSoft;
      bordo = tinta;
      testo = tinta;
    } else {
      sfondo = AppColors.surface;
      bordo = AppColors.border;
      testo = AppColors.textSecondary;
    }

    final labelWidget = Text(
      label,
      textAlign: wrapLabel ? TextAlign.center : null,
      style: TextStyle(
        color: testo,
        fontSize: labelFontSize,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected) ...[
          Icon(Icons.check_rounded, size: 16, color: tinta),
          const SizedBox(width: 5),
        ] else if (attivabile && accent != null) ...[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        if (wrapLabel) Flexible(child: labelWidget) else labelWidget,
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: attivabile,
      label: label,
      child: Material(
        color: sfondo,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: attivabile ? onTap : null,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(
              horizontal: _horizontalPadding,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: bordo, width: selected ? 1.6 : 1),
            ),
            alignment: wrapLabel ? null : Alignment.center,
            child: wrapLabel ? Center(widthFactor: 1, child: content) : content,
          ),
        ),
      ),
    );
  }
}
