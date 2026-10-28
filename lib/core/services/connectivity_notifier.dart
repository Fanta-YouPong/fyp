import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

import 'internet_probe_stub.dart' if (dart.library.io) 'internet_probe_io.dart';

enum StatoConnessione {
  /// Prima verifica non ancora conclusa: non si blocca nulla, altrimenti ogni
  /// avvio mostrerebbe un lampo di schermata offline.
  sconosciuto,
  online,
  offline,

  /// Verifica in corso dopo un "Riprova": serve a mostrare lo spinner sul
  /// pulsante senza far sparire la schermata di blocco.
  verificaInCorso,
}

/// Stato di connessione dell'app, come unica fonte per chi deve reagirvi.
///
/// Sostituisce il controllo che stava dentro la striscia "sei offline", che si
/// limitava a `connectivity_plus`: quello dice che il Wi-Fi è attivo, non che
/// Internet sia raggiungibile. Con un hotspot senza credito o un router giù
/// l'app risultava online e restava in attesa fino al timeout delle callable.
///
/// La riverifica non parte solo dagli eventi di `connectivity_plus`: quegli
/// eventi segnalano il cambio di interfaccia, non il ritorno della linea. Una
/// ADSL che torna su non genera alcun evento, quindi da offline si ricontrolla
/// anche a intervalli.
class ConnectivityNotifier extends ChangeNotifier {
  ConnectivityNotifier({
    Connectivity? connectivity,
    Future<bool> Function()? sonda,
    this.intervalloRiverifica = const Duration(seconds: 10),
  }) : _connectivity = connectivity ?? Connectivity(),
       _sonda = sonda ?? raggiungeInternet;

  final Connectivity _connectivity;
  final Future<bool> Function() _sonda;

  /// Ogni quanto ritentare mentre si è offline.
  final Duration intervalloRiverifica;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _timer;
  bool _disposed = false;

  StatoConnessione _stato = StatoConnessione.sconosciuto;
  StatoConnessione get stato => _stato;

  /// Vero solo quando la mancanza di connessione è accertata: durante la prima
  /// verifica NON si blocca, per non lampeggiare a ogni avvio.
  bool get deveBloccare =>
      _stato == StatoConnessione.offline ||
      (_stato == StatoConnessione.verificaInCorso && _eraOffline);
  bool _eraOffline = false;

  void avvia() {
    _sub = _connectivity.onConnectivityChanged.listen((_) => verifica());
    verifica();
  }

  /// Esegue la verifica completa: prima l'interfaccia (risposta immediata),
  /// poi la raggiungibilità reale (che costa una risoluzione DNS e ha senso
  /// solo se un'interfaccia c'è).
  Future<void> verifica() async {
    if (_disposed) return;
    _eraOffline = _stato == StatoConnessione.offline;
    _imposta(StatoConnessione.verificaInCorso);

    final interfacce = await _connectivity.checkConnectivity();
    final nessunaInterfaccia =
        interfacce.isEmpty ||
        interfacce.every((r) => r == ConnectivityResult.none);

    final online = nessunaInterfaccia ? false : await _sonda();
    _imposta(online ? StatoConnessione.online : StatoConnessione.offline);
    _programmaRiverifica();
  }

  /// Da offline si ricontrolla a intervalli: il ritorno della linea su una
  /// interfaccia già attiva non produce eventi da `connectivity_plus`, quindi
  /// senza questo l'utente resterebbe bloccato finché non tocca "Riprova".
  void _programmaRiverifica() {
    _timer?.cancel();
    if (_stato == StatoConnessione.offline) {
      _timer = Timer(intervalloRiverifica, verifica);
    }
  }

  void _imposta(StatoConnessione nuovo) {
    if (_disposed || nuovo == _stato) return;
    _stato = nuovo;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}

/// Permette alle pagine di aggiornare i dati quando torna la connessione.
class ConnectivityScope extends InheritedNotifier<ConnectivityNotifier> {
  const ConnectivityScope({
    super.key,
    required ConnectivityNotifier notifier,
    required super.child,
  }) : super(notifier: notifier);

  static ConnectivityNotifier? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ConnectivityScope>()?.notifier;
}
