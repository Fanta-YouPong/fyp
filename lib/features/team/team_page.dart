import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_mode/app_mode_notifier.dart';
import '../../core/utils/error_messages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/fantagiornata_model.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/scores_repository.dart';
import '../../core/constants/fyp_rules.dart';
import '../../core/models/player_model.dart';
import '../../core/models/schieramento_window.dart';
import '../../core/models/stato_beta.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/profile_avatar_button.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/finestra_builder.dart';
import '../calendar/widgets/scadenza_giornata_strip.dart';
import 'pagelle_squadra_view.dart';
import 'bloc/lineup_bloc.dart';
import 'bloc/lineup_event.dart';
import 'bloc/lineup_state.dart';
import 'models/lineup_draft.dart';
import 'models/rimossi_dalla_rosa.dart';
import 'services/lineup_service.dart';
import 'team_roster_section.dart';
import 'widgets/add_cta.dart';
import 'widgets/avviso_rimossi_dialog.dart';
import 'widgets/blocchi_formazione.dart';
import 'widgets/formation_content_selector.dart';
import 'widgets/giornata_torneo_view.dart';
import 'widgets/lineup_selector_page.dart';
import 'widgets/lineup_summary_view.dart';
import 'widgets/player_row.dart';
import 'widgets/rosa_vuota_view.dart';
import 'widgets/stato_vuoto_scorrevole.dart';
import '../../core/widgets/player_detail_sheet.dart';
import 'widgets/swap_sheet.dart';
import 'widgets/team_section_switch.dart';

/// Modalità della pagina Squadra:
/// - [composizione]: flusso guidato del primo schieramento (CTA + selettore);
/// - [modifica]: gestione a tab della formazione esistente;
/// - [riepilogo]: vista read-only, destinazione del redirect post-salvataggio
///   e unica vista possibile a finestra di schieramento chiusa.
enum _TeamViewMode { composizione, modifica, riepilogo }

/// Pagina Squadra a due sezioni sempre disponibili: Formazione e Rosa.
class TeamPage extends StatefulWidget {
  const TeamPage({
    super.key,
    this.initialGiornataId,
    this.lineupService,
    this.giornateStream,
    this.statoBetaStream,
    this.loadGiornate,
    this.loadVoti,
  });

  final String? initialGiornataId;

  /// Iniettabili nei test, come in MarketPage: senza, la pagina legge da
  /// Firebase.
  final LineupService? lineupService;
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;
  final Future<List<FantagiornataModel>> Function()? loadGiornate;

  /// Voti pubblici di una giornata per un elenco di atleti: nel riepilogo il
  /// voto accanto a ogni atleta è quello dell'ultima giornata calcolata.
  final Future<Map<String, double?>> Function(String gid, List<String> ids)?
  loadVoti;

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  /// `late`: costruirlo tocca FirebaseFirestore.instance, che nei test non
  /// c'è quando [TeamPage.loadGiornate] è iniettato.
  late final ScoresRepository _scoresRepo = ScoresRepository();

  @override
  Widget build(BuildContext context) {
    final uid = AuthServiceScope.of(context).currentUser?.uid;
    if (uid == null) {
      // Stato condiviso, non un Text nudo: un vicolo cieco senza icona, senza
      // spiegazione e senza uscita era l'unico schermo dell'app che non
      // diceva all'utente cosa fare.
      return const ErrorState(
        message:
            'Non riusciamo a riconoscere il tuo accesso. Esci e rientra per '
            'continuare.',
      );
    }

    return BlocProvider(
      create: (context) =>
          LineupBloc(widget.lineupService ?? LineupService())
            ..add(LoadLineup(uid)),
      child: _TeamPageView(
        key: ValueKey(widget.initialGiornataId),
        uid: uid,
        loadGiornate: widget.loadGiornate ?? _scoresRepo.giornateCalcolate,
        // Pigro come il repository: con i caricatori iniettati (test) non va
        // creato.
        loadVoti:
            widget.loadVoti ?? (gid, ids) => _scoresRepo.votiResults(gid, ids),
        initialGiornataId: widget.initialGiornataId,
        giornateStream: widget.giornateStream,
        statoBetaStream: widget.statoBetaStream,
      ),
    );
  }
}

class TeamPageShell extends StatefulWidget {
  const TeamPageShell({
    super.key,
    required this.lineupState,
    required this.editorMode,
    this.initialGiornataId,
    required this.loadGiornate,
    required this.onRetryLineup,
    required this.currentFormationBuilder,
    required this.rosterBuilder,
    required this.historicalFormationBuilder,
  });

  final LineupState lineupState;
  final bool editorMode;
  final String? initialGiornataId;
  final Future<List<FantagiornataModel>> Function() loadGiornate;
  final VoidCallback onRetryLineup;
  final Widget Function(BuildContext, LineupActive) currentFormationBuilder;
  final Widget Function(BuildContext, LineupActive) rosterBuilder;
  final Widget Function(BuildContext, String, List<FantagiornataModel>)
  historicalFormationBuilder;

  @override
  State<TeamPageShell> createState() => _TeamPageShellState();
}

class _TeamPageShellState extends State<TeamPageShell> {
  TeamSection? _section;
  FormationContent _formationContent = const CurrentFormationContent();
  bool _initialGiornataResolved = false;
  late Future<List<FantagiornataModel>> _giornateFuture = widget.loadGiornate();

  @override
  void initState() {
    super.initState();
    if (widget.initialGiornataId != null) _section = TeamSection.formation;
  }

  @override
  void didUpdateWidget(TeamPageShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialGiornataId != widget.initialGiornataId) {
      _initialGiornataResolved = false;
      _formationContent = const CurrentFormationContent();
      _section = widget.initialGiornataId == null
          ? null
          : TeamSection.formation;
      _giornateFuture = widget.loadGiornate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.lineupState;
    if (_section == null && state is LineupActive) {
      _section = resolveTeamSection(
        selected: _section,
        hasSavedLineup:
            state.draft.titolari.isNotEmpty || state.draft.panchina.isNotEmpty,
      );
    }

    if (widget.editorMode) return _stateBody(context, state, formation: true);
    final section = _section ?? TeamSection.roster;
    return Column(
      children: [
        TeamSectionSwitch(
          selected: section,
          onSelected: _selectSection,
          enabled: state is LineupActive,
        ),
        Expanded(
          child: section == TeamSection.roster
              ? _stateBody(context, state, formation: false)
              : _formationBody(context, state),
        ),
      ],
    );
  }

  Widget _stateBody(
    BuildContext context,
    LineupState state, {
    required bool formation,
  }) {
    if (state is LineupLoading) {
      // Scheletro e non spinner: la rosa e' un elenco di righe giocatore, e
      // mostrarne la forma tiene ferma la pagina invece di sostituirla tutta
      // con un cerchio e poi rimetterla al suo posto.
      return const SkeletonList();
    }
    if (state is LineupError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Impossibile caricare la squadra. Riprova.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: widget.onRetryLineup,
                child: const Text('Riprova'),
              ),
            ],
          ),
        ),
      );
    }
    if (state is LineupActive) {
      return formation
          ? widget.currentFormationBuilder(context, state)
          : widget.rosterBuilder(context, state);
    }
    return const SizedBox.shrink();
  }

  Widget _formationBody(BuildContext context, LineupState state) {
    if (state is! LineupActive) {
      return _stateBody(context, state, formation: true);
    }
    return FutureBuilder<List<FantagiornataModel>>(
      future: _giornateFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SkeletonList();
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Impossibile caricare le giornate.'),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    final retry = widget.loadGiornate();
                    setState(() {
                      _giornateFuture = retry;
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Riprova'),
                ),
              ],
            ),
          );
        }
        final giornate = snapshot.data!;
        _resolveInitialGiornata(giornate);
        // Niente selettore di formazione: la sezione mostra quella
        // corrente. Le formazioni storiche restano raggiungibili dal
        // collegamento della Home ("Ultima Giornata"), che arriva qui con
        // una giornata gia' scelta: quel percorso continua a funzionare,
        // sparisce solo il menu di scelta.
        return switch (_formationContent) {
          CurrentFormationContent() => widget.currentFormationBuilder(
            context,
            state,
          ),
          MatchdayFormationContent(:final gid) =>
            widget.historicalFormationBuilder(context, gid, giornate),
        };
      },
    );
  }

  void _resolveInitialGiornata(List<FantagiornataModel> giornate) {
    final requestedGid = widget.initialGiornataId;
    if (_initialGiornataResolved || requestedGid == null) return;
    _initialGiornataResolved = true;

    final valid = giornate.any(
      (giornata) =>
          giornata.id == requestedGid &&
          giornata.stato == StatoGiornata.calcolata,
    );
    final nextContent = valid
        ? MatchdayFormationContent(requestedGid)
        : const CurrentFormationContent();
    const nextSection = TeamSection.formation;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.initialGiornataId != requestedGid) return;
      setState(() {
        _formationContent = nextContent;
        _section = nextSection;
      });
    });
  }

  void _selectSection(TeamSection section) {
    setState(() {
      _section = section;
      if (widget.initialGiornataId != null && !_initialGiornataResolved) {
        _initialGiornataResolved = true;
      }
    });
  }
}

class _TeamPageView extends StatefulWidget {
  final String uid;
  final Future<List<FantagiornataModel>> Function() loadGiornate;
  final Future<Map<String, double?>> Function(String gid, List<String> ids)
  loadVoti;
  final String? initialGiornataId;
  final Stream<List<FantagiornataModel>>? giornateStream;
  final Stream<StatoBeta>? statoBetaStream;

  const _TeamPageView({
    super.key,
    required this.uid,
    required this.loadGiornate,
    required this.loadVoti,
    this.initialGiornataId,
    this.giornateStream,
    this.statoBetaStream,
  });

  @override
  State<_TeamPageView> createState() => _TeamPageViewState();
}

class _TeamPageViewState extends State<_TeamPageView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  /// Modalità scelta dall'utente, decisa al PRIMO caricamento (A1: niente
  /// flip durante l'editing). A finestra chiusa il riepilogo è FORZATO
  /// senza toccare questo campo. null = primo LineupActive non ancora
  /// arrivato.
  _TeamViewMode? _mode;

  /// Enfasi temporanea sulle chip incomplete dopo un tentativo di
  /// salvataggio con formazione invalida (modello "quieto finché non salvi").
  bool _evidenziaMancanze = false;
  Timer? _evidenziaTimer;

  /// Profilo utente: serve il flag `rosterCompletato` per bloccare la
  /// formazione finché la rosa non è confermata (E4).
  Stream<UserModel?>? _profileStream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profileStream ??= AuthServiceScope.of(context).getUserProfile();
  }

  @override
  void dispose() {
    _evidenziaTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      giornateStream: widget.giornateStream,
      statoBetaStream: widget.statoBetaStream,
      builder: (context, finestra) {
        // Il calendario può arrivare DOPO la formazione: l'avviso in attesa
        // parte appena la finestra è nota.
        _programmaAvviso(finestra);
        return BlocConsumer<LineupBloc, LineupState>(
          listener: (context, state) {
            // #126: atleti tolti dalla formazione perché non più in rosa.
            // Arriva solo con il caricamento; il «già visto» lo decide
            // l'avviso stesso.
            if (state is LineupActive && state.avvisoRimossi != null) {
              _avvisoInAttesa = state.avvisoRimossi;
              _programmaAvviso(finestra);
            }
            if (state is LineupActive && state.errorMessage != null) {
              showAppSnack(
                context,
                friendlyError(state.errorMessage!),
                kind: SnackKind.error,
              );
              // Errore di composizione ⇒ accendi l'enfasi sulle chip.
              if (!state.draft.isLineupValid) _accendiEvidenza();
            } else if (state is LineupActive &&
                state.saveStatus == LineupSaveStatus.success) {
              // `successInk` e non `selectedInk`: qui si annuncia un
              // ESITO, non una selezione. Erano lo stesso valore usato per due
              // significati diversi.
              showAppSnack(
                context,
                'Formazione salvata.',
                kind: SnackKind.success,
              );
              // Redirect obbligato al riepilogo: SOLO sul successo del
              // salvataggio (l'errore resta in modifica per il retry).
              setState(() => _mode = _TeamViewMode.riepilogo);
            }
          },
          builder: (context, state) {
            final mode = _decidiModalita(state, finestra);
            final fullScreenFlow =
                mode == _TeamViewMode.composizione ||
                mode == _TeamViewMode.modifica;
            return Scaffold(
              backgroundColor: AppColors.background,
              // Colori, elevazione e tipografia arrivano dall'AppBarTheme:
              // erano riscritti qui, e questa pagina era l'unica dell'app con
              // il titolo blu in peso 900. Sentence case sui titoli e sulle
              // schede: il maiuscoletto e' riservato allo slot `label`.
              appBar: AppBar(
                leading: mode == _TeamViewMode.modifica
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Torna al riepilogo (scarta le modifiche)',
                        onPressed: () => _tornaAlRiepilogo(context),
                      )
                    : null,
                title: Text(switch (mode) {
                  _TeamViewMode.composizione => 'Componi la squadra',
                  _TeamViewMode.modifica => 'Modifica la formazione',
                  _TeamViewMode.riepilogo => 'La tua squadra',
                }),
                // Varco verso il Profilo, che ha lasciato la barra in fondo.
                // Non compare nei flussi a schermo intero (composizione e
                // modifica della formazione): sono percorsi con un'uscita
                // sola, e offrirne una seconda invita ad abbandonare a metà
                // un lavoro non salvato.
                actions: fullScreenFlow
                    ? null
                    : const [ProfileAvatarButton(), SizedBox(width: 4)],
                bottom: mode == _TeamViewMode.modifica
                    ? TabBar(
                        controller: _tabController,
                        tabs: const [
                          // Titolari e panchina in una scheda sola, divisa
                          // per blocco: chi entra per chi si legge lì.
                          Tab(text: 'Formazione'),
                          Tab(text: 'Disponibili'),
                        ],
                      )
                    : null,
              ),
              body: TeamPageShell(
                lineupState: state,
                editorMode: fullScreenFlow,
                initialGiornataId: widget.initialGiornataId,
                loadGiornate: widget.loadGiornate,
                onRetryLineup: () =>
                    context.read<LineupBloc>().add(LoadLineup(widget.uid)),
                currentFormationBuilder: (context, active) =>
                    _buildBody(context, active, finestra, mode),
                rosterBuilder: (context, active) =>
                    _buildRosterBody(context, active, finestra),
                historicalFormationBuilder: (context, gid, giornate) =>
                    PagelleSquadraView(
                      uid: widget.uid,
                      giornate: giornate,
                      selectedGid: gid,
                      showSelector: false,
                      onPlayerTap: (player) =>
                          showPlayerDetailSheet(context, player),
                    ),
              ),
            );
          },
        );
      },
    );
  }

  /// Chiave dell'ultimo avviso aperto in questa pagina: due caricamenti
  /// ravvicinati non devono aprirne due prima che il «già visto» sia scritto.
  String? _chiaveAvvisoAperto;

  /// Avviso arrivato con il caricamento e non ancora mostrato perché il
  /// calendario non è ancora noto.
  AvvisoRimossi? _avvisoInAttesa;

  /// Rosa confermata e completa, come la vede l'ultimo profilo arrivato: la
  /// stessa condizione che in [_buildBody] decide se l'editor è raggiungibile.
  bool _rosaConfermata = false;

  /// Mostra l'avviso in attesa solo a calendario NOTO. Prima del primo
  /// snapshot [FinestraBuilder] dà una finestra chiusa: l'avviso direbbe
  /// «quando si riaprirà» anche a finestra aperta, e resterebbe segnato come
  /// visto con il testo sbagliato.
  ///
  /// Una finestra «indisponibile» senza giornata bersaglio è anche quella di
  /// un calendario vuoto: lì non c'è comunque niente da schierare, e l'avviso
  /// aspetta la prima giornata.
  void _programmaAvviso(FinestraSchieramento finestra) {
    final avviso = _avvisoInAttesa;
    if (avviso == null) return;
    if (finestra.motivo == MotivoFinestraSchieramento.indisponibile &&
        finestra.giornataTarget == null) {
      return;
    }
    _avvisoInAttesa = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _avvisaRimossi(avviso, finestra);
    });
  }

  /// Avvisa degli atleti tolti dalla formazione (#126) e, se l'utente sceglie
  /// di completarla, apre l'editor: la modifica a schede se resta qualcuno
  /// schierato, la composizione guidata se la formazione è rimasta vuota.
  Future<void> _avvisaRimossi(
    AvvisoRimossi avviso,
    FinestraSchieramento finestra,
  ) async {
    if (_chiaveAvvisoAperto == avviso.chiave) return;
    _chiaveAvvisoAperto = avviso.chiave;
    final bloc = context.read<LineupBloc>();
    final completa = await mostraAvvisoRimossiSeNuovo(
      context,
      uid: widget.uid,
      avviso: avviso,
      puoiCompletare: finestra.formazioneAperta,
    );
    // Rosa non pronta: l'editor non è raggiungibile, si resta sul riepilogo
    // (che spiega cosa manca).
    if (!completa || !mounted || !_rosaConfermata) return;
    final s = bloc.state;
    final vuota =
        s is LineupActive &&
        s.draft.titolari.isEmpty &&
        s.draft.panchina.isEmpty;
    setState(
      () => _mode = vuota ? _TeamViewMode.composizione : _TeamViewMode.modifica,
    );
  }

  /// A finestra chiusa il riepilogo è forzato (senza consumare [_mode]);
  /// a finestra aperta la modalità è decisa al primo caricamento e cambia
  /// solo per azioni esplicite (Modifica / salvataggio riuscito / selettore).
  _TeamViewMode _decidiModalita(
    LineupState state,
    FinestraSchieramento finestra,
  ) {
    if (state is! LineupActive) return _mode ?? _TeamViewMode.riepilogo;
    // `formazioneAperta` e non `aperta`: nelle Fantagiornate Torneo la
    // finestra e' aperta, ma quello che si compila e' la scheda di pronostici
    // (TP-001 §1). Con `aperta` la pagina avrebbe offerto un editor di
    // formazione per una giornata in cui la formazione non conta niente.
    if (!finestra.formazioneAperta) return _TeamViewMode.riepilogo;
    _mode ??= _TeamViewMode.riepilogo;
    return _mode!;
  }

  Widget _buildRosterBody(
    BuildContext context,
    LineupState state,
    FinestraSchieramento finestra,
  ) {
    if (state is LineupActive) {
      return TeamRosterSection(
        // La rosa serve per schierare: sopra l'elenco, entro quando. Scorre
        // via con l'elenco invece di restargli sopra fissa.
        header: ScadenzaGiornataStrip(finestra: finestra),
        vuota: RosaVuotaView(
          finestra: finestra,
          onVaiAlMercato: () => context.go('/market'),
        ),
        players: state.draft.roster,
        onPlayerTap: (player) => showPlayerDetailSheet(context, player),
      );
    }
    return const SizedBox.shrink();
  }

  void _accendiEvidenza() {
    _evidenziaTimer?.cancel();
    setState(() => _evidenziaMancanze = true);
    _evidenziaTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _evidenziaMancanze = false);
    });
  }

  /// Uscita dalla modifica: scarta esplicitamente il draft non salvato
  /// ricaricando dal server e torna al riepilogo.
  void _tornaAlRiepilogo(BuildContext context) {
    context.read<LineupBloc>().add(LoadLineup(widget.uid));
    setState(() => _mode = _TeamViewMode.riepilogo);
  }

  Widget _buildBody(
    BuildContext context,
    LineupState state,
    FinestraSchieramento finestra,
    _TeamViewMode mode,
  ) {
    // Scheletro SOLO per il caricamento iniziale: durante il salvataggio la
    // squadra resta visibile (spinner inline nel bottone).
    if (state is LineupLoading) {
      return const SkeletonList();
    }
    if (state is LineupError) {
      return ErrorState(
        message: friendlyError(state.message),
        onRetry: () => context.read<LineupBloc>().add(LoadLineup(widget.uid)),
      );
    }
    // GIORNATA A PRONOSTICI: la formazione non e' chiusa, non c'entra.
    //
    // Mostrare qui la formazione «bloccata» sarebbe falso due volte: non e'
    // stata bloccata da niente, e non produrra' nessun punto in questa
    // giornata (TP-001 §1, nessun voto-atleta). Al suo posto c'e' l'unica
    // cosa che si puo' davvero fare, con il varco per farla.
    if (finestra.aPronostici) {
      return GiornataTorneoView(finestra: finestra);
    }
    if (state is LineupActive) {
      final draft = state.draft;
      if (mode == _TeamViewMode.riepilogo &&
          draft.titolari.isEmpty &&
          draft.panchina.isEmpty) {
        return _buildModalita(context, state, finestra, mode, draft);
      }
      // La formazione è inseribile SOLO a rosa CONFERMATA (rosterCompletato):
      // una bozza da 25 giocatori non ancora confermata non basta (il backend
      // rifiuta comunque saveLineup). La vista si auto-ripara al completamento.
      return StreamBuilder<UserModel?>(
        stream: _profileStream,
        builder: (context, snap) {
          final completata = snap.data?.rosterCompletato == true;
          _rosaConfermata =
              completata && draft.roster.length >= FypRules.totalRosterSize;
          if (!_rosaConfermata) {
            return _RosterIncompletoView(uid: widget.uid);
          }
          return _buildModalita(context, state, finestra, mode, draft);
        },
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildModalita(
    BuildContext context,
    LineupActive state,
    FinestraSchieramento finestra,
    _TeamViewMode mode,
    LineupDraft draft,
  ) {
    return switch (mode) {
      _TeamViewMode.riepilogo => FutureBuilder<VotiGiornata?>(
        future: _votiPer(draft.roster),
        builder: (context, voti) =>
            _riepilogo(context, draft, finestra, voti.data),
      ),
      _TeamViewMode.composizione => _buildGuidedFlow(context, state),
      _TeamViewMode.modifica => _buildTabsFlow(context, state),
    };
  }

  /// Voti dell'ultima giornata calcolata per la rosa, letti UNA volta per
  /// rosa (non a ogni build): una sola lettura raggruppata, 25 atleti
  /// stanno in un `whereIn`. Le giornate a pronostici non hanno voti atleta.
  /// Un errore non nasconde la formazione: le righe restano senza voto.
  Future<VotiGiornata?>? _votiFuture;
  List<String>? _votiIds;

  Future<VotiGiornata?> _votiPer(List<PlayerModel> roster) {
    final ids = [for (final p in roster) p.id];
    if (_votiFuture != null && listEquals(_votiIds, ids)) return _votiFuture!;
    _votiIds = ids;
    return _votiFuture = () async {
      try {
        final giornate = await widget.loadGiornate();
        final conVoti = giornate.where((g) => !giornataAPronostici(g.tipo));
        if (conVoti.isEmpty || ids.isEmpty) return null;
        final g = conVoti.last;
        return (numero: g.numero, voti: await widget.loadVoti(g.id, ids));
      } catch (_) {
        return null;
      }
    }();
  }

  Widget _riepilogo(
    BuildContext context,
    LineupDraft draft,
    FinestraSchieramento finestra,
    VotiGiornata? voti,
  ) {
    return LineupSummaryView(
      votiUltimaGiornata: voti,
      draft: draft,
      finestra: finestra,
      onModifica:
          finestra.formazioneAperta &&
              (draft.titolari.isNotEmpty || draft.panchina.isNotEmpty)
          ? () => setState(() => _mode = _TeamViewMode.modifica)
          : null,
      onInserisci:
          finestra.formazioneAperta &&
              draft.titolari.isEmpty &&
              draft.panchina.isEmpty
          ? () => setState(() => _mode = _TeamViewMode.composizione)
          : null,
      onPlayerTap: (player) => showPlayerDetailSheet(context, player),
    );
  }

  // ---------------------------------------------------------------------
  // Composizione guidata: un solo scroll a sezioni con CTA verso il
  // selettore full-screen.
  // ---------------------------------------------------------------------

  Widget _buildGuidedFlow(BuildContext context, LineupActive state) {
    final draft = state.draft;
    return Column(
      children: [
        Expanded(
          child: _conChip(
            context,
            draft,
            ListView(
              primary: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                const SizedBox(height: AppSpacing.md),
                BlocchiFormazione(
                  builder: (context, blocco) =>
                      _sezioneBloccoEditabile(context, draft, blocco),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!draft.isTitolariCompleti)
                  AddCta(
                    label: 'Aggiungi titolari',
                    sublabel:
                        '${FypRules.titolariCat12} di 1ª/2ª + ${FypRules.titolariCat34} di 3ª/4ª',
                    onTap: () => _openSelector(context, SelectorMode.titolari),
                  ),
                if (!draft.isPanchinaCompleta)
                  AddCta(
                    label: 'Aggiungi panchinari',
                    sublabel:
                        'Fino a ${FypRules.maxPanchina} sostituti: ognuno '
                        'entra solo nel suo blocco',
                    onTap: () => _openSelector(context, SelectorMode.panchina),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        _buildSaveButton(context, state),
      ],
    );
  }

  /// Chip di avanzamento sopra [elenco], in un `NestedScrollView`: scorrono
  /// via con l'elenco (fyp#138). Fisse sopra un `Expanded`, insieme alla barra
  /// di salvataggio e alle schede, col testo grande lasciavano all'elenco
  /// pochi punti o nessuno.
  Widget _conChip(BuildContext context, LineupDraft draft, Widget elenco) {
    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverToBoxAdapter(child: _buildProgressChips(context, draft)),
      ],
      body: elenco,
    );
  }

  Future<void> _openSelector(BuildContext context, SelectorMode mode) async {
    final bloc = context.read<LineupBloc>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        // Il route ha un context nuovo: senza value il bloc non è raggiungibile.
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: LineupSelectorPage(uid: widget.uid, initialMode: mode),
        ),
      ),
    );
    // Composizione conclusa dal selettore: si passa alla modifica a tab per
    // la revisione (il salvataggio dal dialog porta invece al riepilogo via
    // listener del success).
    if (!mounted) return;
    final s = bloc.state;
    if (_mode == _TeamViewMode.composizione &&
        s is LineupActive &&
        s.draft.isTitolariCompleti &&
        s.draft.isPanchinaCompleta) {
      setState(() => _mode = _TeamViewMode.modifica);
    }
  }

  // ---------------------------------------------------------------------
  // Gestione a tab (modifica): promozioni/declassamenti con scambio
  // guidato quando il reparto di destinazione è pieno.
  // ---------------------------------------------------------------------

  Widget _buildTabsFlow(BuildContext context, LineupActive state) {
    final draft = state.draft;
    return Column(
      children: [
        Expanded(
          child: _conChip(
            context,
            draft,
            // Ogni scheda ha il suo elenco `primary`: il controller interno
            // del `NestedScrollView` li regge entrambi.
            TabBarView(
              controller: _tabController,
              children: [
                _buildFormazioneList(context, draft),
                _buildRiserveList(context, draft),
              ],
            ),
          ),
        ),
        _buildSaveButton(context, state),
      ],
    );
  }

  /// Promuove ai titolari, o apre lo scambio se gli slot della categoria
  /// dell'entrante sono pieni.
  void _promuoviATitolare(BuildContext context, PlayerModel player) {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    if (s is! LineupActive) return;
    final libero = player.categoria <= 2
        ? s.draft.slotLiberiCat12 > 0
        : s.draft.slotLiberiCat34 > 0;
    if (libero) {
      bloc.add(MovePlayerToTitolari(player));
    } else {
      showSwapSheet(
        context: context,
        bloc: bloc,
        entrante: player,
        versoTitolari: true,
      );
    }
  }

  /// Sposta in panchina, o apre lo scambio se la panchina è piena.
  void _spostaInPanchina(BuildContext context, PlayerModel player) {
    final bloc = context.read<LineupBloc>();
    final s = bloc.state;
    if (s is! LineupActive) return;
    if (s.draft.isPanchinaCompleta) {
      showSwapSheet(
        context: context,
        bloc: bloc,
        entrante: player,
        versoTitolari: false,
      );
    } else {
      bloc.add(MovePlayerToPanchina(player));
    }
  }

  /// Chip di progresso "quiete": neutre/blu finché si compone, verdi a
  /// reparto completo, rosse SOLO per qualche secondo dopo un tentativo di
  /// salvataggio invalido (guidare senza sensazione di errore continuo).
  Widget _buildProgressChips(BuildContext context, LineupDraft draft) {
    Widget chip(String label, int fatto, int totale) {
      final completo = fatto == totale;
      final evidenzia = _evidenziaMancanze && !completo;
      final Color base = evidenzia
          ? AppColors.error
          : (completo ? AppColors.successInk : AppColors.brandBlue);
      // Fondi TENUI dai token, non la tinta con un'opacita' calcolata: il
      // design system dichiara che l'alpha non regge il contrasto AA su tutte
      // le fasce, ed e' il motivo per cui ogni famiglia ha il suo `-soft`.
      final Color fondo = evidenzia
          ? AppColors.errorSoft
          : (completo ? AppColors.successSoft : AppColors.brandBlueSoft);
      return AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: base),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (completo) ...[
              Icon(Icons.check_circle_rounded, size: 14, color: base),
              const SizedBox(width: AppSpacing.xs),
            ],
            Text(
              '$label ',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontSize: 12, color: base),
            ),
            // La quota e' un NUMERO: Archivo tabulare, cosi' le tre chip non
            // ballano mentre i conteggi cambiano.
            Text(
              '$fatto/$totale',
              style: AppNumeric.delta.copyWith(fontSize: 12, color: base),
            ),
          ],
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppLayout.pagePadding,
          AppSpacing.md,
          AppLayout.pagePadding,
          AppSpacing.md,
        ),
        // `Wrap` e pastiglie limitate a 1,5x: in una `Row` le tre chip
        // uscivano dallo schermo gia' a 1,3x.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              chip('1ª/2ª', draft.titolariCat12, FypRules.titolariCat12),
              chip('3ª/4ª', draft.titolariCat34, FypRules.titolariCat34),
              chip('Panchina', draft.panchina.length, FypRules.maxPanchina),
            ],
          ),
        ),
      ),
    );
  }

  /// Scheda «Formazione» della modifica: i due blocchi, ciascuno con i suoi
  /// titolari e sotto i suoi cambi in ordine di subentro.
  Widget _buildFormazioneList(BuildContext context, LineupDraft draft) {
    if (draft.titolari.isEmpty && draft.panchina.isEmpty) {
      return _emptyHint(
        Icons.groups_rounded,
        'Nessuno schierato.',
        'Scegli i tuoi ${FypRules.totalTitolari} titolari e '
            '${FypRules.maxPanchina} sostituti dalla scheda Disponibili.',
      );
    }
    return ListView(
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.md,
        AppLayout.pagePadding,
        AppSpacing.lg,
      ),
      children: [
        BlocchiFormazione(
          builder: (context, blocco) =>
              _sezioneBloccoEditabile(context, draft, blocco, completa: true),
        ),
      ],
    );
  }

  /// Sezione di un blocco con le azioni. [completa] = modifica (sposta in
  /// panchina, promuovi, togli); altrimenti composizione guidata (solo
  /// togli), dove si aggiunge dal selettore.
  Widget _sezioneBloccoEditabile(
    BuildContext context,
    LineupDraft draft,
    BloccoFormazione blocco, {
    bool completa = false,
  }) {
    final titolari = draft.titolariDi(blocco);
    final cambi = draft.panchinaDi(blocco);
    void togli(PlayerModel p) =>
        context.read<LineupBloc>().add(MovePlayerToRiserve(p));
    return SezioneBlocco(
      blocco: blocco,
      draft: draft,
      titolari: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final player in titolari)
            PlayerRow(
              player: player,
              actions: [
                if (completa)
                  _actionButton(
                    Icons.event_seat_rounded,
                    AppColors.brandBlue,
                    'In panchina',
                    () => _spostaInPanchina(context, player),
                  ),
                _actionButton(
                  Icons.close_rounded,
                  AppColors.error,
                  completa ? 'Tra i disponibili' : 'Rimuovi',
                  () => togli(player),
                ),
              ],
            ),
        ],
      ),
      // Il riordino resta DENTRO il blocco: è l'unico ordine che conta per
      // il subentro.
      cambi: ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cambi.length,
        onReorderItem: (oldIndex, newIndex) => context.read<LineupBloc>().add(
          ReorderPanchinaNelBlocco(blocco, oldIndex, newIndex),
        ),
        itemBuilder: (context, index) {
          final player = cambi[index];
          return PlayerRow(
            key: ValueKey(player.id),
            player: player,
            orderIndex: index + 1,
            actions: [
              if (completa)
                _actionButton(
                  Icons.arrow_upward_rounded,
                  AppColors.selectedInk,
                  'Titolare',
                  () => _promuoviATitolare(context, player),
                ),
              _actionButton(
                Icons.close_rounded,
                AppColors.error,
                completa ? 'Tra i disponibili' : 'Rimuovi',
                () => togli(player),
              ),
              ReorderableDragStartListener(
                index: index,
                // Il disegno resta l'icona; l'area di presa sale a 48dp.
                child: const SizedBox(
                  width: AppLayout.minTouchTarget,
                  height: AppLayout.minTouchTarget,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: AppColors.textDisabled,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRiserveList(BuildContext context, LineupDraft draft) {
    final riserve = draft.riserve;
    if (riserve.isEmpty) {
      return _emptyHint(
        Icons.check_circle_rounded,
        'Tutti schierati.',
        'Ogni giocatore della rosa è fra i titolari o in panchina.',
      );
    }
    return ListView.builder(
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.md,
        AppLayout.pagePadding,
        AppSpacing.lg,
      ),
      itemCount: riserve.length,
      itemBuilder: (context, index) {
        final player = riserve[index];
        return PlayerRow(
          player: player,
          actions: [
            _actionButton(
              Icons.arrow_upward_rounded,
              AppColors.selectedInk,
              'Titolare',
              () => _promuoviATitolare(context, player),
            ),
            _actionButton(
              Icons.event_seat_rounded,
              AppColors.brandBlue,
              'In panchina',
              () => _spostaInPanchina(context, player),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSaveButton(BuildContext context, LineupActive state) {
    final isSaving = state.saveStatus == LineupSaveStatus.saving;
    // Sola lettura: il salvataggio è sospeso lato server, quindi il pulsante è
    // disabilitato in anticipo (il banner globale spiega perché). maybeOf +
    // default "normal": la pagina non deve crashare se montata senza scope.
    final solaLettura = appInSolaLettura(
      AppModeScope.maybeOf(context)?.mode ?? 'normal',
    );
    // BARRA D'AZIONE, non un bottone dentro un padding: e' una delle tre
    // fasce fisse del design system, e **porta sempre lo stato** insieme al
    // comando. Prima era un rettangolo blu con l'etichetta urlata e nessuna
    // riga che dicesse cosa mancava.
    final riepilogo = state.draft.validazione.riepilogo(state.draft.conteggi);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppLayout.pagePadding,
            vertical: AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                solaLettura
                    ? 'Sola lettura: i salvataggi sono sospesi.'
                    : riepilogo ?? 'Formazione valida · pronta da salvare',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: (solaLettura || riepilogo != null)
                      ? AppColors.warningInk
                      : AppColors.successInk,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                // Fuori da readOnly e' sempre attivo (tranne durante il
                // salvataggio): un tap con formazione invalida passa dal ramo
                // di validazione del bloc, che spiega cosa manca.
                onPressed: (isSaving || solaLettura)
                    ? null
                    : () => context.read<LineupBloc>().add(
                        SaveLineup(widget.uid),
                      ),
                child: isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.surface,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(solaLettura ? 'Sola lettura' : 'Salva formazione'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Stato vuoto CONDIVISO: icona, titolo, spiegazione. Era un testo grigio
  /// centrato scritto con `textDisabled`, il token che indica un controllo
  /// DISABILITATO e che `app_colors.dart` vieta di usare come grigio chiaro
  /// generico.
  ///
  /// Scorrevole e `primary`: sta nel corpo del `NestedScrollView`, e al 200%
  /// non entra nell'altezza che resta.
  Widget _emptyHint(IconData icona, String titolo, String messaggio) =>
      StatoVuotoScorrevole(
        primary: true,
        child: EmptyState(icon: icona, title: titolo, message: messaggio),
      );

  Widget _actionButton(
    IconData icon,
    Color color,
    String tooltip,
    VoidCallback onTap,
  ) {
    return IconButton(
      icon: Icon(icon, color: color),
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}

/// Vista "rosa non pronta" AUTO-RIPARANTE: ascolta il profilo utente e fa
/// ripartire LoadLineup da sola quando il mercato risulta COMPLETATO
/// (rosterCompletato: il mercato salva la bozza una categoria alla volta,
/// una rosa parziale non basta). Mostra il progresso live degli acquisti e
/// la scorciatoia per il Mercato.
class _RosterIncompletoView extends StatefulWidget {
  final String uid;
  const _RosterIncompletoView({required this.uid});

  @override
  State<_RosterIncompletoView> createState() => _RosterIncompletoViewState();
}

class _RosterIncompletoViewState extends State<_RosterIncompletoView> {
  late final Stream<UserModel?> _userStream;
  bool _didInitDeps = false;
  bool _reloadInviato = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Stream creato una sola volta (pattern anti-risottoscrizione della home).
    if (!_didInitDeps) {
      _userStream = AuthServiceScope.of(context).getUserProfile();
      _didInitDeps = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: _userStream,
      builder: (context, snap) {
        final user = snap.data;
        final rosaPronta =
            user != null &&
            user.rosterCompletato &&
            user.roster.length >= FypRules.totalRosterSize;
        if (rosaPronta && !_reloadInviato) {
          _reloadInviato = true;
          // Fuori dal build: il dispatch fa transitare il bloc su Loading.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.read<LineupBloc>().add(LoadLineup(widget.uid));
            }
          });
        }
        if (rosaPronta) {
          // La rosa e' appena stata completata e il bloc sta ricaricando: fra
          // un istante ci sara' un elenco, e lo scheletro lo dice.
          return const SkeletonList();
        }
        final acquistati = user?.roster.length ?? 0;
        final mancanti = FypRules.totalRosterSize - acquistati;
        // Ogni divieto porta il suo motivo, con i numeri — e l'accordo di
        // numero vale anche a 1. Scorrevole: al 200% non entra sotto il
        // selettore di sezione.
        return StatoVuotoScorrevole(
          child: EmptyState(
            icon: Icons.storefront_rounded,
            title: acquistati == 0
                ? 'La tua rosa è vuota.'
                : 'Ti manca${mancanti == 1 ? '' : 'no'} $mancanti '
                      '${mancanti == 1 ? 'atleta' : 'atleti'}.',
            message: acquistati == 0
                ? 'Servono ${FypRules.totalRosterSize} atleti prima di poter '
                      'schierare una formazione.'
                : 'Hai $acquistati atleti su ${FypRules.totalRosterSize}: la '
                      'formazione si sblocca a rosa confermata.',
            action: FilledButton(
              onPressed: () => context.go('/market'),
              child: const Text('Vai al mercato'),
            ),
          ),
        );
      },
    );
  }
}
