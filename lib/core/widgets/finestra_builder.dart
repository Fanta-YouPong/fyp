import 'dart:async';
import 'package:flutter/material.dart';
import '../models/fantagiornata_model.dart';
import '../models/schieramento_window.dart';
import '../services/season_service.dart';

/// Ricalcola la [FinestraSchieramento] quando cambia il calendario O quando
/// passa il tempo (tick al minuto: il termine è una soglia temporale, non un
/// evento del database). Prima del primo snapshot e su errore resta chiusa;
/// solo uno snapshot vuoto ricevuto con successo applica il fail-open.
class FinestraBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, FinestraSchieramento finestra)
      builder;
  final Stream<List<FantagiornataModel>>? giornateStream;

  const FinestraBuilder({
    super.key,
    required this.builder,
    this.giornateStream,
  });

  @override
  State<FinestraBuilder> createState() => _FinestraBuilderState();
}

class _FinestraBuilderState extends State<FinestraBuilder> {
  StreamSubscription<List<FantagiornataModel>>? _sub;
  Timer? _tick;
  List<FantagiornataModel> _giornate = const [];
  bool _calendarReady = false;

  @override
  void initState() {
    super.initState();
    _sub = (widget.giornateStream ?? SeasonService().giornateStream).listen(
      (giornate) {
        if (mounted) {
          setState(() {
            _giornate = giornate;
            _calendarReady = true;
          });
        }
      },
      onError: (_) {
        if (mounted) setState(() => _calendarReady = false);
      },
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
  Widget build(BuildContext context) {
    final finestra = _calendarReady
        ? finestraSchieramento(_giornate, DateTime.now())
        : const FinestraSchieramento(
            aperta: false,
            motivo: MotivoFinestraSchieramento.indisponibile,
          );
    return widget.builder(context, finestra);
  }
}
