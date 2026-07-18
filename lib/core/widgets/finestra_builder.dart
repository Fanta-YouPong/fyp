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
  final DateTime Function() now;

  const FinestraBuilder({
    super.key,
    required this.builder,
    this.giornateStream,
    this.now = DateTime.now,
  });

  @override
  State<FinestraBuilder> createState() => _FinestraBuilderState();
}

class _FinestraBuilderState extends State<FinestraBuilder> {
  StreamSubscription<List<FantagiornataModel>>? _sub;
  Timer? _tick;
  Timer? _deadlineRefresh;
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
          _scheduleDeadlineRefresh();
        }
      },
      onError: (_) {
        if (mounted) {
          _deadlineRefresh?.cancel();
          setState(() => _calendarReady = false);
        }
      },
    );
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
        _scheduleDeadlineRefresh();
      }
    });
  }

  void _scheduleDeadlineRefresh() {
    _deadlineRefresh?.cancel();
    if (!_calendarReady) return;

    final now = widget.now();
    final finestra = finestraSchieramento(_giornate, now);
    final termine = finestra.termine;
    if (!finestra.aperta || termine == null) return;

    final delay = termine.difference(now);
    if (delay <= Duration.zero) return;
    _deadlineRefresh = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      _scheduleDeadlineRefresh();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    _deadlineRefresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finestra = _calendarReady
        ? finestraSchieramento(_giornate, widget.now())
        : const FinestraSchieramento(
            aperta: false,
            motivo: MotivoFinestraSchieramento.indisponibile,
          );
    return widget.builder(context, finestra);
  }
}
