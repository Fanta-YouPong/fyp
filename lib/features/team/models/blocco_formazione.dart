import '../../../core/constants/fyp_rules.dart';

/// I due blocchi del regolamento: **alto** = 1ª e 2ª categoria, **basso** =
/// 3ª e 4ª.
///
/// Un titolare S.V. viene sostituito solo dal primo panchinaro DELLO STESSO
/// BLOCCO (backend gestfyp, `bloccoDi` in `forced_plan.js` e `scoring.js`).
/// La panchina resta una lista unica ordinata, ma ai fini del subentro sono due
/// catene separate: per questo la schermata formazione le mostra dentro il loro
/// blocco.
enum BloccoFormazione {
  alto(
    titolo: 'Blocco alto',
    categorie: '1ª e 2ª',
    quotaTitolari: FypRules.titolariCat12,
  ),
  basso(
    titolo: 'Blocco basso',
    categorie: '3ª e 4ª',
    quotaTitolari: FypRules.titolariCat34,
  );

  const BloccoFormazione({
    required this.titolo,
    required this.categorie,
    required this.quotaTitolari,
  });

  /// «Blocco alto», «Blocco basso».
  final String titolo;

  /// «1ª e 2ª», «3ª e 4ª».
  final String categorie;

  /// Titolari richiesti dal regolamento per questo blocco.
  final int quotaTitolari;

  /// Il blocco di una categoria (1–2 alto, 3–4 basso), come `bloccoDi` lato
  /// server.
  static BloccoFormazione di(int categoria) =>
      categoria <= 2 ? BloccoFormazione.alto : BloccoFormazione.basso;

  BloccoFormazione get altro => this == BloccoFormazione.alto
      ? BloccoFormazione.basso
      : BloccoFormazione.alto;

  /// «alto», «basso»: per le frasi («Nessun cambio per il blocco alto»).
  String get nome => this == BloccoFormazione.alto ? 'alto' : 'basso';
}
