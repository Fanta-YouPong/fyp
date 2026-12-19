import 'package:flutter/material.dart';

import '../../features/scores/widgets/voto_breakdown_widgets.dart';
import '../models/player_model.dart';
import '../models/ultimo_voto_atleta.dart';
import '../services/auth_service.dart';
import '../services/fascia_config.dart';
import '../services/scores_repository.dart';
import '../theme/app_tokens.dart';
import '../theme/app_theme.dart';
import '../utils/date_format_it.dart';
import 'fascia_badge.dart';
import 'player_avatar_circle.dart';
import 'player_vote_history.dart';
import 'vote_badge.dart';

int playerAge(DateTime birthDate, DateTime now) {
  var age = now.year - birthDate.year;
  if (now.month < birthDate.month ||
      (now.month == birthDate.month && now.day < birthDate.day)) {
    age--;
  }
  return age;
}

bool isPlausiblePlayerBirthDate(DateTime birthDate, DateTime now) {
  final age = playerAge(birthDate, now);
  return !birthDate.isAfter(now) && age >= 1 && age <= 120;
}

String playerBirthDateLabel(DateTime birthDate, DateTime now) =>
    isPlausiblePlayerBirthDate(birthDate, now)
    ? formatDataCompletaIt(birthDate)
    : 'Non disponibile';

String playerAgeLabel(DateTime birthDate, DateTime now) =>
    isPlausiblePlayerBirthDate(birthDate, now)
    ? '${playerAge(birthDate, now)} anni'
    : 'Non disponibile';

/// Carica il voto dell'atleta nell'ultima giornata calcolata.
typedef CaricaUltimoVoto = Future<UltimoVotoAtleta?> Function(PlayerModel);

Future<void> showPlayerDetailSheet(
  BuildContext context,
  PlayerModel player, {
  CaricaUltimoVoto? caricaUltimoVoto,
  bool mostraStorico = false,
  ScoresRepository? repositoryStorico,
}) {
  // Si legge PRIMA di aprire il foglio: il suo contesto non sta sotto lo
  // scope dell'autenticazione in ogni punto da cui la scheda si apre.
  final uid = context
      .getInheritedWidgetOfExactType<AuthServiceScope>()
      ?.service
      .currentUser
      ?.uid;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => PlayerDetailSheet(
      player: player,
      mostraStorico: mostraStorico,
      repositoryStorico: repositoryStorico,
      uid: uid,
      caricaUltimoVoto: mostraStorico
          ? null
          : caricaUltimoVoto ??
                // `async`: un Firebase non inizializzato (test, avvio fallito)
                // diventa un futuro fallito, che nasconde la sezione, e non
                // un'eccezione durante l'apertura della scheda.
                (p) async =>
                    ScoresRepository().ultimoVotoAtleta(p.id, uid: uid),
    ),
  );
}

/// **Scheda atleta**: si apre toccando un atleta in pagella, rosa e mercato.
///
/// Com'era fino alla 2.1.1, e perché è cambiata (audit UI del 15/10/2026,
/// intervento 6): era un elenco verticale di coppie etichetta/valore, con i
/// dati utili — media, presenze, prezzo — in fondo, due righe «Non
/// disponibile» per data di nascita ed età, e due maniglie in cima (quella del
/// tema e una disegnata a mano). Ora:
///
/// - **una maniglia sola**, quella del tema del foglio;
/// - in testa nome, fascia e, accanto alla pastiglia, **cosa vuol dire** la
///   fascia («terza fascia della 2ª · rank 41–70 uomini»);
/// - **una griglia di sei dati** leggibile a colpo d'occhio: Media, Presenze,
///   Prezzo, Categoria, Rank, Genere;
/// - **l'ultima giornata**: il voto e, quando la propria pagella la porta, la
///   sintesi di come è nato, con il varco al dettaglio del voto.
class PlayerDetailSheet extends StatefulWidget {
  const PlayerDetailSheet({
    super.key,
    required this.player,
    this.caricaUltimoVoto,
    this.mostraStorico = false,
    this.repositoryStorico,
    this.uid,
  });

  final PlayerModel player;

  /// `null` ⇒ nessuna sezione «Ultima giornata» (e nessuna lettura).
  final CaricaUltimoVoto? caricaUltimoVoto;
  final bool mostraStorico;
  final ScoresRepository? repositoryStorico;
  final String? uid;

  @override
  State<PlayerDetailSheet> createState() => _PlayerDetailSheetState();
}

class _PlayerDetailSheetState extends State<PlayerDetailSheet> {
  Future<UltimoVotoAtleta?>? _ultimo;

  @override
  void initState() {
    super.initState();
    // Una lettura sola, all'apertura: mai in `build`.
    if (!widget.mostraStorico) {
      _ultimo = widget.caricaUltimoVoto?.call(widget.player);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return DraggableScrollableSheet(
      key: const Key('player-detail-sheet'),
      expand: false,
      initialChildSize: MediaQuery.sizeOf(context).width < 365 ? .86 : .72,
      minChildSize: .4,
      maxChildSize: .96,
      builder: (context, controller) => widget.mostraStorico
          ? _buildStorico(context, controller)
          : SingleChildScrollView(
              controller: controller,
              padding: EdgeInsets.fromLTRB(
                AppLayout.pagePadding,
                0,
                AppSpacing.sm,
                AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Testata(player: player),
                    const SizedBox(height: AppSpacing.lg),
                    _GrigliaDati(player: player),
                    if (_ultimo != null) _UltimaGiornata(futuro: _ultimo!),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStorico(BuildContext context, ScrollController controller) {
    final player = widget.player;
    final theme = Theme.of(context);
    final header = ColoredBox(
      color:
          theme.bottomSheetTheme.modalBackgroundColor ??
          theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Testata(player: player),
            const SizedBox(height: AppSpacing.lg),
            _GrigliaDati(player: player, compatta: true),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Con poco spazio, l'intestazione scorre per lasciare raggiungibili
        // tutte le righe, anche con caratteri molto grandi.
        final fissa =
            constraints.maxHeight >= 465 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;
        return CustomScrollView(
          controller: controller,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppLayout.pagePadding,
              ),
              sliver: fissa
                  ? PinnedHeaderSliver(child: header)
                  : SliverToBoxAdapter(child: header),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.pagePadding,
                0,
                AppLayout.pagePadding,
                AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
              ),
              sliver: SliverToBoxAdapter(
                child: PlayerVoteHistory(
                  player: player,
                  uid: widget.uid,
                  repository: widget.repositoryStorico,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Avatar, nome per intero, fascia con la sua spiegazione, e la X.
class _Testata extends StatelessWidget {
  const _Testata({required this.player});

  final PlayerModel player;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final fascia = player.fascia;
    final spiegazione = fascia == null ? null : spiegaFascia(player);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // `PlayerAvatarCircle` e non `CircleAvatar` + `NetworkImage`: senza un
        // gestore d'errore, un avatar che non carica (429 di DiceBear,
        // telefono offline) arrivava a `FlutterError.onError` e Crashlytics lo
        // contava come arresto anomalo.
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: PlayerAvatarCircle(
            avatarUrl: player.avatarUrl.trim(),
            name: player.nome,
            categoria: player.categoria,
            radius: 32,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Il nome per intero, su più righe se serve: è l'unico dato
              // che identifica l'atleta.
              Text(
                player.nome,
                softWrap: true,
                style: tema.textTheme.headlineSmall,
              ),
              if (fascia != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FasciaBadge(
                      key: const Key('player-detail-fascia'),
                      fascia: fascia,
                    ),
                    Text(
                      spiegazione!,
                      key: const Key('player-detail-fascia-spiegazione'),
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        IconButton(
          tooltip: 'Chiudi dettaglio giocatore',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}

/// «terza fascia della 2ª · rank 41–70 uomini»: cosa vuol dire la pastiglia,
/// in una riga.
String spiegaFascia(PlayerModel player) {
  final fascia = player.fascia!;
  final esteso = fasciaPerEsteso(fascia).replaceFirst(' categoria', '');
  final def = fasceUfficiali
      .tabellaFor(player.sesso)
      .where((f) => f.label == fascia)
      .firstOrNull;
  if (def == null) return esteso;
  final chi = player.sesso.toUpperCase() == 'F' ? 'donne' : 'uomini';
  return '$esteso · posizioni FITeT ${def.rankMin}–${def.rankMax} ($chi)';
}

/// Sei dati in una griglia: due righe da tre su telefono. Col testo grande le
/// colonne scendono a due, poi a una, invece di stringere le cifre.
class _GrigliaDati extends StatelessWidget {
  const _GrigliaDati({required this.player, this.compatta = false});

  final PlayerModel player;
  final bool compatta;

  @override
  Widget build(BuildContext context) {
    final celle = <Widget>[
      _Cella(
        etichetta: 'Media',
        // Una media è un VOTO: la pastiglia della scala ufficiale, con la
        // virgola e S.V. per chi non è mai sceso in campo a voto.
        valore: VoteBadge(value: player.media, variant: VoteBadgeVariant.riga),
      ),
      _Cella.testo(etichetta: 'Presenze', testo: '${player.presenzeAVoto}'),
      _Cella.testo(etichetta: 'Prezzo', testo: '${player.prezzo} FP'),
      _Cella.testo(etichetta: 'Categoria', testo: '${player.categoria}ª'),
      _Cella.testo(etichetta: 'Rank FITeT', testo: '${player.rank}'),
      _Cella.testo(etichetta: 'Genere', testo: player.sesso),
    ];
    final scala = MediaQuery.textScalerOf(context).scale(1);
    final colonne = scala > 1.6
        ? (compatta ? 2 : 1)
        : scala > 1.3
        ? 2
        : 3;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final effectiveColumns = constraints.maxWidth < 300 && colonne == 3
            ? 2
            : colonne;
        return Column(
          key: const Key('player-detail-griglia'),
          children: [
            for (
              var start = 0;
              start < celle.length;
              start += effectiveColumns
            ) ...[
              if (start > 0) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < effectiveColumns; index++) ...[
                      if (index > 0) const SizedBox(width: gap),
                      Expanded(
                        child: start + index < celle.length
                            ? celle[start + index]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Cella extends StatelessWidget {
  const _Cella({required this.etichetta, required this.valore});

  _Cella.testo({required String etichetta, required String testo})
    : this(etichetta: etichetta, valore: _Valore(testo));

  final String etichetta;
  final Widget valore;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etichetta, style: tema.textTheme.labelSmall),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: valore),
            ),
          ],
        ),
      ),
    );
  }
}

class _Valore extends StatelessWidget {
  const _Valore(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Text(
      testo,
      style: tema.textTheme.titleLarge?.copyWith(
        color: tema.colorScheme.onSurface,
        fontFeatures: AppNumeric.vote.fontFeatures,
      ),
    );
  }
}

/// «Ultima giornata»: il voto, la sintesi di come è nato quando la si
/// conosce, e il varco al dettaglio.
///
/// Durante il caricamento e in caso d'errore la sezione non compare: è un
/// complemento della scheda, e un errore qui non deve coprire i dati sopra.
class _UltimaGiornata extends StatelessWidget {
  const _UltimaGiornata({required this.futuro});

  final Future<UltimoVotoAtleta?> futuro;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UltimoVotoAtleta?>(
      future: futuro,
      builder: (context, snap) {
        final ultimo = snap.data;
        if (ultimo == null) return const SizedBox.shrink();
        final tema = Theme.of(context);
        final g = ultimo.giornata;
        final data = g.dataInizio;
        final slot = ultimo.dettaglio;
        final breakdown = slot?.breakdown;
        // La propria pagella è la fonte del voto dello slot (override
        // compresi); altrimenti il voto pubblico.
        final voto = slot?.votoFinale ?? ultimo.voto;
        return Padding(
          key: const Key('player-detail-ultima-giornata'),
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ultima giornata', style: tema.textTheme.labelSmall),
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: tema.colorScheme.outline),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              [
                                'Giornata ${g.numero}',
                                if (data != null) formatGiornoMeseIt(data),
                              ].join(' · '),
                              style: tema.textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          VoteBadge(
                            value: voto,
                            variant: VoteBadgeVariant.pagella,
                            votoPolitico: slot?.votoPolitico ?? false,
                          ),
                        ],
                      ),
                      if (slot?.votoPolitico == true) ...[
                        const SizedBox(height: AppSpacing.sm),
                        const Text('Voto politico'),
                      ],
                      if (breakdown != null && breakdown.eventi.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.sm),
                        VotoEventSummary(breakdown: breakdown),
                      ],
                    ],
                  ),
                ),
              ),
              if (slot != null)
                Center(
                  child: TextButton(
                    key: const Key('player-detail-dettaglio-voto'),
                    onPressed: () => showVotoBreakdownSheet(context, slot),
                    child: const Text('Vedi il dettaglio del voto ›'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
