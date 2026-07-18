const List<String> _giorniIt = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];

/// Countdown compatto `Xg Yh Zm`. Durata negativa trattata come zero.
String formatCountdown(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final g = d.inDays;
  final h = d.inHours % 24;
  final m = d.inMinutes % 60;
  return '${g}g ${h}h ${m}m';
}

/// Scadenza leggibile in italiano: `<Giorno>, ore HH:mm`.
String formatScadenzaIt(DateTime d) {
  final giorno = _giorniIt[d.weekday - 1]; // DateTime.weekday: Lun=1..Dom=7
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '$giorno, ore $hh:$mm';
}
