import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/stato_beta.dart';

import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/finestra_builder.dart';

/// Fascia «prossima scadenza» per le schermate di gioco: Mercato, Rosa,
/// giornata a pronostici.
///
/// Porta le informazioni del calendario dove si prendono le decisioni, nello
/// stesso ordine d'importanza della pagina Calendario:
///
/// 1. **la scadenza** — data e ora in grassetto, e a destra quanto manca;
/// 2. **la giornata e che cosa si gioca**;
/// 3. **la nota** del calendario, quando c'è.
///
/// Si appoggia alla [FinestraSchieramento], l'unica fonte di «qual è la
/// prossima giornata»: non sceglie da sé. Un tocco apre il Calendario.
///
/// Senza una giornata a calendario non mostra nulla: dire «nessuna scadenza»
/// in tre schermate diverse non aiuta nessuno.
class ScadenzaGiornataStrip extends StatelessWidget {
  const ScadenzaGiornataStrip({
    super.key,
    required this.finestra,
    this.now = DateTime.now,
    this.onTap,
    this.compatta = false,
    this.margin = const EdgeInsets.fromLTRB(
      AppLayout.pagePadding,
      AppSpacing.md,
      AppLayout.pagePadding,
      0,
    ),
  });

  final FinestraSchieramento finestra;
  final DateTime Function() now;

  /// Sostituisce l'apertura del Calendario (test, contesti senza router).
  final VoidCallback? onTap;

  final EdgeInsetsGeometry margin;

  /// Solo scadenza e conto, senza la riga dell'evento: per le schermate dove
  /// ogni riga tolta all'elenco pesa, come la composizione della rosa.
  final bool compatta;

  /// Soglia sotto la quale la scadenza diventa urgente.
  static const Duration sogliaUrgenza = Duration(hours: 24);

  @override
  Widget build(BuildContext context) {
    final g = finestra.giornataTarget;
    if (g == null) return const SizedBox.shrink();

    final schema = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final adesso = now();
    final termine = finestra.termine;
    final resto = termine?.difference(adesso);
    final aperta = finestra.aperta && resto != null && !resto.isNegative;
    final urgente = aperta && resto < sogliaUrgenza;

    final fondo = urgente ? schema.errorContainer : schema.primaryContainer;
    final inchiostro = urgente ? schema.error : schema.primary;
    final evento = g.titoloEvento;
    final nota = g.notaEvento;

    // A destra: quanto manca se si può ancora agire, altrimenti lo stato.
    final apertura = finestra.apertura;
    final String? destra = aperta
        ? _resto(resto)
        : finestra.motivo == MotivoFinestraSchieramento.nonAncoraAperta &&
              apertura != null &&
              adesso.isBefore(apertura)
        ? 'apre ${formatTraIt(apertura.difference(adesso))}'
        : finestra.motivo == MotivoFinestraSchieramento.attesaCalcolo ||
              (termine != null && !adesso.isBefore(termine))
        ? 'in calcolo'
        : null;

    final router = GoRouter.maybeOf(context);
    final tocco =
        onTap ?? (router == null ? null : () => router.push('/calendar'));

    return Padding(
      padding: margin,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          key: const ValueKey('scadenza-giornata-strip'),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: tocco,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: compatta ? AppSpacing.xs : AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  urgente ? Icons.alarm_rounded : Icons.event_rounded,
                  size: 22,
                  color: inchiostro,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${etichettaScadenza(g.tipo)} · ${g.numero}ª'
                            .toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.technical.copyWith(
                          color: inchiostro,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // 1. La scadenza: il dato più pesante della fascia.
                      // Su una riga sola, come nel Calendario: sotto i 390 px
                      // la cifra si riduce un poco invece di andare a capo.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          termine == null
                              ? 'Scadenza da definire'
                              : formatDataOraIt(termine),
                          maxLines: 1,
                          softWrap: false,
                          style: testo.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: schema.onPrimaryContainer,
                          ),
                        ),
                      ),
                      // 2. Che cosa si gioca, su una riga sua: in coda a
                      // «1ª giornata ·» il nome dell'evento andava a capo.
                      if (!compatta && evento != null)
                        Text(
                          evento,
                          style: testo.bodySmall?.copyWith(
                            color: schema.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      // 3. La nota, per intero.
                      if (!compatta && nota != null)
                        Text(
                          nota,
                          style: testo.bodySmall?.copyWith(
                            color: schema.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                ),
                if (destra != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  // Cifra grande: oltre 1,5x non si legge meglio, stringe
                  // solo la colonna della scadenza.
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.5,
                    child: Text(
                      destra,
                      style: aperta
                          ? AppNumeric.rank.copyWith(color: inchiostro)
                          : testo.bodySmall?.copyWith(
                              color: inchiostro,
                              fontWeight: FontWeight.w700,
                            ),
                    ),
                  ),
                ],
                if (tocco != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: inchiostro,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quanto manca, senza secondi: la fascia si ridisegna al minuto, e una
/// cifra dei secondi resterebbe ferma. `3g 2h` sopra il giorno, `8h 05m`
/// sotto, `12m` nell'ultima ora.
String _resto(Duration d) {
  if (d.inHours >= 24) return formatRestoCompatto(d);
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  if (d.inHours >= 1) return '${d.inHours}h ${m}m';
  return '${d.inMinutes}m';
}

/// [ScadenzaGiornataStrip] con la propria [FinestraBuilder], per le schermate
/// che non ne hanno già una.
class ProssimaScadenzaStrip extends StatelessWidget {
  const ProssimaScadenzaStrip({
    super.key,
    this.giornateStream,
    this.statoBetaStream,
    this.compatta = false,
  });

  /// Iniettabili nei test; in produzione arrivano da `SeasonService`.
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;

  /// Vedi [ScadenzaGiornataStrip.compatta].
  final bool compatta;

  @override
  Widget build(BuildContext context) {
    // Senza Firebase inizializzato (i test di widget delle schermate che la
    // ospitano) la fascia non ha da dove leggere il calendario: si toglie di
    // mezzo invece di far cadere la schermata. In produzione Firebase è
    // sempre pronto prima del primo frame.
    if (giornateStream == null && Firebase.apps.isEmpty) {
      return const SizedBox.shrink();
    }
    return FinestraBuilder(
      giornateStream: giornateStream,
      statoBetaStream: statoBetaStream,
      builder: (context, finestra) =>
          ScadenzaGiornataStrip(finestra: finestra, compatta: compatta),
    );
  }
}
