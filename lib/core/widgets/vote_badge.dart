import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../theme/score_colors.dart';

/// Taglie della pastiglia del voto.
///
/// Sostituisce il precedente `compact: bool`: due stati booleani non bastavano
/// più, e un flag non dice quale delle due misure si ottiene.
enum VoteBadgeSize {
  /// Dentro una riga densa, accanto ad altri dati.
  sm,

  /// Misura di riferimento: pagella, dettaglio.
  md,

  /// Voto in evidenza, quando è il soggetto della schermata.
  lg,
}

/// Pastiglia del voto con la scala colori ufficiale FYP.
///
/// Tre ruoli cromatici distinti, non un colore con opacità diverse: la TINTA
/// della fascia fa il bordo, il suo FONDO TENUE la superficie, l'INCHIOSTRO
/// scuro accoppiato la cifra. Così il colore ufficiale resta riconoscibile e il
/// contrasto del numero resta AA — cosa che l'alpha calcolato non garantiva su
/// tutte e sei le fasce.
///
/// REGOLA DI GIOCO: le soglie sono quelle di `scoreColor()` e non si toccano.
/// [value] `null` significa "mai sceso in campo a voto" e si scrive **S.V.**,
/// mai `0`: uno zero vero è un voto negativo e resta rosso.
///
/// Il colore non è mai l'unico segnale: la cifra è sempre visibile e la
/// semantica è esplicita per gli screen reader.
class VoteBadge extends StatelessWidget {
  final double? value;

  /// Etichetta sotto la pastiglia (es. "Media"), fuori dal riquadro.
  /// Obbligatoria dove il contesto non rende ovvio di che numero si tratta.
  final String? caption;

  final VoteBadgeSize size;

  const VoteBadge({
    super.key,
    required this.value,
    this.caption,
    this.size = VoteBadgeSize.md,
  });

  /// Geometria per taglia: altezza, larghezza minima, corpo della cifra.
  ///
  /// La larghezza è un minimo e non un valore fisso: con `minWidth` la
  /// pastiglia di "10,0" resta allineata a quella di "7,5" invece di allargare
  /// la riga solo per una cifra in più.
  ({double altezza, double largMin, double corpo}) get _dim => switch (size) {
    VoteBadgeSize.sm => (altezza: 30, largMin: 40, corpo: 15),
    VoteBadgeSize.md => (altezza: 34, largMin: 46, corpo: 17),
    VoteBadgeSize.lg => (altezza: 40, largMin: 60, corpo: 22),
  };

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final tinta = scoreColor(value);
    final pastiglia = AppColors.votePill(tinta);
    final dim = _dim;

    // Virgola decimale: in italiano il separatore è la virgola, e una pagella
    // che scrive "8.4" sembra scritta da un'altra app.
    final label = value == null
        ? 'S.V.'
        : value.toStringAsFixed(1).replaceAll('.', ',');

    final semantics = StringBuffer(caption ?? 'Voto')
      ..write(' ')
      ..write(value == null ? 'senza voto' : label);

    return Semantics(
      label: semantics.toString(),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: dim.altezza,
            constraints: BoxConstraints(minWidth: dim.largMin),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            // NIENTE `alignment` qui: `Container.alignment` avvolge il figlio in
            // un `Align`, che si espande a TUTTA la larghezza disponibile. In un
            // `Row` non si notava (i figli ricevono vincoli illimitati), in un
            // `Column` la pastiglia diventava larga quanto lo schermo. La cifra
            // si centra da sola con `textAlign`, che non ha quell'effetto.
            decoration: BoxDecoration(
              color: pastiglia.fondo,
              borderRadius: BorderRadius.circular(AppRadius.xs),
              border: Border.all(color: tinta),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppNumeric.vote.copyWith(
                fontSize: dim.corpo,
                color: pastiglia.inchiostro,
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 3),
            Text(
              caption!,
              // 9,5px è una misura del componente, non uno slot della scala:
              // l'etichetta della pastiglia sta sotto al gradino `label` più
              // piccolo che il tema espone. Converge quando il redesign porta
              // il token `label` a 11px.
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                height: 1.4,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
