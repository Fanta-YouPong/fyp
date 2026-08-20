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
/// I NUMERI SI SCRIVONO ALL'ITALIANA: virgola per i decimali, punto per le
/// migliaia (`1.204,5`). È una regola di contenuto del design system, non una
/// preferenza: una pagella che stampa `8.4` sembra scritta da un'altra app.
String formattaPunti(double punti) {
  final grezzo = punti.toStringAsFixed(punti % 1 == 0 ? 0 : 1);
  final negativo = grezzo.startsWith('-');
  final assoluto = negativo ? grezzo.substring(1) : grezzo;
  final parti = assoluto.split('.');
  final intero = _conSeparatoreMigliaia(parti.first);
  final testa = negativo ? '-$intero' : intero;
  return parti.length == 1 ? testa : '$testa,${parti[1]}';
}

/// Punto ogni tre cifre, da destra: `1204` ⇒ `1.204`.
String _conSeparatoreMigliaia(String cifre) {
  final buffer = StringBuffer();
  for (var i = 0; i < cifre.length; i++) {
    // Lo separa solo DENTRO il numero: `204` resta `204`, non `.204`.
    if (i > 0 && (cifre.length - i) % 3 == 0) buffer.write('.');
    buffer.write(cifre[i]);
  }
  return buffer.toString();
}
