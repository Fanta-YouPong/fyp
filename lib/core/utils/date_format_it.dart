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

/// Data relativa compatta per una notifica: `adesso`, `5 min fa`, `3 h fa`,
/// `ieri`, `gg/mm` o `gg/mm/aaaa` per anni diversi. [now] iniettabile per i test.
String formatNotificaData(DateTime d, {DateTime? now}) {
  final riferimento = now ?? DateTime.now();
  final diff = riferimento.difference(d);
  if (diff.isNegative || diff.inMinutes < 1) return 'adesso';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min fa';
  if (diff.inHours < 24) return '${diff.inHours} h fa';
  if (diff.inDays == 1) return 'ieri';
  final gg = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  if (d.year == riferimento.year) return '$gg/$mm';
  return '$gg/$mm/${d.year}';
}

/// Quanto tempo fa è successo qualcosa, in prosa italiana: `adesso`,
/// `5 minuti fa`, `2 ore fa`, `ieri`, `3 giorni fa`, poi la data.
///
/// Diverso da [formatNotificaData], che è la forma COMPATTA di una lista di
/// notifiche (`5 min fa`, `3 h fa`) e deve stare in una riga stretta. Qui la
/// frase accompagna un titolo e si legge per esteso.
///
/// **L'accordo di numero vale anche a 1**: `1 ora fa`, non `1 ore fa`. È la
/// regola di copy che il design system dichiara più facile da lasciare rotta
/// quando il numero arriva da una variabile.
String formatTempoFaIt(DateTime d, {DateTime? now}) {
  final riferimento = now ?? DateTime.now();
  final diff = riferimento.difference(d);
  if (diff.isNegative || diff.inMinutes < 1) return 'adesso';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return m == 1 ? '1 minuto fa' : '$m minuti fa';
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return h == 1 ? '1 ora fa' : '$h ore fa';
  }
  if (diff.inDays == 1) return 'ieri';
  if (diff.inDays < 7) return '${diff.inDays} giorni fa';
  final gg = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  if (d.year == riferimento.year) return 'il $gg/$mm';
  return 'il $gg/$mm/${d.year}';
}

/// Countdown NUMERICO compatto per una fascia di stato.
///
/// `4g 23h` quando la scadenza è lontana, `03:04:05` quando è dentro le 24
/// ore. Il cambio di forma non è un vezzo: sopra il giorno i secondi non
/// aiutano a decidere nulla e una cifra che cambia di continuo fa sembrare
/// urgente ciò che non lo è; sotto le 24 ore, invece, i minuti contano.
String formatRestoCompatto(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inHours >= 24) return '${d.inDays}g ${d.inHours % 24}h';
  final hh = d.inHours.toString().padLeft(2, '0');
  final mm = (d.inMinutes % 60).toString().padLeft(2, '0');
  final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}
