import 'package:flutter/material.dart';

import '../../../core/models/giornata_score_model.dart';
import '../../../core/models/pronostici_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';
import '../pagelle_logic.dart';

/// DETTAGLIO DEL PUNTEGGIO DI UNA FANTAGIORNATA TORNEO (TP-001 §3).
///
/// Due casi, e sono diversi per costruzione:
///
/// - scheda valida ⇒ `60 + punti dei pronostici`, con la base scritta come
///   addendo e non nascosta dentro il totale. Un giocatore che vede «66» e
///   sa di aver preso due domande da 3 deve poter ritrovare i suoi conti;
/// - nessuna scheda valida entro la deadline ⇒ **44 d'ufficio**, che
///   sostituisce integralmente la giornata e NON riceve la base 60. Non è
///   «60 meno qualcosa»: è un altro punteggio, e va detto così.
///
/// I numeri arrivano tutti dal campo `pronostici` dello score, che scrive il
/// motore di calcolo in gestfyp. Qui non si somma niente: il totale mostrato
/// è `punteggioFinale`, cioè quello che vale in classifica.
class PronosticiScoreView extends StatelessWidget {
  const PronosticiScoreView({super.key, required this.score, this.header});

  final GiornataScoreModel score;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final p = score.pronostici;
    final base = p?.base;
    final ufficio = score.ufficio;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.xl,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        if (header != null) ...[header!, const SizedBox(height: AppSpacing.lg)],
        Icon(
          ufficio
              ? Icons.assignment_late_rounded
              : Icons.assignment_turned_in_rounded,
          size: 56,
          color: colori.onSurfaceVariant,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          ufficio ? _titoloUfficio() : 'Fantagiornata Torneo',
          textAlign: TextAlign.center,
          style: testo.titleMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Text(
            formattaPunti(score.punteggioFinale),
            style: AppNumeric.score,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: Text(
            'PUNTI DELLA GIORNATA',
            style: AppTypography.technical.copyWith(
              color: colori.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (ufficio)
          _Riquadro(
            titolo: '${PronosticiRules.ufficio} punti d\'ufficio',
            messaggio: _messaggioUfficio(),
          )
        else if (base == null)
          Text(
            'Dettaglio storico dei pronostici non disponibile.',
            textAlign: TextAlign.center,
            style: testo.bodyMedium,
          )
        else ...[
          _Riga(
            key: const ValueKey('pronostici-riga-base'),
            etichetta: 'Base della scheda',
            valore: formattaPunti(base),
          ),
          _Riga(
            key: const ValueKey('pronostici-riga-punti'),
            etichetta: 'Pronostici indovinati',
            valore: '+${formattaPunti(p!.puntiPronostici)}',
            nota: _nota(p),
          ),
          const Divider(height: AppSpacing.xl),
          _Riga(
            key: const ValueKey('pronostici-riga-totale'),
            etichetta: 'Totale giornata',
            valore: formattaPunti(score.punteggioFinale),
            forte: true,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Una scheda valida parte da ${PronosticiRules.base} punti e '
            'arriva al massimo a ${PronosticiRules.massimo}.',
            style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  /// Il 44 di una giornata torneo non è sempre «scheda mancante»: chi
  /// completa la rosa dopo la deadline lo riceve con `iscrizioneTardiva`
  /// (gestfyp calcolo.js, esitoTardivo). Il titolo dice il motivo vero, come
  /// la Home; senza motivo resta neutro (#105).
  String _titoloUfficio() =>
      motivoUfficioDa(score.ufficioMotivo) == MotivoUfficio.schedaMancante
      ? 'Scheda non compilata'
      : titoloUfficio(score.ufficioMotivo);

  String _messaggioUfficio() {
    final conseguenza =
        'vale il punteggio d\'ufficio, che sostituisce interamente il calcolo '
        'e non parte dalla base di ${PronosticiRules.base} punti.';
    if (motivoUfficioDa(score.ufficioMotivo) == MotivoUfficio.schedaMancante) {
      return 'Nessuna scheda di pronostici salvata entro la scadenza: la '
          'giornata $conseguenza';
    }
    final causa = causaUfficio(score.ufficioMotivo);
    return causa == null
        ? 'La giornata $conseguenza'
        : '$causa: la giornata $conseguenza';
  }

  /// Il conto delle domande, con l'accordo di numero. Le annullate si dicono
  /// solo quando ce ne sono: TP-001 §5 è un'eccezione, non la normalità.
  String _nota(PronosticiScore p) {
    final parti = <String>[
      '${p.corrette} ${p.corrette == 1 ? 'corretta' : 'corrette'}',
      '${p.errate} ${p.errate == 1 ? 'sbagliata' : 'sbagliate'}',
      if (p.annullate > 0)
        '${p.annullate} ${p.annullate == 1 ? 'annullata' : 'annullate'}',
    ];
    return parti.join(' · ');
  }
}

class _Riga extends StatelessWidget {
  const _Riga({
    super.key,
    required this.etichetta,
    required this.valore,
    this.nota,
    this.forte = false,
  });

  final String etichetta;
  final String valore;
  final String? nota;
  final bool forte;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final stile = forte ? testo.titleMedium : testo.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(etichetta, style: stile),
                if (nota != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    nota!,
                    style: testo.bodySmall?.copyWith(
                      color: colori.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(valore, style: stile),
        ],
      ),
    );
  }
}

class _Riquadro extends StatelessWidget {
  const _Riquadro({required this.titolo, required this.messaggio});

  final String titolo;
  final String messaggio;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colori.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colori.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titolo, style: testo.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            messaggio,
            style: testo.bodySmall?.copyWith(color: colori.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
