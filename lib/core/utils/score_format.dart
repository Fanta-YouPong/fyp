/// Formattazione condivisa dei punteggi di squadra.
library;

/// Punteggio senza decimale inutile: `125` e non `125.0`, ma `125.5` resta
/// intero + mezzo.
///
/// I voti si muovono a passi di 0,5, quindi la somma degli 11 slot è intera
/// o mezza: un decimale fisso mostrerebbe sempre uno zero superfluo, e
/// nessun decimale perderebbe il mezzo punto.
///
/// Esisteva già in tre punti con tre comportamenti diversi — `toStringAsFixed(1)`
/// nella card e in classifica, questa forma condizionale nel dettaglio
/// giornata, e l'interpolazione grezza in Home, che su un `double` stampava
/// "125.0 PT". Averla in un posto solo evita che divergano di nuovo.
String formattaPunti(double punti) =>
    punti.toStringAsFixed(punti % 1 == 0 ? 0 : 1);
