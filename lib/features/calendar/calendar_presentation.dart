import '../../core/models/fantagiornata_model.dart';
import '../../core/utils/date_format_it.dart';

/// La fine sportiva è inclusiva; pubblicazione e fine sono due eventi distinti.
bool giornataTerminata(FantagiornataModel g, DateTime now) =>
    g.dataFine != null && now.isAfter(g.dataFine!);

/// Data civile di Roma, indipendente dal fuso del dispositivo.
/// Le transizioni UE avvengono alle 01:00 UTC dell'ultima domenica di
/// marzo/ottobre. La regola copre le stagioni del calendario corrente.
DateTime _dataRoma(DateTime instant) {
  final utc = instant.toUtc();
  DateTime transizione(int mese) {
    final ultimo = DateTime.utc(utc.year, mese + 1, 0, 1);
    return ultimo.subtract(Duration(days: ultimo.weekday % 7));
  }

  final estiva = !utc.isBefore(transizione(3)) && utc.isBefore(transizione(10));
  final roma = utc.add(Duration(hours: estiva ? 2 : 1));
  return DateTime.utc(roma.year, roma.month, roma.day);
}

/// Primo mercoledì successivo al giorno di conclusione, anche se è mercoledì.
DateTime mercolediRisultati(DateTime fine) {
  final giorno = _dataRoma(fine);
  final distanza = (DateTime.wednesday - giorno.weekday + 7) % 7;
  return giorno.add(Duration(days: distanza == 0 ? 7 : distanza));
}

String? avvisoRisultati(FantagiornataModel g, DateTime now) {
  if (g.stato == StatoGiornata.calcolata || !giornataTerminata(g, now)) {
    return null;
  }
  final data = mercolediRisultati(g.dataFine!);
  return 'Risultati disponibili entro mercoledì ${data.day} '
      '${formatMeseAnnoIt(data).toLowerCase()}';
}
