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

const List<String> _giorniBreviIt = [
  'Lun',
  'Mar',
  'Mer',
  'Gio',
  'Ven',
  'Sab',
  'Dom',
];

const List<String> _mesiIt = [
  'Gennaio',
  'Febbraio',
  'Marzo',
  'Aprile',
  'Maggio',
  'Giugno',
  'Luglio',
  'Agosto',
  'Settembre',
  'Ottobre',
  'Novembre',
  'Dicembre',
];

/// Data compatta `gg/mm/aa`, come la scrive il calendario pubblicato.
String formatDataBreveIt(DateTime d) {
  final gg = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  final aa = (d.year % 100).toString().padLeft(2, '0');
  return '$gg/$mm/$aa';
}

const List<String> _mesiBreviIt = [
  'gen',
  'feb',
  'mar',
  'apr',
  'mag',
  'giu',
  'lug',
  'ago',
  'set',
  'ott',
  'nov',
  'dic',
];

/// Data completa numerica `gg/mm/aaaa`, senza conversione di fuso orario.
String formatDataCompletaIt(DateTime d) {
  final gg = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '$gg/$mm/${d.year}';
}

/// Giorno per esteso in forma breve: `sab 10 ott`.
///
/// Per le etichette accanto a un numero che NON è un punteggio: «Giornata 1 ·
/// 10/10» si leggeva come un voto su dieci (audit UI del 15/10/2026).
String formatGiornoMeseIt(DateTime d) =>
    '${_giorniBreviIt[d.weekday - 1].toLowerCase()} ${d.day} '
    '${_mesiBreviIt[d.month - 1]}';

/// Scadenza con il GIORNO: `Sab 10/10/26 · ore 12:00`.
///
/// Diversa da [formatScadenzaIt], che dice solo il giorno della settimana e
/// basta quando la scadenza è a pochi giorni. Nel calendario le giornate sono
/// venti e distano mesi: senza la data, «Sabato, ore 12:00» non dice quale.
String formatDataOraIt(DateTime d) {
  final giorno = _giorniBreviIt[d.weekday - 1];
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '$giorno ${formatDataBreveIt(d)} · ore $hh:$mm';
}

/// `Ottobre 2026`: intestazione di mese del calendario.
String formatMeseAnnoIt(DateTime d) => '${_mesiIt[d.month - 1]} ${d.year}';

/// Periodo di una giornata: `Dal 10/10/26 al 17/10/26`, `Il 10/10/26` se
/// inizio e fine cadono nello stesso giorno.
///
/// L'articolo si elide davanti a 1, 8 e 11 («dall'8», «all'11»), che si
/// leggono con una vocale iniziale: è come lo scrive il calendario
/// pubblicato, e «al 11» si legge come un refuso.
String formatPeriodoIt(DateTime inizio, DateTime fine) {
  final stessoGiorno =
      inizio.year == fine.year &&
      inizio.month == fine.month &&
      inizio.day == fine.day;
  if (stessoGiorno) return 'Il ${formatDataBreveIt(inizio)}';
  return '${_preposizione('Dal', inizio)}${formatDataBreveIt(inizio)} '
      '${_preposizione('al', fine)}${formatDataBreveIt(fine)}';
}

String _preposizione(String base, DateTime d) {
  final elide = d.day == 1 || d.day == 8 || d.day == 11;
  if (!elide) return '$base ';
  // «Dal» → «Dall'», «al» → «all'».
  return "${base}l'";
}

/// Quanto manca, in prosa: `tra 3 giorni`, `tra 1 ora`, `tra 12 minuti`,
/// `tra meno di un minuto`. Alla grana che serve, con l'accordo di numero
/// anche a 1.
String formatTraIt(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inDays >= 1) {
    final g = d.inDays;
    return g == 1 ? 'tra 1 giorno' : 'tra $g giorni';
  }
  if (d.inHours >= 1) {
    final h = d.inHours;
    return h == 1 ? 'tra 1 ora' : 'tra $h ore';
  }
  final m = d.inMinutes;
  if (m < 1) return 'tra meno di un minuto';
  return m == 1 ? 'tra 1 minuto' : 'tra $m minuti';
}

/// Scadenza breve, in coda a una frase: `sab 17/10 alle 12:00`.
///
/// Per le note sotto un'azione («Si blocca sab 17/10 alle 12:00»), dove la
/// forma lunga di [formatDataOraIt] pesa più della frase che accompagna.
String formatScadenzaBreveIt(DateTime d) {
  final giorno = _giorniBreviIt[d.weekday - 1].toLowerCase();
  final gg = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  final hh = d.hour.toString().padLeft(2, '0');
  final min = d.minute.toString().padLeft(2, '0');
  return '$giorno $gg/$mm alle $hh:$min';
}
