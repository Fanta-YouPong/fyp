import 'package:flutter/material.dart';
import 'app_colors.dart';

/// UNICA mappatura fascia → colore.
///
/// La fascia porta la tinta della sua CATEGORIA, cioè del primo numero
/// dell'etichetta («2.3» → 2ª categoria → argento): è la stessa lingua del
/// dorso della riga atleta, dell'avatar e del sito, e la fascia si
/// riconosce a colpo d'occhio senza un'altra palette da imparare.
///
/// Sta nel tema per la stessa ragione di `scoreColor()`: la categoria è un
/// dato di gioco, e i widget non devono riscriverne la mappa leggendo
/// `AppColors` da sé.
Color fasciaColor(String fascia) =>
    AppColors.categoria(int.tryParse(fascia.split('.').first) ?? 4);

/// Testo sopra la tinta di fascia. Le quattro tinte di categoria sono scure
/// (contrasto col bianco ≥ 4,7:1), quindi il testo è sempre bianco.
Color fasciaOnColor() => AppColors.surface;
