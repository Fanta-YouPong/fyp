import 'fantagiornata_model.dart';

enum StatoVotoAtleta {
  pubblicato,
  senzaVoto,
  nonDisponibile,
  nonPrevisto,
  inAttesa,
  daDisputare,
}

bool giornataAtletaDaDisputare(FantagiornataModel giornata, DateTime ora) {
  if (giornata.stato == StatoGiornata.calcolata ||
      giornata.stato == StatoGiornata.chiusa) {
    return false;
  }
  final inizio = giornata.dataInizio;
  return inizio?.isAfter(ora) ?? (giornata.stato == StatoGiornata.programmata);
}

class StoricoVotoAtleta {
  const StoricoVotoAtleta({
    required this.giornata,
    required this.stato,
    this.voto,
  });

  final FantagiornataModel giornata;
  final StatoVotoAtleta stato;
  final double? voto;
}
