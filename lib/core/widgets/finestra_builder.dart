import 'dart:async';
import 'package:flutter/material.dart';
import '../../features/bootstrap/app_prefetch.dart';
import '../models/fantagiornata_model.dart';
import '../models/schieramento_window.dart';
import '../services/season_service.dart';

/// Ricalcola la [FinestraSchieramento] quando cambia il calendario O quando
/// passa il tempo (tick al minuto: il termine è una soglia temporale, non un
/// evento del database). In attesa dei dati — o su errore di lettura — vale
/// il fail-open (aperta), coerente con la logica pura.
class FinestraBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, FinestraSchieramento finestra)
      builder;

  const FinestraBuilder({super.key, required this.builder});

  @override
  State<FinestraBuilder> createState() => _FinestraBuilderState();
}

class _FinestraBuilderState extends State<FinestraBuilder> {
  StreamSubscription<List<FantagiornataModel>>? _sub;
  Timer? _tick;
  List<FantagiornataModel> _giornate = const [];
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Calendario letto durante il loader di avvio. Senza questo innesto la card
    // della prossima giornata mostrerebbe per un istante "Calendario in arrivo.
    // Nessuna giornata in programma": un messaggio sbagliato, non un semplice
    // stato di attesa.
    if (_seeded) return;
    _seeded = true;
    final prefetched = PrefetchScope.maybeOf(context)?.giornate;
    if (prefetched != null && prefetched.isNotEmpty) _giornate = prefetched;
  }

  @override
  void initState() {
    super.initState();
    _sub = SeasonService().giornateStream.listen(
      (giornate) {
        if (mounted) setState(() => _giornate = giornate);
      },
      onError: (_) {}, // calendario illeggibile ⇒ resta il fail-open
    );
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, finestraSchieramento(_giornate, DateTime.now()));
}
