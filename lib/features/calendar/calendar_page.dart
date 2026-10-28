import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/models/fantagiornata_model.dart';
import '../../core/models/schieramento_window.dart';
import '../../core/utils/date_format_it.dart';
import '../../core/widgets/command_surface.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/services/season_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import 'formazione_giornata_view.dart';
import 'calendar_presentation.dart';

/// Calendario completo delle fantagiornate (sola lettura). Raggiungibile
/// toccando la card "prossima giornata" in Home.
///
/// GERARCHIA, in ordine d'importanza — è l'ordine del peso visivo, non solo
/// della lettura:
///
/// 1. **la scadenza** (formazioni o pronostici), con giorno, data e ora: è
///    l'unica informazione su cui il giocatore deve agire, e la sola che, se
///    persa, costa punti;
/// 2. **che cosa si gioca** («Campionati a squadre», «Torneo assoluto»…);
/// 3. **il periodo** della giornata, dal primo all'ultimo giorno;
/// 4. **la nota** del calendario (le giornate di serie incluse);
/// 5. **lo stato** della giornata.
///
/// In testa, la prossima giornata utile sulla superficie di comando: è quella
/// che conta adesso. Sotto, tutte le giornate raggruppate per mese; quelle
/// concluse si attenuano, perché non chiedono più nulla.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, this.giornateStream, this.now});

  /// Iniettabile nei test; in produzione arriva da [SeasonService].
  final Stream<List<FantagiornataModel>>? giornateStream;

  /// Orologio iniettabile nei test.
  final DateTime Function()? now;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late final Stream<List<FantagiornataModel>> _stream =
      widget.giornateStream ?? SeasonService().giornateStream;

  // Il «tra 3 giorni» della testata deve scorrere anche a pagina aperta.
  Timer? _tick;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calendario')),
      body: StreamBuilder<List<FantagiornataModel>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            // Elenco di giornate: stessa forma, stesso padding della ListView
            // vera, cosi' le righe non scendono quando i dati arrivano.
            return const SkeletonList();
          }
          if (snap.hasError) {
            return _messaggio(
              Icons.wifi_off,
              'Impossibile caricare il calendario.\nRiprova più tardi.',
            );
          }
          final giornate = snap.data ?? const [];
          if (giornate.isEmpty) {
            return _messaggio(
              Icons.event_busy_rounded,
              'Nessuna giornata in programma.',
            );
          }
          return _elenco(context, giornate);
        },
      ),
    );
  }

  Widget _elenco(BuildContext context, List<FantagiornataModel> giornate) {
    final now = _now();
    // Stesso target della formazione: una giornata terminata può ancora
    // attendere i risultati senza trattenere qui quella successiva.
    final prossima = finestraSchieramento(giornate, now).giornataTarget;

    final righe = <Widget>[
      if (prossima != null) ...[
        _ProssimaGiornata(
          g: prossima,
          now: now,
          onTap: () => _apri(context, prossima),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    ];

    String? meseCorrente;
    for (final g in giornate) {
      final riferimento = g.dataInizio ?? g.deadline;
      final mese = riferimento == null ? null : formatMeseAnnoIt(riferimento);
      if (mese != null && mese != meseCorrente) {
        meseCorrente = mese;
        righe.add(_IntestazioneMese(mese));
      }
      righe.add(
        _GiornataCard(
          g: g,
          now: now,
          evidenziata: identical(g, prossima),
          onTap: () => _apri(context, g),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: righe,
    );
  }

  /// Tap su una giornata ⇒ formazione della giornata in sola lettura (E1).
  void _apri(BuildContext context, FantagiornataModel g) {
    // Giornata non ancora aperta ⇒ non c'è formazione da consultare:
    // piccolo avviso e nessuna navigazione (richiesta esplicita).
    if (g.stato == StatoGiornata.programmata) {
      final apre = g.aperturaAt;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              apre == null
                  ? 'La ${g.numero}ª giornata non è ancora aperta.'
                  : 'La ${g.numero}ª giornata si apre '
                        '${formatDataOraIt(apre)}.',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FormazioneGiornataView(uid: uid, giornata: g),
      ),
    );
  }

  Widget _messaggio(IconData icona, String testo) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icona,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(testo, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

/// La prossima giornata utile, sulla superficie di comando.
///
/// La scadenza è il numero grande; l'evento e il periodo vengono dopo, più
/// piccoli; la nota per ultima.
class _ProssimaGiornata extends StatelessWidget {
  const _ProssimaGiornata({
    required this.g,
    required this.now,
    required this.onTap,
  });

  final FantagiornataModel g;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final chiaro = schema.onInverseSurface;
    final attenuato = chiaro.withValues(alpha: 0.72);
    final scadenza = g.deadline;
    final evento = g.titoloEvento;
    final nota = g.notaEvento;
    final inizio = g.dataInizio;
    final fine = g.dataFine;
    final pronostici = giornataAPronostici(g.tipo);
    final passata = scadenza != null && !now.isBefore(scadenza);

    return CommandSurface(
      key: const ValueKey('calendario-prossima-giornata'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                pronostici
                    ? Icons.emoji_events_rounded
                    : Icons.calendar_month_rounded,
                size: 18,
                color: attenuato,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'PROSSIMA GIORNATA · ${g.numero}ª',
                  style: AppTypography.technical.copyWith(color: attenuato),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // 1. LA SCADENZA — il dato più grande della pagina.
          Text(
            etichettaScadenza(g.tipo).toUpperCase(),
            style: testo.labelSmall?.copyWith(color: attenuato),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            scadenza == null ? 'Da definire' : formatDataOraIt(scadenza),
            style: testo.headlineSmall?.copyWith(
              color: chiaro,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (scadenza != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              passata ? 'Scaduta' : formatTraIt(scadenza.difference(now)),
              style: testo.bodyLarge?.copyWith(
                color: chiaro,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          // 2. CHE COSA SI GIOCA.
          Text(
            evento ?? 'Fantagiornata ${g.numero}',
            style: testo.titleMedium?.copyWith(color: chiaro),
          ),
          // 3. IL PERIODO.
          if (inizio != null && fine != null) ...[
            const SizedBox(height: 2),
            Text(
              formatPeriodoIt(inizio, fine),
              style: testo.bodyMedium?.copyWith(color: attenuato),
            ),
          ],
          // 4. LA NOTA.
          if (nota != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: attenuato),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    nota,
                    style: testo.bodySmall?.copyWith(color: attenuato),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _IntestazioneMese extends StatelessWidget {
  const _IntestazioneMese(this.mese);

  final String mese;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.sm),
      child: Text(
        mese.toUpperCase(),
        style: AppTypography.technical.copyWith(color: schema.onSurfaceVariant),
      ),
    );
  }
}

class _GiornataCard extends StatelessWidget {
  const _GiornataCard({
    required this.g,
    required this.evidenziata,
    required this.now,
    required this.onTap,
  });

  final FantagiornataModel g;
  final DateTime now;

  /// La prossima giornata utile: bordo in evidenza anche nell'elenco, così
  /// scorrendo si ritrova il punto in cui si è.
  final bool evidenziata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    final (etichetta, colore) = _stato(schema);
    final avviso = avvisoRisultati(g, now);
    final conclusa = g.stato == StatoGiornata.calcolata;
    final pronostici = giornataAPronostici(g.tipo);
    final evento = g.titoloEvento;
    final nota = g.notaEvento;
    final inizio = g.dataInizio;
    final fine = g.dataFine;
    // La deadline è il momento chiave; se manca si ripiega su dataInizio,
    // come la finestra di schieramento.
    final scadenza = g.deadline ?? g.dataInizio;

    final card = Container(
      key: ValueKey('calendario-giornata-${g.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: schema.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: evidenziata ? schema.primary : schema.outline,
          width: evidenziata ? 2 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Numero(numero: g.numero, pronostici: pronostici),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 2. Che cosa si gioca, a tutta larghezza: con lo stato
                // accanto «Campionati a squadre» andava a capo.
                Text(
                  evento ?? 'Fantagiornata ${g.numero}',
                  style: testo.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: schema.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                // 1. La scadenza: riquadro tinto, cifre in grassetto.
                _Scadenza(
                  etichetta: etichettaScadenza(g.tipo),
                  quando: scadenza,
                  pronostici: pronostici,
                ),
                // 3. Il periodo.
                if (inizio != null && fine != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Icon(
                        Icons.date_range_rounded,
                        size: 16,
                        color: schema.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          formatPeriodoIt(inizio, fine),
                          style: testo.bodySmall?.copyWith(
                            color: schema.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                // 4. La nota.
                if (nota != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: schema.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          nota,
                          style: testo.bodySmall?.copyWith(
                            color: schema.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                // Quando si apre la finestra: l'altro estremo, utile solo
                // finché la giornata è in programma.
                if (g.stato == StatoGiornata.programmata &&
                    g.aperturaAt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${pronostici ? 'Pronostici aperti' : 'Formazioni aperte'}'
                    ' dal ${formatDataOraIt(g.aperturaAt!)}',
                    style: testo.bodySmall?.copyWith(color: schema.primary),
                  ),
                ],
                // 5. Lo stato, per ultimo: è l'informazione meno urgente.
                // In una riga sua, così non stringe né il titolo né il
                // periodo.
                const SizedBox(height: AppSpacing.sm),
                _Pastiglia(etichetta: etichetta, colore: colore),
                if (avviso != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    avviso,
                    style: testo.bodyMedium?.copyWith(
                      color: schema.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        onTap: onTap,
        // Le giornate concluse non chiedono più nulla: si attenuano senza
        // diventare illeggibili.
        child: conclusa ? Opacity(opacity: 0.6, child: card) : card,
      ),
    );
  }

  (String, Color) _stato(ColorScheme schema) {
    if (g.stato == StatoGiornata.calcolata) return ('Conclusa', schema.primary);
    if (giornataTerminata(g, now)) {
      return ('In attesa risultati', schema.onSurfaceVariant);
    }
    if (g.dataInizio != null && !now.isBefore(g.dataInizio!)) {
      return ('In corso', schema.primary);
    }
    return switch (g.stato) {
      StatoGiornata.programmata => ('In programma', schema.onSurfaceVariant),
      StatoGiornata.aperta => ('Schierabile', schema.primary),
      StatoGiornata.chiusa => ('Formazioni chiuse', schema.onSurfaceVariant),
      StatoGiornata.calcolata => ('Conclusa', schema.primary),
    };
  }
}

/// Casella del numero: dice anche se la giornata si gioca a formazione o a
/// pronostici, con l'icona e non con il solo colore.
class _Numero extends StatelessWidget {
  const _Numero({required this.numero, required this.pronostici});

  final int numero;
  final bool pronostici;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final fondo = pronostici ? schema.inverseSurface : schema.primaryContainer;
    final inchiostro = pronostici ? schema.onInverseSurface : schema.primary;
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$numero',
            style: AppNumeric.rank.copyWith(fontSize: 22, color: inchiostro),
          ),
          const SizedBox(height: 2),
          Icon(
            pronostici ? Icons.emoji_events_rounded : Icons.groups_rounded,
            size: 16,
            color: inchiostro,
          ),
        ],
      ),
    );
  }
}

class _Scadenza extends StatelessWidget {
  const _Scadenza({
    required this.etichetta,
    required this.quando,
    required this.pronostici,
  });

  final String etichetta;
  final DateTime? quando;
  final bool pronostici;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final testo = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: schema.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.alarm_rounded, size: 18, color: schema.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etichetta.toUpperCase(),
                  style: AppTypography.technical.copyWith(
                    color: schema.primary,
                  ),
                ),
                const SizedBox(height: 2),
                // Sempre su una riga: «ore 12:00» staccato dal giorno su
                // un telefono stretto si leggeva come un'altra data. Sotto
                // i 390 px la cifra si riduce un poco invece di andare a capo.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    quando == null ? 'Da definire' : formatDataOraIt(quando!),
                    maxLines: 1,
                    softWrap: false,
                    style: testo.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: schema.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pastiglia extends StatelessWidget {
  const _Pastiglia({required this.etichetta, required this.colore});

  final String etichetta;
  final Color colore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        etichetta,
        style: AppTypography.technical.copyWith(color: colore),
      ),
    );
  }
}
