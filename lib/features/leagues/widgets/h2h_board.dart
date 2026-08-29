/// Il TABELLONE degli scontri diretti: il proprio incontro, la classifica, il
/// calendario.
///
/// **Nessuno di questi widget calcola un accoppiamento, un esito o un punto.**
/// Il girone lo congela il backend, gli esiti li dichiara il backend, i 3/1/0
/// li assegna il backend e il dense rank lo calcola il backend. Qui si
/// dispone, si formatta all'italiana e si dice chi e' chi — che e' l'unica
/// cosa che il server non puo' fare, perche' nei documenti della competizione
/// i nomi non ci sono.
///
/// I nomi arrivano da fuori, come funzione: `nome(uid)`. La pagina la risolve
/// sulla membership viva, e un uid senza membership resta un uid.
library;

import 'package:flutter/material.dart';

import '../../../core/models/league_h2h.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/score_format.dart';
import '../../../core/widgets/rank_row.dart';

/// Come si scrive un punteggio fantasy di giornata. All'italiana, e «—»
/// quando il punteggio non c'e' — che e' diverso da zero.
String _punteggio(double punti, {required bool senzaPunteggio}) =>
    senzaPunteggio ? '—' : formattaPunti(punti);

/// Etichetta del turno: «Turno 2 di 3», con il ciclo solo quando ce n'e' piu'
/// di uno.
///
/// Il ciclo compare **solo dal secondo in poi** e non sempre: al primo giro la
/// parola «ciclo» non spiega niente a nessuno, e comparirebbe su ogni riga
/// della prima stagione di ogni lega.
String etichettaTurno({
  required int turno,
  required int turniPerCiclo,
  required int ciclo,
}) {
  final base = turniPerCiclo > 0
      ? 'Turno $turno di $turniPerCiclo'
      : 'Turno $turno';
  return ciclo > 1 ? '$base · ciclo $ciclo' : base;
}

/// Colori dell'esito, presi dal tema.
///
/// Vittoria e sconfitta hanno gia' due ruoli semantici nello schema — il
/// terziario e l'errore — e il pareggio non e' ne' l'uno ne' l'altro: e' il
/// grigio del testo secondario. I fondi tenui si derivano dagli stessi colori
/// con un'opacita', invece di introdurre tre tinte nuove che poi vivrebbero di
/// vita propria.
({Color inchiostro, Color fondo, String etichetta, String sigla}) esitoVisuale(
  ColorScheme schema,
  H2HEsitoUtente esito,
) => switch (esito) {
  H2HEsitoUtente.vittoria => (
    inchiostro: schema.tertiary,
    fondo: schema.tertiary.withValues(alpha: 0.12),
    etichetta: 'Vittoria',
    sigla: 'V',
  ),
  H2HEsitoUtente.pareggio => (
    inchiostro: schema.onSurfaceVariant,
    fondo: schema.surfaceContainerHighest,
    etichetta: 'Pareggio',
    sigla: 'N',
  ),
  H2HEsitoUtente.sconfitta => (
    inchiostro: schema.error,
    fondo: schema.error.withValues(alpha: 0.10),
    etichetta: 'Sconfitta',
    sigla: 'P',
  ),
};

/// Pastiglia d'esito: la lettera e la parola, non solo il colore.
///
/// Il colore da solo non basta — chi non lo distingue leggerebbe tre
/// pastiglie identiche — e la sigla da sola non si capisce alla prima lettura.
class H2HEsitoChip extends StatelessWidget {
  const H2HEsitoChip({super.key, required this.esito, this.punti});

  final H2HEsitoUtente esito;

  /// Punti H2H guadagnati, come li ha assegnati il server. `null` per non
  /// mostrarli.
  final int? punti;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final v = esitoVisuale(tema.colorScheme, esito);
    final p = punti;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: v.fondo,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        p == null ? v.etichetta : '${v.etichetta} · +$p',
        style: tema.textTheme.labelSmall?.copyWith(
          color: v.inchiostro,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// **Il tuo scontro**: quello appena concluso e quello che verra'.
///
/// Sono due domande diverse e stanno in una carta sola perche' si leggono
/// insieme: «com'e' andata» e «con chi tocca adesso». Quando una delle due non
/// ha risposta — la prima giornata non e' ancora stata calcolata, oppure il
/// calendario non proietta piu' niente — quella meta' semplicemente non si
/// disegna, invece di mostrare una riga vuota.
class H2HScontroCard extends StatelessWidget {
  const H2HScontroCard({
    super.key,
    required this.currentUid,
    required this.nome,
    this.ultimaGiornata,
    this.prossimo,
    this.turniPerCiclo = 0,
  });

  final String currentUid;
  final String Function(String uid) nome;
  final H2HGiornata? ultimaGiornata;
  final H2HProssimoTurno? prossimo;
  final int turniPerCiclo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final giornata = ultimaGiornata;
    final mio = giornata?.risultatoDi(currentUid);
    final prossimoIncontro = prossimo?.incontroDi(currentUid);

    // Non c'e' niente da dire: nessuno scontro concluso e nessuno proiettato.
    // Meglio niente che una carta che annuncia il vuoto.
    if (mio == null && prossimoIncontro == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: schema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mio != null && giornata != null) ...[
            _IntestazioneScontro(
              titolo: 'Giornata ${giornata.numero}',
              contesto: etichettaTurno(
                turno: giornata.turno,
                turniPerCiclo: turniPerCiclo,
                ciclo: giornata.ciclo,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _ScontroConcluso(
              risultato: mio,
              currentUid: currentUid,
              nome: nome,
            ),
          ],
          if (mio != null && prossimoIncontro != null) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, color: schema.outlineVariant),
            const SizedBox(height: AppSpacing.md),
          ],
          if (prossimoIncontro != null && prossimo != null) ...[
            _IntestazioneScontro(
              titolo: 'Prossimo scontro',
              contesto: etichettaTurno(
                turno: prossimo!.turno,
                turniPerCiclo: turniPerCiclo,
                ciclo: prossimo!.ciclo,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.sports_kabaddi_rounded,
                  size: 18,
                  color: schema.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Contro ${nome(prossimoIncontro.avversarioDi(currentUid) ?? '')}',
                    style: tema.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            // La giornata NON si nomina: quale sara' la prossima
            // fantagiornata lo decide la pipeline, non il calendario della
            // lega, e una data annunciata e poi disattesa e' peggio di
            // nessuna data.
            Text(
              'Si gioca alla prossima giornata calcolata.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: schema.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IntestazioneScontro extends StatelessWidget {
  const _IntestazioneScontro({required this.titolo, required this.contesto});

  final String titolo;
  final String contesto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            titolo.toUpperCase(),
            style: AppTypography.technical.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          contesto,
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Lo scontro concluso, visto da chi guarda: io, lui, i due punteggi, l'esito.
class _ScontroConcluso extends StatelessWidget {
  const _ScontroConcluso({
    required this.risultato,
    required this.currentUid,
    required this.nome,
  });

  final H2HRisultato risultato;
  final String currentUid;
  final String Function(String uid) nome;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final esito = risultato.esitoDi(currentUid);
    final avversario = risultato.avversarioDi(currentUid) ?? '';
    final miei = risultato.puntiDi(currentUid) ?? 0;
    final suoi = risultato.puntiAvversarioDi(currentUid) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu', style: tema.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _punteggio(
                      miei,
                      senzaPunteggio: risultato.senzaPunteggio(currentUid),
                    ),
                    style: AppNumeric.price.copyWith(color: schema.onSurface),
                  ),
                ],
              ),
            ),
            Text(
              'vs',
              style: tema.textTheme.bodySmall?.copyWith(
                color: schema.onSurfaceVariant,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    nome(avversario),
                    style: tema.textTheme.bodySmall,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _punteggio(
                      suoi,
                      senzaPunteggio: risultato.avversarioSenzaPunteggio(
                        currentUid,
                      ),
                    ),
                    style: AppNumeric.price.copyWith(color: schema.onSurface),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (esito != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: H2HEsitoChip(
              esito: esito,
              punti: risultato.puntiH2HDi(currentUid),
            ),
          ),
        ],
        // «Zero punti» e «nessun punteggio» sono cose diverse, ed e' l'unica
        // informazione con cui si risponde a chi contesta una sconfitta senza
        // aver visto una partita.
        if (risultato.senzaPunteggio(currentUid) ||
            risultato.avversarioSenzaPunteggio(currentUid)) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            risultato.senzaPunteggio(currentUid)
                ? 'Non avevi un punteggio in questa giornata: lo scontro vale zero.'
                : 'Il tuo avversario non aveva un punteggio in questa giornata.',
            style: tema.textTheme.bodySmall?.copyWith(
              color: schema.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// La CLASSIFICA head-to-head.
///
/// Il `rank` e' quello del server, ed e' DENSE: due voci con lo stesso numero
/// sono pari merito, e l'ordine in cui compaiono (`uid` crescente) e' una
/// chiave tecnica stabile, non una graduatoria. La riga lo dice a parole dove
/// succede, perche' due «2°» di fila si leggono come un refuso.
///
/// I campi mostrati sono quelli che il contratto manda davvero: punti,
/// giocate, vittorie, pareggi, sconfitte. Nessuna statistica inventata.
class H2HClassificaTabella extends StatelessWidget {
  const H2HClassificaTabella({
    super.key,
    required this.classifica,
    required this.currentUid,
    required this.nome,
    this.avatar,
  });

  final H2HClassifica classifica;
  final String currentUid;
  final String Function(String uid) nome;
  final String Function(String uid)? avatar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (classifica.voci.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'La classifica compare dopo la prima giornata calcolata.',
          style: tema.textTheme.bodySmall,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final voce in classifica.voci)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: RankRow(
              position: voce.rank,
              name: nome(voce.uid),
              meta: _meta(voce, classifica.quantiAlRank(voce.rank) > 1),
              // Punti H2H, sommati dal server. Sono interi: 3, 1, 0.
              score: '${voce.punti}',
              scoreSub: 'PT',
              avatarUrl: avatar?.call(voce.uid) ?? '',
              isMe: voce.uid == currentUid,
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'A pari punti si condivide la posizione: non c\'è un criterio di '
          'spareggio.',
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Giocate, vittorie, pareggi e sconfitte: informazione, non ordinamento.
  String _meta(H2HVoceClassifica voce, bool pari) {
    final pezzi = <String>[
      voce.giocate == 1 ? '1 giocata' : '${voce.giocate} giocate',
      '${voce.vittorie}V ${voce.pareggi}N ${voce.sconfitte}P',
      if (pari) 'pari merito',
    ];
    return pezzi.join(' · ');
  }
}

/// Il CALENDARIO: le giornate gia' giocate e il turno che verra'.
///
/// Le giornate scendono dalla piu' recente: quella appena calcolata e' la sola
/// che qualcuno apre la pagina per vedere. Il turno proiettato sta in cima,
/// dichiarato come tale — non ha punteggi perche' non si e' giocato, e non ha
/// una data perche' quale sara' la prossima fantagiornata lo decide la
/// pipeline.
class H2HCalendarioLista extends StatelessWidget {
  const H2HCalendarioLista({
    super.key,
    required this.giornate,
    required this.currentUid,
    required this.nome,
    this.prossimo,
    this.turniPerCiclo = 0,
  });

  final List<H2HGiornata> giornate;
  final String currentUid;
  final String Function(String uid) nome;
  final H2HProssimoTurno? prossimo;
  final int turniPerCiclo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = prossimo;

    if (giornate.isEmpty && p == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'Il calendario compare quando la competizione si avvia.',
          style: tema.textTheme.bodySmall,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p != null && p.incontri.isNotEmpty)
          _BloccoTurno(
            titolo: 'Prossimo turno',
            contesto: etichettaTurno(
              turno: p.turno,
              turniPerCiclo: turniPerCiclo,
              ciclo: p.ciclo,
            ),
            daGiocare: true,
            incontri: p.incontri,
            currentUid: currentUid,
            nome: nome,
          ),
        for (final g in giornate.reversed)
          _BloccoTurno(
            titolo: 'Giornata ${g.numero}',
            contesto: etichettaTurno(
              turno: g.turno,
              turniPerCiclo: turniPerCiclo,
              ciclo: g.ciclo,
            ),
            daGiocare: false,
            risultati: g.risultati,
            currentUid: currentUid,
            nome: nome,
          ),
      ],
    );
  }
}

/// Un turno del tabellone: giocato (con i punteggi) o da giocare (senza).
class _BloccoTurno extends StatelessWidget {
  const _BloccoTurno({
    required this.titolo,
    required this.contesto,
    required this.daGiocare,
    required this.currentUid,
    required this.nome,
    this.incontri = const [],
    this.risultati = const [],
  });

  final String titolo;
  final String contesto;
  final bool daGiocare;
  final String currentUid;
  final String Function(String uid) nome;
  final List<H2HIncontro> incontri;
  final List<H2HRisultato> risultati;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titolo,
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: daGiocare
                        ? schema.onSurfaceVariant
                        : schema.onSurface,
                  ),
                ),
              ),
              Text(
                daGiocare ? 'Da giocare · $contesto' : contesto,
                style: tema.textTheme.bodySmall?.copyWith(
                  color: schema.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (daGiocare)
            for (final i in incontri)
              _RigaIncontro(
                casa: i.casa,
                trasferta: i.trasferta,
                currentUid: currentUid,
                nome: nome,
              )
          else
            for (final r in risultati)
              _RigaIncontro(
                casa: r.casa,
                trasferta: r.trasferta,
                risultato: r,
                currentUid: currentUid,
                nome: nome,
              ),
        ],
      ),
    );
  }
}

/// Un accoppiamento, su due righe.
///
/// Due righe e non «A 84,5 – 71 B»: i nomi delle squadre sono lunghi quanto
/// vogliono, e su un telefono quella forma tronca il nome piu' lungo dei due
/// per tenere in riga un trattino. Impilati, i punteggi restano incolonnati a
/// destra e i nomi hanno tutta la larghezza.
///
/// **Casa e trasferta non hanno semantica.** L'ordine e' quello che manda il
/// server, e non dice chi e' favorito: e' un modo di scrivere una coppia.
class _RigaIncontro extends StatelessWidget {
  const _RigaIncontro({
    required this.casa,
    required this.trasferta,
    required this.currentUid,
    required this.nome,
    this.risultato,
  });

  final String casa;
  final String trasferta;
  final String currentUid;
  final String Function(String uid) nome;
  final H2HRisultato? risultato;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final r = risultato;
    final mio = casa == currentUid || trasferta == currentUid;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: mio ? schema.primaryContainer : schema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          _LatoIncontro(
            nome: nome(casa),
            io: casa == currentUid,
            vincitore: r?.esito == H2HEsito.casa,
            punteggio: r == null
                ? null
                : _punteggio(r.puntiCasa, senzaPunteggio: r.casaSenzaPunteggio),
            suMio: mio,
          ),
          const SizedBox(height: AppSpacing.xs),
          _LatoIncontro(
            nome: nome(trasferta),
            io: trasferta == currentUid,
            vincitore: r?.esito == H2HEsito.trasferta,
            punteggio: r == null
                ? null
                : _punteggio(
                    r.puntiTrasferta,
                    senzaPunteggio: r.trasfertaSenzaPunteggio,
                  ),
            suMio: mio,
          ),
        ],
      ),
    );
  }
}

class _LatoIncontro extends StatelessWidget {
  const _LatoIncontro({
    required this.nome,
    required this.io,
    required this.vincitore,
    required this.suMio,
    this.punteggio,
  });

  final String nome;
  final bool io;
  final bool vincitore;
  final bool suMio;
  final String? punteggio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final inchiostro = suMio ? schema.onPrimaryContainer : schema.onSurface;
    final peso = vincitore ? FontWeight.w800 : FontWeight.w600;

    return Row(
      children: [
        Expanded(
          child: Text(
            io ? '$nome (tu)' : nome,
            style: tema.textTheme.bodySmall?.copyWith(
              color: inchiostro,
              fontWeight: peso,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (punteggio != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Text(
            punteggio!,
            style: AppNumeric.delta.copyWith(
              fontSize: 14,
              color: inchiostro,
              fontWeight: peso,
            ),
          ),
        ],
      ],
    );
  }
}
