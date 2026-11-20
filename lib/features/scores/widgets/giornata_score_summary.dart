import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';
import '../../../core/widgets/status_banner.dart';
import '../pagelle_logic.dart';

class GiornataScoreSummary extends StatelessWidget {
  const GiornataScoreSummary({
    super.key,
    required this.score,
    required this.stato,
    this.macrobonus,
    this.showTotal = false,
  });

  final GiornataScoreModel score;
  final StatoPunteggio stato;
  final Future<double?>? macrobonus;
  final bool showTotal;

  @override
  Widget build(BuildContext context) {
    final calcolato = score.punteggioCalcolato;
    final correzione = score.correzioneAdmin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusBanner(
          kind: stato == StatoPunteggio.provvisorio
              ? StatusKind.warning
              : StatusKind.success,
          title: stato.etichetta,
          message: stato == StatoPunteggio.provvisorio
              ? 'Il calcolo può cambiare prima della pubblicazione.'
              : null,
          chiudibile: false,
        ),
        if (calcolato != null || correzione != null || showTotal)
          const SizedBox(height: AppSpacing.sm),
        if (calcolato != null)
          _ComponentePunteggio('Totale calcolato', formattaPunti(calcolato)),
        if (correzione != null && correzione != 0)
          _ComponentePunteggio(
            'Correzione amministrativa',
            '${correzione > 0 ? '+' : ''}${formattaPunti(correzione)}',
          ),
        if (showTotal)
          _ComponentePunteggio(
            'Totale giornata',
            formattaPunti(score.punteggioFinale),
          ),
        if (macrobonus != null)
          FutureBuilder<double?>(
            future: macrobonus,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox.shrink();
              }
              final valore = snapshot.data;
              return _ComponentePunteggio(
                'Macrobonus in classifica generale',
                valore == null ? 'Dato non disponibile' : formattaPunti(valore),
              );
            },
          ),
      ],
    );
  }
}

class _ComponentePunteggio extends StatelessWidget {
  const _ComponentePunteggio(this.etichetta, this.valore);

  final String etichetta;
  final String valore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      children: [
        Expanded(child: Text(etichetta)),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            valore,
            textAlign: TextAlign.end,
            style: AppNumeric.delta.copyWith(fontSize: 14),
          ),
        ),
      ],
    ),
  );
}
