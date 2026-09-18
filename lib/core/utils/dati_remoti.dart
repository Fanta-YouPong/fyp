import 'package:flutter/foundation.dart';

import '../diagnostics/crash_reporting.dart';

/// Conversioni TOLLERANTI per i campi che arrivano da Firestore (issue #50).
///
/// Un documento remoto puo' avere qualunque forma: campo assente, numero
/// scritto come stringa, lista al posto di mappa, elemento rotto dentro una
/// lista buona. Un `as` o un `!` su quei valori fa cadere la schermata sul
/// dato di UN utente — e in produzione non c'e' crash reporting che lo
/// racconti, quindi il guasto arriva solo come «l'app si chiude».
///
/// La regola qui e' sempre la stessa: valore inatteso ⇒ si scarta, si annota
/// in debug, si prosegue con un default DICHIARATO dal chiamante. Non si
/// indovina (nessuna conversione da stringa a numero): il contratto del
/// backend dice che quei campi sono numeri, e accettare «7,5» significherebbe
/// nascondere un backend che sbaglia invece di lasciarlo vedere nei log.
/// Un campo remoto scartato perche' di tipo inatteso.
///
/// Porta SOLO il percorso del dato e il tipo trovato: mai il valore, che e'
/// il dato di un utente e non ha motivo di lasciare il telefono.
class DatoRemotoDegradato implements Exception {
  const DatoRemotoDegradato(this.campo, this.tipoTrovato);

  final String campo;
  final Type tipoTrovato;

  @override
  String toString() =>
      'DatoRemotoDegradato: campo "$campo" di tipo $tipoTrovato, '
      'sostituito con il valore predefinito';
}

/// Degradi gia' segnalati in questa esecuzione, come `percorso/tipo`.
///
/// Un guasto di forma non e' mai su un documento solo: se una collezione
/// intera ha il campo sbagliato, una segnalazione per riga esaurirebbe la
/// quota dei non fatali sul primo elenco caricato e seppellirebbe tutto il
/// resto. La prima occorrenza dice gia' tutto quello che serve per andare a
/// guardare.
///
/// La chiave include il TIPO e non solo il percorso: due rotture diverse
/// sullo stesso campo (una stringa oggi, una mappa domani) sono due guasti
/// diversi, e con la sola chiave del percorso il secondo sarebbe rimasto muto
/// per tutta l'esecuzione. L'insieme resta comunque limitato, perche' i tipi
/// che un campo puo' assumere sono pochi.
final Set<String> _segnalati = <String>{};

/// I degradi di questa esecuzione, come `percorso/tipo`. Serve alle prove;
/// non e' (ancora) mostrato in nessuna schermata.
Set<String> get campiRemotiDegradati => Set.unmodifiable(_segnalati);

@visibleForTesting
void azzeraSegnalazioniDatiRemotiPerProve() => _segnalati.clear();

/// Un campo assente NON e' un degrado: i documenti vecchi non hanno i campi
/// aggiunti dopo, ed e' il caso che i default servono a coprire. Si annota
/// solo un valore che c'e' ed e' del tipo sbagliato.
void _annota(String campo, Object? valore) {
  if (valore == null) return;
  final tipo = valore.runtimeType;
  if (!kReleaseMode) {
    debugPrint(
      '[dati-remoti] campo "$campo" ignorato: '
      'atteso un altro tipo, ricevuto $tipo',
    );
  }
  // ANCHE IN RELEASE. Senza questa riga un documento corrotto in produzione
  // non lascia ne' crash ne' traccia, e la classifica puo' mostrare «0 punti»
  // come se fosse un dato vero: «un valore predefinito e' una bugia che
  // aspetta» (docs/AI_CONTEXT.md §8).
  if (!_segnalati.add('$campo/$tipo')) return;
  registraNonFatale(DatoRemotoDegradato(campo, tipo));
}

/// Numero decimale, oppure [fallback] se [valore] non e' un numero.
double numeroRemoto(Object? valore, String campo, {double fallback = 0}) {
  if (valore is num) return valore.toDouble();
  _annota(campo, valore);
  return fallback;
}

/// Numero decimale opzionale: `null` sia quando il campo manca sia quando
/// contiene qualcosa che non e' un numero.
double? numeroRemotoOpt(Object? valore, String campo) {
  if (valore is num) return valore.toDouble();
  _annota(campo, valore);
  return null;
}

/// Testo, oppure [fallback] se il campo manca. Un valore non testuale viene
/// reso con `toString()`: e' sbagliato, ma e' un'etichetta da mostrare, non
/// un motivo per far cadere la pagina.
String testoRemoto(Object? valore, String campo, {String fallback = ''}) {
  if (valore == null) return fallback;
  if (valore is! String) _annota(campo, valore);
  return valore.toString();
}

/// Booleano, oppure [fallback] se [valore] non e' un booleano.
bool booleanoRemoto(Object? valore, String campo, {bool fallback = false}) {
  if (valore is bool) return valore;
  _annota(campo, valore);
  return fallback;
}

/// Elenco di stringhe: scarta gli elementi che stringhe non sono, invece di
/// far fallire l'intera `List<String>.from(...)`.
List<String> testiRemoti(Object? valore, String campo) {
  if (valore is! List) {
    _annota(campo, valore);
    return const [];
  }
  final risultato = <String>[];
  for (final elemento in valore) {
    if (elemento is String) {
      risultato.add(elemento);
    } else {
      _annota('$campo[]', elemento);
    }
  }
  return risultato;
}

/// Mappa con chiavi testuali, oppure `null` se [valore] non e' una mappa.
Map<String, dynamic>? mappaRemota(Object? valore, String campo) {
  if (valore is! Map) {
    _annota(campo, valore);
    return null;
  }
  return {for (final e in valore.entries) e.key.toString(): e.value};
}

/// Elenco di mappe: scarta gli elementi che mappe non sono. Una lista assente
/// o di forma sbagliata vale lista vuota.
List<Map<String, dynamic>> mappeRemote(Object? valore, String campo) {
  if (valore is! List) {
    _annota(campo, valore);
    return const [];
  }
  final risultato = <Map<String, dynamic>>[];
  for (final elemento in valore) {
    final mappa = mappaRemota(elemento, '$campo[]');
    if (mappa != null) risultato.add(mappa);
  }
  return risultato;
}
