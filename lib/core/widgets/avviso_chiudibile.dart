import 'package:flutter/material.dart';

/// Regola del titolare (14/10/2026): **ogni avviso si può chiudere con una
/// X**. Questo widget tiene lo stato «chiuso» al posto di chi monta l'avviso,
/// così basta passargli come costruirlo.
///
/// Lo stato vive finché l'avviso resta montato: chiuso, non ricompare ai
/// ridisegni della pagina; tolto e rimesso (un nuovo errore dopo un nuovo
/// tentativo, la sessione che scade di nuovo, il rientro nella pagina)
/// ricompare. Anche se cambia [contenuto] ricompare: un avviso diverso è un
/// avviso nuovo, e chiudere il primo non vuol dire aver letto il secondo.
///
/// Non è una memoria persistente di proposito: un avviso descrive una
/// situazione ancora vera, e nasconderlo per sempre farebbe perdere
/// l'informazione proprio a chi l'ha chiuso di fretta.
class AvvisoChiudibile extends StatefulWidget {
  const AvvisoChiudibile({
    super.key,
    required this.contenuto,
    required this.builder,
  });

  /// Identità del testo mostrato: quando cambia, l'avviso si riapre.
  final Object? contenuto;

  /// Costruisce l'avviso; `chiudi` va collegato alla sua X.
  final Widget Function(BuildContext context, VoidCallback chiudi) builder;

  @override
  State<AvvisoChiudibile> createState() => _AvvisoChiudibileState();
}

class _AvvisoChiudibileState extends State<AvvisoChiudibile> {
  var _chiuso = false;

  @override
  void didUpdateWidget(AvvisoChiudibile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contenuto != widget.contenuto) _chiuso = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_chiuso) return const SizedBox.shrink();
    return widget.builder(context, () => setState(() => _chiuso = true));
  }
}

/// La X che chiude un avviso. Piccola nel disegno (icona da 20) ma con
/// l'area di presa piena da 48dp dell'`IconButton`: il bersaglio non si
/// restringe insieme all'icona.
class ChiudiAvvisoButton extends StatelessWidget {
  const ChiudiAvvisoButton({super.key, required this.color, this.onPressed});

  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.close_rounded),
      iconSize: 20,
      color: color,
      tooltip: 'Chiudi avviso',
      onPressed: onPressed,
    );
  }
}
