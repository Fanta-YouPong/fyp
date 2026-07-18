import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

/// Striscia "sei offline" globale (audit pre-beta A4): compare sopra il
/// contenuto quando il dispositivo non ha alcuna interfaccia di rete e
/// scompare da sola al ripristino. Non blocca nulla: i singoli flussi
/// mantengono i propri stati di errore/retry (le callable hanno già
/// timeout e messaggi dedicati).
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  StreamSubscription<List<ConnectivityResult>>? _sub;

  /// Parte da "online": niente flash del banner all'avvio prima del primo
  /// evento; il check iniziale corregge subito lo stato reale.
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then(_aggiorna);
    _sub = Connectivity().onConnectivityChanged.listen(_aggiorna);
  }

  void _aggiorna(List<ConnectivityResult> results) {
    // Offline = nessuna interfaccia attiva (l'API riporta [none]).
    final offline =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (mounted && offline != _offline) {
      setState(() => _offline = offline);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return const SizedBox.shrink();
    return Material(
      color: Colors.grey.shade800,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sei offline: i dati potrebbero non essere aggiornati.',
                  style: TextStyle(
                      color: Colors.grey.shade100,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
