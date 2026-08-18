import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/score_colors.dart';

/// Contesto d'uso della pastiglia del voto.
///
/// Sono varianti SEMANTICHE, non una scala dimensionale, perché nel design
/// approvato il corpo del numero NON cresce col riquadro: la pastiglia della
/// pagella è più stretta (46) ma con la cifra più grande (17), quella di riga è
/// più larga (48) con la cifra più piccola (16). Un enum `sm/md/lg` prometterebbe
/// un ordine che non esiste, e un chiamante sceglierebbe la taglia sbagliata
/// credendo di rimpicciolire.
///
/// Il TOTALE DI GIORNATA del calendario non è qui di proposito: ha una
/// mappatura colore diversa da `scoreColor()` (nel design 78,5 è verde, non
/// verde scuro), quindi non è una pastiglia di voto.
enum VoteBadgeVariant {
  /// Pagella e squadra avversario: 46×34, cifra 17.
  pagella,

  /// Riga d'elenco — selettore formazione, rosa, classifica atleti: 48×36,
  /// cifra 16. È il contesto più frequente del design.
  riga,

  /// Verdetto di giornata, il voto come soggetto della schermata: 52×40.
  verdetto,

  /// Dettaglio del voto del singolo atleta: 62×42, la misura massima.
  dettaglio,
}

/// Pastiglia del voto con la scala colori ufficiale FYP.
///
/// Tre ruoli cromatici distinti, non un colore con opacità diverse: la TINTA
/// della fascia fa il bordo, il suo FONDO TENUE la superficie, l'INCHIOSTRO
/// scuro accoppiato la cifra.
///
/// REGOLA DI GIOCO: le soglie sono quelle di `scoreColor()` e non si toccano.
/// [value] `null` significa "mai sceso in campo a voto" e si scrive **S.V.**,
/// mai `0`: uno zero vero è un voto negativo e resta rosso.
///
/// Il colore non è mai l'unico segnale: la cifra è sempre visibile e la
/// semantica è esplicita per gli screen reader.
class VoteBadge extends StatelessWidget {
  /// Voto dello slot. `null` ⇒ S.V.
  final double? value;

  /// Voto politico di slot: nessun subentrante idoneo, il regolamento assegna
  /// un valore d'ufficio a QUEL posto.
  ///
  /// Corrisponde a `ScoreDetail.votoPolitico` del modello e arriva da lì: NON
  /// si deduce dal numero. Un `value == 4` scritto qui sarebbe una regola di
  /// gioco cablata nella UI, che smetterebbe di funzionare il giorno in cui il
  /// regolamento cambia il valore — e nessun test se ne accorgerebbe.
  ///
  /// Da non confondere con `GiornataScoreModel.ufficio`, che è il totale di
  /// GIORNATA (44 punti, nessuna formazione mai salvata): quello non è un voto
  /// di slot e non passa da questo widget.
  final bool votoPolitico;

  /// Contesto d'uso. Obbligatorio: un default sceglierebbe una geometria al
  /// posto del chiamante, ed è esattamente l'errore che le varianti evitano.
  final VoteBadgeVariant variant;

  const VoteBadge({
    super.key,
    required this.value,
    required this.variant,
    this.votoPolitico = false,
  });

  /// Geometria della variante.
  ///
  /// ⚠️ I numeri sono la dimensione ESTERNA VISIBILE, non quella del CSS.
  /// Nel reference il box model è `content-box`: `min-width:44px` più 1px di
  /// bordo per lato fa 46 px sullo schermo. In Flutter il bordo di una
  /// `BoxDecoration` è disegnato DENTRO il riquadro, quindi qui si scrivono
  /// direttamente i 46 — copiare il 44 del CSS produrrebbe una pastiglia più
  /// piccola di quella approvata.
  ///
  /// La larghezza è un MINIMO, come il `min-width` del CSS: contenuti più
  /// larghi allargano il riquadro invece di essere tagliati.
  ({double altezza, double largMin, double corpo, double raggio}) get _dim =>
      switch (variant) {
        // Tutti e quattro i raggi sono METRICHE DI COMPONENTE
        // (`--fyp-vote-pill-*-radius` in `tokens/components.css`), non gradini
        // della scala globale: 8 · 9 · 9 · 10 dipendono dal CONTESTO e restano
        // letterali qui.
        //
        // In particolare la pagella NON prende il suo 8 da `AppRadius.sm`, che
        // pure oggi vale 8: la revision adottata porta `radius-sm` a 9, e un
        // aggancio al token farebbe scivolare la pastiglia da 8 a 9 in
        // silenzio insieme alla scala. Una geometria di componente non si
        // piega sul gradino globale più vicino, e la scala globale non
        // guadagna un gradino per un solo widget.
        VoteBadgeVariant.pagella => (
          altezza: 34,
          largMin: 46,
          corpo: 17,
          raggio: 8,
        ),
        VoteBadgeVariant.riga => (
          altezza: 36,
          largMin: 48,
          corpo: 16,
          raggio: 9,
        ),
        VoteBadgeVariant.verdetto => (
          altezza: 40,
          largMin: 52,
          corpo: 19,
          raggio: 9,
        ),
        VoteBadgeVariant.dettaglio => (
          altezza: 42,
          largMin: 62,
          corpo: 22,
          raggio: 10,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final value = this.value;

    // Il voto politico è neutro per SEMANTICA, non per valore: la tinta non
    // passa da scoreColor() perché non è un voto guadagnato. `scoreColor(null)`
    // restituisce già il grigio, quindi S.V. arriva alla stessa banda per la
    // via normale.
    final tinta = votoPolitico ? AppColors.voteGrey : scoreColor(value);
    final pastiglia = AppColors.votePill(tinta);
    final dim = _dim;

    final senzaVoto = value == null;

    // Virgola decimale: in italiano il separatore è la virgola, e una pagella
    // che scrive "8.4" sembra scritta da un'altra app.
    final label = senzaVoto
        ? 'S.V.'
        : value.toStringAsFixed(1).replaceAll('.', ',');

    // S.V. nel contesto RIGA è l'unico caso in cui il design rimpicciolisce la
    // cifra (14 invece di 16) e toglie le cifre tabulari, che su "S.V." non
    // hanno niente da allineare. È verificato su UNA sola istanza del
    // reference: non lo si estende alle altre varianti per analogia.
    final svDiRiga = senzaVoto && variant == VoteBadgeVariant.riga;

    final stile = svDiRiga
        ? AppNumeric.vote.copyWith(
            fontSize: 14,
            color: pastiglia.inchiostro,
            fontFeatures: const <FontFeature>[],
          )
        : AppNumeric.vote.copyWith(
            fontSize: dim.corpo,
            color: pastiglia.inchiostro,
          );

    final semantics = StringBuffer('Voto ')
      ..write(senzaVoto ? 'senza voto' : label)
      ..write(votoPolitico ? ', voto politico' : '');

    return Semantics(
      label: semantics.toString(),
      excludeSemantics: true,
      child: Container(
        height: dim.altezza,
        constraints: BoxConstraints(minWidth: dim.largMin),
        // NIENTE `alignment` qui: `Container.alignment` avvolge il figlio in un
        // `Align`, che si espande a TUTTA la larghezza disponibile. In un `Row`
        // non si nota (i figli ricevono vincoli illimitati sull'asse
        // principale), in un `Column` la pastiglia diventa larga quanto lo
        // schermo. La cifra si centra con `textAlign`, che non ha quell'effetto.
        //
        // Niente padding orizzontale: nel reference la pastiglia non ne ha, la
        // larghezza la governa il solo `min-width`.
        decoration: BoxDecoration(
          color: pastiglia.fondo,
          borderRadius: BorderRadius.circular(dim.raggio),
          border: Border.all(color: tinta),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, textAlign: TextAlign.center, style: stile),
        ),
      ),
    );
  }
}
