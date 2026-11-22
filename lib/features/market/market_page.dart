import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_mode/app_mode_notifier.dart';
import '../../core/diagnostics/market_load_trace.dart';
import '../../core/utils/error_messages.dart';
import '../../core/models/player_model.dart';
import '../../core/widgets/profile_avatar_button.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/error_state.dart';
import 'widgets/roster_slot_placeholder.dart';
import '../../core/constants/fyp_rules.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/player_detail_sheet.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/budget_ring.dart';
import '../calendar/widgets/scadenza_giornata_strip.dart';
import '../../core/widgets/command_surface.dart';
import '../../core/widgets/player_row_card.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/slot_tile.dart';
import '../../core/widgets/status_banner.dart';
import '../../core/services/market_service.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_catalog_view.dart';
import 'models/market_draft.dart';
import 'market_players_page.dart';
import 'market_regulation_page.dart';
import 'widgets/market_catalog_controls.dart';

/// Testi del mercato chiuso, costruiti sulla riapertura CONFIGURATA
/// (`config/market.riaperturaSessione`), non su un mese scritto nel codice.
///
/// Quando la configurazione manca o è vuota nessuna frase nomina una data:
/// un testo neutro è preferibile a una riapertura inventata, che l'utente
/// leggerebbe come una promessa.
extension type const _CopyMercatoChiuso(String? _raw) {
  String? get _sessione {
    final v = _raw?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  /// Frase AUTONOMA sulla riapertura, da mettere dopo "la rosa sarà bloccata".
  ///
  /// Non è un complemento da incollare dopo "fino a": il valore configurato è
  /// un sintagma nominale ("la sessione di riparazione di gennaio") e la
  /// preposizione articolata non è componibile senza indovinare il genere.
  /// Sul device si leggeva "bloccata fino a la sessione di riparazione".
  String get riapertura => _sessione == null
      ? 'Il mercato riaprirà più avanti.'
      : 'Il mercato riaprirà con ${_sessione!}.';

  /// Corpo della striscia del listino a mercato chiuso (audit UI, intervento
  /// 5): è l'unico avviso, quindi dice tutto. La riapertura configurata, se
  /// c'è, sta prima della promessa di avvisare.
  String get striscia => [
    'Puoi consultare il listino e i voti, ma non cambiare la rosa.',
    if (_sessione != null) riapertura,
    'Ti avvisiamo quando riapre.',
  ].join(' ');
}

class MarketPage extends StatefulWidget {
  const MarketPage({
    super.key,
    this.marketInfoStream,
    this.onExit,
    this.trace = MarketLoadTrace.disabled,
  });

  /// Stato del mercato: apertura E testi configurabili. Serve il record
  /// completo, non il solo booleano: i messaggi di chiusura devono citare la
  /// riapertura configurata in `config/market`, mai un mese scritto nel codice.
  final Stream<MarketInfo>? marketInfoStream;

  /// Uscita dal Mercato verso la Home. Iniettabile per i test, che non
  /// hanno un GoRouter nell'albero: rende osservabile SE l'uscita avviene,
  /// che è esattamente il punto del difetto FUN-02.
  final VoidCallback? onExit;
  final MarketLoadTrace trace;

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  late PageController _pageController;
  final _listino = MarketCatalogView();
  final _sceltaPerCategoria = <int, MarketCatalogView>{};

  /// Stato di apertura del mercato: guida la matrice (aperto × rosa
  /// completata). Aggiornato via setState dallo stream corrente.
  bool? _aperto;

  /// Descrizione della prossima riapertura, da `config/market`. `null` = non
  /// configurata: i messaggi non devono nominare alcun mese.
  String? _riaperturaSessione;

  /// Avvisi chiusi con la X. Restano chiusi finche' la pagina e' montata:
  /// al rientro ricompaiono, perche' la situazione che descrivono puo'
  /// essere ancora vera. Quello che dicono resta comunque leggibile nella
  /// testata dei crediti.
  var _ultimaPossibilitaChiusa = false;
  var _creditiInsufficientiChiuso = false;
  StreamSubscription<MarketInfo>? _apertoSub;
  Timer? _skeletonTimer;
  var _skeletonVisibile = false;
  var _observedInitialLoad = false;
  var _firstMeaningfulRenderScheduled = false;
  var _firstMeaningfulRenderRecorded = false;

  @override
  void initState() {
    super.initState();
    widget.trace.snapshot(
      MarketTracePhase.rendering,
      MarketTraceOperation.pageEntry,
    );
    _pageController = PageController();
    _avviaTimerScheletro();
    _subscribeMarketOpen();
  }

  void _avviaTimerScheletro() {
    if (_skeletonTimer?.isActive == true) return;
    _skeletonVisibile = false;
    _skeletonTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _skeletonVisibile = true);
    });
  }

  void _concludiCaricamentoIniziale() {
    _skeletonTimer?.cancel();
    _skeletonTimer = null;
    _skeletonVisibile = false;
  }

  /// Primo frame utile: il frame che segue il PRIMO stato terminale del
  /// caricamento iniziale.
  ///
  /// `loadError` è terminale quanto `initial` e `alreadyCompleted`: mostra uno
  /// schermo completo con il rimedio, quindi ha un suo primo frame utile.
  /// Escluderlo lascerebbe senza `meaningfulRender` proprio gli scenari di
  /// guasto, che sono quelli che interessa misurare.
  void _recordFirstMeaningfulRender(MarketState state) {
    if (state.status == MarketStatus.loading) {
      _observedInitialLoad = true;
      return;
    }
    if (!_observedInitialLoad ||
        _firstMeaningfulRenderScheduled ||
        _firstMeaningfulRenderRecorded ||
        !_isInitialLoadTerminal(state.status)) {
      return;
    }
    _firstMeaningfulRenderScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _firstMeaningfulRenderRecorded) return;
      _firstMeaningfulRenderRecorded = true;
      widget.trace.snapshot(
        MarketTracePhase.rendering,
        MarketTraceOperation.meaningfulRender,
        state: _traceTerminalState(state.status),
        athleteCount: state.draft.players.length,
        includeTotalElapsed: true,
      );
    });
  }

  /// Il "Riprova" apre un caricamento nuovo: la pagina deve poter registrare
  /// di nuovo il primo frame utile, altrimenti il retry resterebbe invisibile
  /// nella timeline.
  void _resetFirstMeaningfulRender() {
    _observedInitialLoad = false;
    _firstMeaningfulRenderScheduled = false;
    _firstMeaningfulRenderRecorded = false;
  }

  bool _isInitialLoadTerminal(MarketStatus status) =>
      status == MarketStatus.initial ||
      status == MarketStatus.alreadyCompleted ||
      status == MarketStatus.loadError;

  MarketTraceState _traceTerminalState(MarketStatus status) => switch (status) {
    MarketStatus.initial => MarketTraceState.initial,
    MarketStatus.alreadyCompleted => MarketTraceState.alreadyCompleted,
    MarketStatus.loadError => MarketTraceState.loadError,
    _ => throw StateError('Unexpected initial market load status'),
  };

  @override
  void didUpdateWidget(covariant MarketPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.marketInfoStream, widget.marketInfoStream)) {
      _subscribeMarketOpen(resetState: true);
    }
  }

  void _subscribeMarketOpen({bool resetState = false}) {
    _apertoSub?.cancel();
    if (resetState) {
      _aperto = null;
      _riaperturaSessione = null;
    }
    final stream = widget.marketInfoStream ?? MarketService().marketInfoStream;
    _apertoSub = stream.listen((info) {
      if (!mounted) return;
      if (info.aperto == _aperto &&
          info.riaperturaSessione == _riaperturaSessione) {
        return;
      }
      setState(() {
        _aperto = info.aperto;
        _riaperturaSessione = info.riaperturaSessione;
      });
    });
  }

  @override
  void dispose() {
    _apertoSub?.cancel();
    _skeletonTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<_SceltaUscita?> _showExitWarning(BuildContext context) {
    return showDialog<_SceltaUscita>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Attenzione'),
        content: const Text(
          'Hai modifiche in corso. Vuoi salvare la bozza prima di uscire?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SceltaUscita.annulla),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SceltaUscita.esciSenzaSalvare),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Esci senza salvare'),
          ),
          ElevatedButton(
            // FUN-02: il dialogo ora si limita a riportare la SCELTA. Prima
            // faceva `add(SaveDraft())` e `pop(true)` nello stesso frame, e
            // il chiamante navigava via distruggendo il BlocProvider mentre
            // la callable era ancora in volo: l'errore veniva emesso su un
            // bloc chiuso e non raggiungeva mai l'utente.
            onPressed: () =>
                Navigator.of(dialogContext).pop(_SceltaUscita.salvaEdEsci),
            child: const Text('Salva ed esci'),
          ),
        ],
      ),
    );
  }

  /// Salva la bozza e ATTENDE l'esito del server.
  ///
  /// Ritorna true solo se il bloc ha raggiunto lo stato `saved`. La
  /// sottoscrizione allo stream è aperta PRIMA di inviare l'evento, altrimenti
  /// un salvataggio molto rapido emetterebbe l'esito prima che qualcuno stia
  /// ascoltando e l'attesa non terminerebbe mai.
  Future<bool> _salvaBozzaEAttendi(MarketBloc bloc) async {
    final esito = bloc.stream.firstWhere(
      (s) => s.status == MarketStatus.saved || s.status == MarketStatus.error,
    );
    bloc.add(SaveDraft());
    final stato = await esito;
    return stato.status == MarketStatus.saved;
  }

  void _esci(BuildContext context) {
    final onExit = widget.onExit;
    if (onExit != null) {
      onExit();
      return;
    }
    context.go('/home');
  }

  /// Conferma DEFINITIVA della prima rosa a mercato chiuso: intenzionale
  /// (`barrierDismissible:false`), spiega che dopo non sarà più modificabile
  /// fino alla riparazione. Ritorna true se l'utente conferma.
  Future<bool?> _confermaDefinitiva(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Conferma definitiva della squadra',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          'Il mercato è chiuso. Dopo aver confermato questa squadra non '
          'potrai più modificare la rosa. '
          '${_CopyMercatoChiuso(_riaperturaSessione).riapertura} Controlla '
          'attentamente tutti i giocatori prima di procedere.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Torna alla squadra'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Conferma definitivamente'),
          ),
        ],
      ),
    );
  }

  /// Annulla la modifica della rosa: se ci sono modifiche non salvate chiede
  /// conferma, poi ripristina la rosa originale e torna al riepilogo.
  Future<void> _annullaModifica(BuildContext context, MarketState state) async {
    if (state.isDirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Annullare le modifiche?'),
          content: const Text(
            'Le modifiche a questa rosa non verranno salvate: tornerai '
            'alla squadra attuale.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Continua a modificare'),
            ),
            TextButton(
              key: const ValueKey('market-confirm-cancel'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Annulla modifiche'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (context.mounted) context.read<MarketBloc>().add(CancelEdit());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketBloc, MarketState>(
      listenWhen: (prev, current) =>
          prev.currentCategoryIndex != current.currentCategoryIndex ||
          prev.status != current.status,
      listener: (context, state) {
        _recordFirstMeaningfulRender(state);
        if (state.status == MarketStatus.loading && state.allPlayers.isEmpty) {
          _avviaTimerScheletro();
        } else if (state.status != MarketStatus.loading) {
          _concludiCaricamentoIniziale();
        }
        // `hasClients` PRIMA di leggere `page`, non dopo: il getter asserisce
        // `positions.isNotEmpty`. Lo schermo di `loadError` non contiene la
        // PageView, quindi al retry riuscito lo stato torna a `initial` un
        // frame prima che la PageView si riagganci, e la vecchia condizione
        // leggeva `page` mentre il controller era staccato.
        // Senza questa guardia il retry di #8 crasha (asserzione di
        // page_view.dart:176), non è una comodità del test.
        if (_pageController.hasClients &&
            (state.status == MarketStatus.initial ||
                _pageController.page?.round() != state.currentCategoryIndex)) {
          _pageController.animateToPage(
            state.currentCategoryIndex,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }

        if (state.status == MarketStatus.saved) {
          showAppSnack(context, 'Bozza salvata.');
        }

        if (state.status == MarketStatus.completed) {
          // `successInk` e non `selectedInk`: si annuncia un ESITO, non una
          // selezione. Erano lo stesso valore per due significati diversi.
          showAppSnack(context, 'Rosa confermata.', kind: SnackKind.success);

          // FIX: Naviga al regolamento SOLO se è la prima creazione.
          // Rimosso il Navigator.push duplicato che causava il bug.
          if (!state.isEditMode) {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => const MarketRegulationPage(),
                fullscreenDialog: true,
              ),
            );
          }
        }

        if (state.status == MarketStatus.error) {
          showAppSnack(
            context,
            friendlyError(state.errorMessage ?? ''),
            kind: SnackKind.error,
          );
        }
      },
      builder: (context, state) {
        if (state.allPlayers.isEmpty &&
            (state.status == MarketStatus.notLoaded ||
                state.status == MarketStatus.loading)) {
          return _MercatoInCaricamento(scheletro: _skeletonVisibile);
        }
        // Caricamento fallito: non c'è rosa né listino da mostrare, quindi lo
        // schermo lo dice e offre il rimedio, invece di fingere un mercato
        // vuoto sotto uno snackbar che intanto è già sparito.
        if (state.status == MarketStatus.loadError) {
          return Scaffold(
            backgroundColor: Theme.of(context).colorScheme.surface,
            appBar: AppBar(title: const Text('Mercato')),
            body: ErrorState(
              message: friendlyError(
                state.errorMessage ?? 'Impossibile caricare il mercato.',
              ),
              onRetry: () {
                _resetFirstMeaningfulRender();
                _avviaTimerScheletro();
                context.read<MarketBloc>().add(LoadMarketDraft());
              },
            ),
          );
        }

        final completata =
            state.status == MarketStatus.completed ||
            state.status == MarketStatus.alreadyCompleted;
        if (completata) {
          // Rosa completata: la sezione Mercato e' il LISTINO, aperto o
          // chiuso che sia. Prima a mercato aperto mostrava il riepilogo
          // della rosa, che pero' e' gia' la sezione Squadra: due schermate
          // per lo stesso contenuto, e nessuna che desse accesso al listino
          // senza prima entrare in modifica.
          // Il pulsante di modifica compare solo a mercato aperto.
          return _ConsultazioneListino(
            players: state.allPlayers,
            view: _listino,
            mercatoAperto: _aperto,
            riaperturaSessione: _riaperturaSessione,
          );
        }
        // Da qui: rosa NON completata ⇒ procedura di creazione, consentita
        // anche a mercato chiuso (prima rosa) con conferma definitiva.

        final isOpen = _aperto ?? true;

        final currentCatReal = state.currentCategoryIndex + 1;
        final isLastCategory = state.currentCategoryIndex == 3;
        final isCurrentCatComplete = state.draft.isCategoryComplete(
          currentCatReal,
        );
        final isFirstCategory = state.currentCategoryIndex == 0;
        // Sola lettura: salvataggio e conferma sospesi lato server, quindi le
        // CTA sono disabilitate in anticipo (il banner globale spiega perché).
        // maybeOf + default "normal": nessun crash se montata senza scope.
        final solaLettura = appInSolaLettura(
          AppModeScope.maybeOf(context)?.mode ?? 'normal',
        );

        return PopScope(
          canPop: !state.isEditMode && !state.isDirty,
          onPopInvokedWithResult: (didPop, dynamic result) async {
            if (didPop) return;
            // In MODIFICA: indietro = annulla e torna al riepilogo (non alla
            // home). In prima creazione: avviso bozza e uscita verso la home.
            if (state.isEditMode) {
              await _annullaModifica(context, state);
              return;
            }
            final bloc = context.read<MarketBloc>();
            final scelta = await _showExitWarning(context);
            if (scelta == null || scelta == _SceltaUscita.annulla) return;

            if (scelta == _SceltaUscita.esciSenzaSalvare) {
              if (context.mounted) _esci(context);
              return;
            }

            // FUN-02: si esce SOLO dopo l'acknowledgement del server. Se il
            // salvataggio fallisce si resta sul Mercato: la bozza è ancora in
            // memoria, lo snackbar di errore spiega il motivo e l'utente può
            // riprovare. Prima si navigava via comunque e la bozza spariva
            // senza che nulla lo segnalasse.
            final salvata = await _salvaBozzaEAttendi(bloc);
            if (!context.mounted) return;
            if (salvata) _esci(context);
          },
          child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.surface,
            appBar: AppBar(
              leading: state.isEditMode
                  ? IconButton(
                      key: const ValueKey('market-cancel'),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Annulla modifica',
                      onPressed: () => _annullaModifica(context, state),
                    )
                  : null,
              // La categoria NON va nel titolo: la dicono le quattro quote
              // sotto la testata e l'intestazione di sezione, e nel titolo
              // veniva troncata («Modifica rosa · Ca…») per far posto a
              // «Salva bozza».
              title: Text(
                state.isEditMode ? 'Modifica la rosa' : 'Componi la rosa',
              ),
              actions: [
                // Testo dell'azione limitato a 1,3x: al 200% «Salva bozza» e
                // l'avatar uscivano dalla barra (il titolo invece si tronca
                // da solo).
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: TextButton.icon(
                    onPressed:
                        state.isDirty &&
                            state.status != MarketStatus.loading &&
                            !solaLettura
                        ? () => context.read<MarketBloc>().add(SaveDraft())
                        : null,
                    icon: const Icon(Icons.save_outlined),
                    // Sentence case: la maiuscola in mezzo alla frase non ha
                    // nessuna funzione.
                    label: const Text('Salva bozza'),
                    style: TextButton.styleFrom(
                      foregroundColor: state.isDirty
                          ? Theme.of(context).colorScheme.primary
                          : AppColors.textDisabled,
                    ),
                  ),
                ),
                // Varco verso il Profilo, che ha lasciato la barra in fondo.
                // NON in modifica: accanto a «Salva bozza», con la rosa
                // sporca, un secondo modo di uscire dalla pagina è un invito
                // a perdere il lavoro.
                if (!state.isEditMode) ...const [
                  ProfileAvatarButton(),
                  SizedBox(width: 4),
                ],
              ],
            ),
            // Le testate SCORRONO con l'elenco. Prima erano blocchi fissi in
            // una `Column` sopra un `Expanded`: su un telefono con testo
            // grande, a mercato chiuso e con i crediti insufficienti,
            // occupavano tutta l'altezza e l'elenco della categoria restava
            // alto zero (segnalazione del 13/10/2026: «non mi fa
            // modificare»). Con il `NestedScrollView` la testata esce dallo
            // schermo quando si scorre l'elenco, e l'elenco ha sempre almeno
            // l'altezza dello schermo.
            body: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // A mercato APERTO nessuno striscione (rimosso il banner
                      // "MERCATO APERTO": budget e progressione bastano). A
                      // mercato chiuso resta l'avviso "ultima possibilità", che
                      // non blocca il completamento della prima rosa.
                      if (!isOpen && !_ultimaPossibilitaChiusa)
                        _UltimaPossibilitaBanner(
                          riaperturaSessione: _riaperturaSessione,
                          onClose: () =>
                              setState(() => _ultimaPossibilitaChiusa = true),
                        ),
                      _buildTestataMercato(state),
                      _buildQuoteCategorie(state),
                      // La prossima scadenza viene DOPO crediti e quote: qui si
                      // decide la rosa, e il calendario dice entro quando serve
                      // averla pronta per schierare la formazione. Compatta: ogni
                      // riga in piu' qui e' un atleta in meno a schermo.
                      const ProssimaScadenzaStrip(compatta: true),

                      if (state.draft.remainingBudget <
                              state.minRequiredBudget &&
                          !state.draft.isRosterComplete &&
                          !_creditiInsufficientiChiuso)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppLayout.pagePadding,
                            AppSpacing.md,
                            AppLayout.pagePadding,
                            0,
                          ),
                          child: StatusBanner(
                            kind: StatusKind.error,
                            title: 'Fantapalline insufficienti',
                            message:
                                'Ti servono almeno ${state.minRequiredBudget} FP '
                                'per riempire gli slot vuoti con gli atleti più '
                                'economici.',
                            // Chiudibile: la cifra che manca resta scritta in
                            // rosso nella testata dei crediti.
                            onClose: () => setState(
                              () => _creditiInsufficientiChiuso = true,
                            ),
                            closeKey: const ValueKey(
                              'avviso-crediti-insufficienti-chiudi',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              body: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 4,
                itemBuilder: (context, index) {
                  return _buildCategoryView(index + 1, state);
                },
              ),
            ),
            // BARRA D'AZIONE: porta lo STATO insieme al comando. Prima era
            // una fila di bottoni dentro un padding, e un bottone spento non
            // diceva quanti atleti mancassero.
            bottomNavigationBar: DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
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
                        _statoBarra(state, currentCatReal, solaLettura),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isCurrentCatComplete && !solaLettura
                              ? AppColors.successInk
                              : AppColors.warningInk,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          if (!isFirstCategory) ...[
                            OutlinedButton(
                              onPressed: () => context.read<MarketBloc>().add(
                                PreviousCategory(),
                              ),
                              child: const Icon(
                                Icons.arrow_back_rounded,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                          ],
                          Expanded(
                            child: FilledButton(
                              onPressed:
                                  (state.status == MarketStatus.loading ||
                                      !isCurrentCatComplete ||
                                      solaLettura)
                                  ? null
                                  : () async {
                                      if (!isLastCategory) {
                                        context.read<MarketBloc>().add(
                                          ConfirmCategory(),
                                        );
                                        return;
                                      }
                                      // Prima rosa a mercato CHIUSO: conferma
                                      // definitiva obbligatoria (rosa poi bloccata).
                                      if (!isOpen) {
                                        final ok = await _confermaDefinitiva(
                                          context,
                                        );
                                        if (ok != true) return;
                                      }
                                      if (context.mounted) {
                                        context.read<MarketBloc>().add(
                                          ConfirmMarket(),
                                        );
                                      }
                                    },
                              child: state.status == MarketStatus.loading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: AppColors.surface,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isLastCategory
                                          ? 'Conferma la rosa'
                                          : 'Conferma la $currentCatRealª',
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Riga di stato della barra d'azione: dice **cosa manca**, con i numeri.
  ///
  /// Un bottone spento senza spiegazione e' il difetto che il design system
  /// nomina per primo: «Conferma rosa · mancano 3», non un rettangolo grigio.
  String _statoBarra(MarketState state, int categoria, bool solaLettura) {
    if (solaLettura) return 'Sola lettura: i salvataggi sono sospesi.';
    final quota = MarketDraft.categoryLimits[categoria]!;
    final presi = state.draft.getPlayersByCategory(categoria).length;
    final mancanti = quota - presi;
    if (mancanti > 0) {
      final atleti = mancanti == 1 ? 'atleta' : 'atleti';
      return 'Ti manca${mancanti == 1 ? '' : 'no'} $mancanti $atleti '
          'di $categoriaª categoria.';
    }
    if (state.draft.isRosterComplete) {
      return 'Rosa completa · ${FypRules.totalRosterSize} atleti su '
          '${FypRules.totalRosterSize}';
    }
    return '$categoriaª categoria completa · $presi su $quota';
  }

  /// TESTATA DEL MERCATO — la superficie di comando della schermata.
  ///
  /// Prima erano due strisce bianche impilate: una barra di avanzamento a
  /// quattro tacche (che misurava a che PAGINA si era, non a che punto fosse
  /// la rosa) e una riga «BUDGET RESIDUO 86 CR». Nessuna delle due diceva la
  /// cosa che serve davvero: **quanti atleti hai su venticinque, e se i
  /// crediti che restano bastano a finire**.
  ///
  /// Ora l'anello mostra il completamento della rosa, la cifra i crediti, la
  /// barra quanto e' stato speso sul budget totale, e la riga sotto lega le
  /// due cose: «264 spesi su 350 · servono almeno 3 CR per gli slot mancanti».
  Widget _buildTestataMercato(MarketState state) {
    final draft = state.draft;
    final residuo = draft.remainingBudget;
    final spesi = FypRules.maxBudget - residuo;
    final serve = state.minRequiredBudget;
    final insufficiente = residuo < serve && !draft.isRosterComplete;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.md,
        AppLayout.pagePadding,
        AppSpacing.md,
      ),
      child: CommandSurface(
        child: Row(
          children: [
            BudgetRing(
              filled: draft.players.length,
              total: FypRules.totalRosterSize,
              tone: draft.isRosterComplete
                  ? BudgetRingTone.successo
                  : insufficiente
                  ? BudgetRingTone.errore
                  : BudgetRingTone.successo,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Expanded(
                        child: CommandLabel('Fantapalline residue'),
                      ),
                      // I crediti sono il vincolo che decide ogni scelta del
                      // mercato: la cifra piu' grande della testata, con
                      // l'unita' accanto perche' non si confonda con gli
                      // atleti dell'anello.
                      // Gia' a 34 punti: oltre 1,5x la cifra non si legge
                      // meglio, spinge solo fuori dalla card l'unita'.
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.5,
                        child: Text(
                          '$residuo',
                          style: AppNumeric.price.copyWith(
                            fontSize: 34,
                            color: insufficiente
                                ? AppColors.errorSoft
                                : AppColors.successBright,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'FP',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onInverseSurface,
                        ),
                      ),
                    ],
                  ),
                  // Spaziature strette sotto la cifra: la testata cresce della
                  // cifra piu' grande e di nient'altro, l'elenco sotto no.
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: FypRules.maxBudget == 0
                          ? 0
                          : spesi / FypRules.maxBudget,
                      minHeight: 8,
                      backgroundColor: AppColors.onBrandVeil,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.onBrandFaint,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    draft.isRosterComplete
                        ? '$spesi spesi su ${FypRules.maxBudget} · rosa completa'
                        : '$spesi spesi su ${FypRules.maxBudget} · '
                              'servono almeno $serve FP per gli slot mancanti',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: insufficiente
                          ? AppColors.errorSoft
                          : AppColors.onBrandMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Le quattro quote di categoria, sempre a schermo.
  ///
  /// Sostituiscono la barra di avanzamento: quella diceva «sei alla pagina 3
  /// di 4», questa dice quanti atleti hai in ciascuna categoria e quanti ne
  /// servono — che e' il vincolo del regolamento.
  Widget _buildQuoteCategorie(MarketState state) {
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
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            for (var cat = 1; cat <= 4; cat++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final presi = state.draft.getPlayersByCategory(cat).length;
                    final quota = MarketDraft.categoryLimits[cat]!;
                    final attiva = cat == state.currentCategoryIndex + 1;
                    return SlotTile(
                      filled: presi,
                      total: quota,
                      label: '$catª',
                      state: attiva
                          ? SlotTileState.attivo
                          : presi == quota
                          ? SlotTileState.completo
                          : presi == 0
                          ? SlotTileState.vuoto
                          : SlotTileState.incompleto,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryView(int category, MarketState state) {
    final selectedPlayers = state.draft.getPlayersByCategory(category);
    final maxPlayers = MarketDraft.categoryLimits[category]!;
    final isComplete = selectedPlayers.length == maxPlayers;

    // L'intestazione della categoria e' la prima riga dell'elenco, non un
    // blocco fisso sopra di esso: con il testo grande ogni riga fissa ruba
    // spazio agli atleti, ed e' cosi' che l'elenco era arrivato ad altezza
    // zero.
    final intestazione = SectionHeader(
      title: '$categoryª categoria',
      meta: isComplete ? 'completa' : 'in composizione',
      count: '${selectedPlayers.length} / $maxPlayers',
      complete: isComplete,
    );
    final scegli = FilledButton.icon(
      onPressed: !isComplete
          ? () {
              final marketBloc = context.read<MarketBloc>();
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: marketBloc,
                    child: MarketPlayersPage(
                      catalogView: _sceltaPerCategoria.putIfAbsent(
                        category,
                        MarketCatalogView.new,
                      ),
                    ),
                  ),
                ),
              );
            }
          : null,
      icon: const Icon(Icons.add_rounded, size: 21),
      // Il verbo del bottone dice cosa succede: si sceglie un
      // atleta, non si «cerca» e basta.
      label: const Text('Scegli'),
    );
    // Sopra il 130% (stessa soglia di `PlayerRowCard`) titolo, quota e
    // bottone non stanno su una riga: il bottone va sotto, allineato a destra,
    // invece di spingere la quota fuori dallo schermo.
    final testoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final header = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: testoGrande
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                intestazione,
                Align(alignment: Alignment.centerRight, child: scegli),
              ],
            )
          : Row(
              children: [
                Expanded(child: intestazione),
                const SizedBox(width: AppSpacing.md),
                scegli,
              ],
            ),
    );

    // Giocatori acquistati seguiti dai posti ancora liberi. Con la
    // categoria vuota restava una scritta grigia in mezzo allo schermo,
    // che non diceva quanti giocatori servissero: i placeholder danno
    // alla rosa una forma fin dall'inizio. Spariscono da soli man mano
    // che gli acquisti li sostituiscono, e riappaiono a una rimozione,
    // perché il loro numero è derivato dal conteggio.
    return ListView.builder(
      // `primary`: l'elenco si aggancia al controller interno del
      // `NestedScrollView`, cosi' scorrerlo fa uscire prima la testata.
      // Esplicito perche' l'aggancio automatico vale solo su mobile, e
      // il codice gira anche sul web di sviluppo.
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      itemCount: maxPlayers + 1,
      itemBuilder: (context, riga) {
        if (riga == 0) return header;
        final index = riga - 1;
        if (index >= selectedPlayers.length) {
          return RosterSlotPlaceholder(
            categoria: category,
            numero: index - selectedPlayers.length + 1,
          );
        }
        final player = selectedPlayers[index];
        // RIGA ATLETA condivisa: dorso di categoria, avatar con le
        // iniziali tinte, prezzo nella riga di contesto. Era una
        // `ListTile` dentro un Container con raggio 12 e la stessa
        // icona di persona per tutti.
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: PlayerRowCard(
            name: player.nome,
            meta:
                '${player.categoria}ª · ${player.sesso} · '
                '${player.prezzo} FP',
            categoria: player.categoria,
            fascia: player.fascia,
            avatarUrl: player.avatarUrl,
            // Stato NORMALE, non «scelto». Il verde di `owned` distingue
            // cio' che hai gia' preso da cio' che potresti prendere: in
            // un elenco dove TUTTO e' gia' tuo non distingue nulla, e
            // tinge di verde l'intera schermata. Il verde resta nella
            // pagina «Scegli un atleta», dove la distinzione esiste.
            trailing: [
              IconButton(
                icon: const Icon(
                  Icons.remove_circle_outline_rounded,
                  color: AppColors.error,
                  size: 21,
                ),
                tooltip: 'Togli dalla rosa',
                onPressed: () =>
                    context.read<MarketBloc>().add(RemovePlayer(player)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Avviso "ultima possibilità" mostrato quando il mercato è chiuso ma la
/// prima rosa non è ancora stata completata: NON blocca la creazione.
class _UltimaPossibilitaBanner extends StatelessWidget {
  const _UltimaPossibilitaBanner({this.riaperturaSessione, this.onClose});

  /// Riapertura configurata; `null` = nessuna data da citare.
  final String? riaperturaSessione;

  /// X per chiudere l'avviso: lo stato lo tiene la pagina.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: StatusBanner(
        kind: StatusKind.warning,
        title: 'Ultima possibilità',
        message:
            'Il mercato è chiuso ma non hai ancora completato la squadra. '
            'Puoi crearla ora: dopo la conferma la rosa sarà bloccata. '
            '${_CopyMercatoChiuso(riaperturaSessione).riapertura}',
        closeKey: const ValueKey('avviso-ultima-possibilita-chiudi'),
        onClose: onClose,
      ),
    );
  }
}

/// Modalità "Consultazione listino" a mercato chiuso con rosa completata:
/// una sola striscia «Mercato chiuso» + catalogo in SOLA LETTURA (chip
/// categoria, ricerca, filtri, ordinamento; nessuna azione di
/// acquisto/rimozione/conferma né contatori).
///
/// Fino alla 2.1.1 c'era anche una finestra modale una-tantum con
/// «Conferma»: ripeteva la striscia parola per parola, bloccava lo schermo
/// per un'informazione che non c'era da confermare e usava un carattere
/// diverso dal resto dell'app (audit UI del 15/10/2026, intervento 5).
class _ConsultazioneListino extends StatefulWidget {
  const _ConsultazioneListino({
    required this.players,
    required this.view,
    required this.mercatoAperto,
    this.riaperturaSessione,
  });

  /// Riapertura configurata; `null` = nessuna data da citare.
  final String? riaperturaSessione;

  final List<PlayerModel> players;
  final MarketCatalogView view;

  /// Tri-stato e non `bool`: `null` significa "non ancora saputo".
  /// Collassarlo a false farebbe dichiarare il mercato chiuso prima che lo
  /// stream abbia risposto, cioe' affermare una cosa che non si sa ancora.
  /// A mercato aperto compare il pulsante di modifica; a mercato chiuso il
  /// listino resta consultabile ma non modificabile.
  final bool? mercatoAperto;

  @override
  State<_ConsultazioneListino> createState() => _ConsultazioneListinoState();
}

class _ConsultazioneListinoState extends State<_ConsultazioneListino> {
  MarketCatalogView get _view => widget.view;
  late var _query = _view.searchInput;
  late final _searchController = TextEditingController(text: _query);
  final _scrollKey = GlobalKey<NestedScrollViewState>();
  bool _filtersOpen = false;

  /// Striscia «Mercato chiuso» chiusa con la X (ogni avviso si chiude): il
  /// titolo «Consultazione listino» e l'assenza di «Modifica rosa» dicono
  /// gia' la stessa cosa.
  bool _promemoriaChiuso = false;

  void _updateFilters(VoidCallback update, {bool scrollToTop = true}) {
    setState(() {
      update();
      _view.resetPage();
    });
    final scroll = _scrollKey.currentState?.innerController;
    if (scrollToTop && scroll != null && scroll.hasClients) scroll.jumpTo(0);
  }

  void _clearFilters() => _updateFilters(() {
    _query = '';
    _searchController.clear();
    _view.clearFilters();
  });

  double _altezzaChip(BuildContext context) {
    final maxWidth =
        MediaQuery.sizeOf(context).width -
        2 * AppLayout.pagePadding -
        AppFilterChip.selectedLabelInset;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final style = DefaultTextStyle.of(context).style.copyWith(
      fontSize: AppFilterChip.labelFontSize,
      fontWeight: FontWeight.w800,
    );
    var height = 48.0;
    for (final label in [
      'Tutti',
      '4ª cat',
      'Ordina',
      if (_view.tiers.isNotEmpty) 'Tutte le fasce',
      for (final tier in _view.tiers) 'Fascia $tier',
    ]) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout(maxWidth: maxWidth.clamp(1.0, double.infinity));
      height = (painter.height + AppSpacing.lg + 2).clamp(
        height,
        double.infinity,
      );
    }
    painter.dispose();
    return height;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final players = _view.playersInCategory(widget.players, _view.category);
    final lista = _view.matching(players, query: _query);
    final visible = lista.length.clamp(0, _view.visibleLimit);
    final hasMore = visible < lista.length;
    final advancedFilters =
        (_view.effectiveTier != null ? 1 : 0) +
        (_view.effectivePrice != null && _view.effectivePrice != _view.bounds
            ? 1
            : 0);
    final chipHeight = _altezzaChip(context);

    return Scaffold(
      // Colori e tipografia dall'AppBarTheme: erano riscritti inline, e
      // questa era una delle pagine col titolo blu in peso 900.
      appBar: AppBar(
        title: Text(
          widget.mercatoAperto == false ? 'Consultazione listino' : 'Listino',
        ),
      ),
      floatingActionButton: widget.mercatoAperto == true
          ? FloatingActionButton.extended(
              key: const ValueKey('market-edit'),
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Modifica rosa'),
              onPressed: () => context.read<MarketBloc>().add(EditMarket()),
            )
          : null,
      // Testate che SCORRONO con l'elenco, come nella composizione: col
      // testo grande avviso, scadenza, ricerca e filtri lasciavano al
      // listino una striscia di pochi atleti.
      body: NestedScrollView(
        key: _scrollKey,
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Column(
              children: [
                // Striscia mostrata SOLO a mercato chiuso (mercatoAperto ==
                // false). Con `null` (stato ancora sconosciuto) o `true` non
                // compare: a mercato aperto il titolo dice "Listino" e il
                // pulsante "Modifica rosa" e' attivo, e un avviso "Mercato
                // chiuso" accanto a quel pulsante direbbe il falso. Stessa
                // condizione del titolo, sopra.
                if (widget.mercatoAperto == false && !_promemoriaChiuso)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppLayout.pagePadding,
                      AppSpacing.md,
                      AppLayout.pagePadding,
                      0,
                    ),
                    child: StatusBanner(
                      key: const ValueKey('avviso-mercato-chiuso'),
                      kind: StatusKind.info,
                      icon: Icons.lock_rounded,
                      title: 'Mercato chiuso',
                      message: _CopyMercatoChiuso(
                        widget.riaperturaSessione,
                      ).striscia,
                      closeKey: const ValueKey('avviso-mercato-chiuso-chiudi'),
                      onClose: () => setState(() => _promemoriaChiuso = true),
                    ),
                  ),
                const ProssimaScadenzaStrip(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: MarketSearchField(
                    controller: _searchController,
                    filledColor: AppColors.surface,
                    onInput: (value) => _view.searchInput = value,
                    onSearch: (value) => _updateFilters(() => _query = value),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppLayout.pagePadding,
                    AppSpacing.xs,
                    AppLayout.pagePadding,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        key: const ValueKey('listino-filtro-categoria'),
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final c in const [0, 1, 2, 3, 4])
                            SizedBox(
                              key: ValueKey('listino-chip-categoria-$c'),
                              height: chipHeight,
                              child: AppFilterChip(
                                wrapLabel: true,
                                label: c == 0 ? 'Tutti' : '$cª cat',
                                selected: _view.category == c,
                                onTap: () => _updateFilters(() {
                                  _view.category = c;
                                  _view.tier = null;
                                }),
                                accent: c == 0 ? null : AppColors.categoria(c),
                                accentSoft: c == 0
                                    ? null
                                    : AppColors.categoriaSoft(c),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final gender in const ['Tutti', 'M', 'F'])
                            SizedBox(
                              key: ValueKey('listino-chip-genere-$gender'),
                              height: chipHeight,
                              child: AppFilterChip(
                                wrapLabel: true,
                                label: gender,
                                selected: _view.gender == gender,
                                onTap: () =>
                                    _updateFilters(() => _view.gender = gender),
                                accent: switch (gender) {
                                  'M' => AppColors.genderM,
                                  'F' => AppColors.genderF,
                                  _ => null,
                                },
                                accentSoft: switch (gender) {
                                  'M' => AppColors.brandBlueSoft,
                                  'F' => AppColors.errorSoft,
                                  _ => null,
                                },
                              ),
                            ),
                          MenuAnchor(
                            menuChildren: [
                              for (final sort in PlayerSort.values)
                                MenuItemButton(
                                  leadingIcon: sort == _view.sort
                                      ? const Icon(Icons.check_rounded)
                                      : null,
                                  onPressed: () =>
                                      _updateFilters(() => _view.sort = sort),
                                  child: Text(sort.label),
                                ),
                            ],
                            builder: (context, controller, child) => SizedBox(
                              key: const ValueKey('listino-chip-ordina'),
                              height: chipHeight,
                              child: AppFilterChip(
                                wrapLabel: true,
                                label: 'Ordina',
                                selected: false,
                                onTap: () => controller.isOpen
                                    ? controller.close()
                                    : controller.open(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_view.bounds.min != _view.bounds.max ||
                    _view.tiers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppLayout.pagePadding,
                    ),
                    child: ExpansionTile(
                      expansionAnimationStyle:
                          MediaQuery.disableAnimationsOf(context)
                          ? AnimationStyle.noAnimation
                          : null,
                      initiallyExpanded: _filtersOpen,
                      onExpansionChanged: (open) => _filtersOpen = open,
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(
                        bottom: AppSpacing.sm,
                      ),
                      leading: const Icon(Icons.tune_rounded),
                      title: Text(
                        advancedFilters == 0
                            ? 'Prezzo e fascia'
                            : 'Prezzo e fascia ($advancedFilters)',
                      ),
                      children: [
                        if (_view.tiers.isNotEmpty)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm,
                                children: [
                                  for (final tier in [null, ..._view.tiers])
                                    SizedBox(
                                      key: ValueKey(
                                        'listino-chip-fascia-$tier',
                                      ),
                                      height: chipHeight,
                                      child: AppFilterChip(
                                        wrapLabel: true,
                                        label: tier == null
                                            ? 'Tutte le fasce'
                                            : 'Fascia $tier',
                                        selected: _view.effectiveTier == tier,
                                        onTap: () => _updateFilters(
                                          () => _view.tier = tier,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        MarketPriceFilter(
                          bounds: _view.bounds,
                          selected: _view.effectivePrice,
                          onSelected: (price) => _updateFilters(
                            () => _view.price = price,
                            scrollToTop: false,
                          ),
                        ),
                        if (advancedFilters > 0)
                          TextButton(
                            onPressed: () => _updateFilters(() {
                              _view.tier = null;
                              _view.price = null;
                            }),
                            child: const Text('Azzera prezzo e fascia'),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
        body: lista.isEmpty
            ? CustomScrollView(
                primary: true,
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Nessun atleta con questi filtri.',
                      message: 'Prova ad allargare la ricerca.',
                      action: TextButton(
                        onPressed: _clearFilters,
                        child: const Text('Azzera filtri'),
                      ),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                // Controller interno del `NestedScrollView`.
                primary: true,
                padding: const EdgeInsets.fromLTRB(
                  AppLayout.pagePadding,
                  AppSpacing.sm,
                  AppLayout.pagePadding,
                  AppSpacing.xl,
                ),
                itemCount: visible + (hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == visible) {
                    return Padding(
                      // L'azione «Modifica rosa» si sovrappone al listino.
                      padding: EdgeInsets.only(
                        bottom: widget.mercatoAperto == true ? 56 : 0,
                      ),
                      child: MarketNextPage(
                        onPressed: () => setState(_view.loadMore),
                      ),
                    );
                  }
                  final p = lista[i];
                  // Riga atleta condivisa, con la pastiglia della fascia
                  // ufficiale accanto ai metadati.
                  return Padding(
                    key: ValueKey(p.id),
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: PlayerRowCard(
                      name: p.nome,
                      meta: '${p.categoria}ª · ${p.sesso} · ${p.prezzo} FP',
                      categoria: p.categoria,
                      fascia: p.fascia,
                      avatarUrl: p.avatarUrl,
                      metadatiSuPiuRighe: true,
                      onTap: () => showPlayerDetailSheet(
                        context,
                        p,
                        mostraStorico: true,
                      ),
                      trailing: [
                        MediaBadge(
                          key: ValueKey('listino-media-${p.id}'),
                          player: p,
                          allineata: true,
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Esito del dialogo di uscita dal Mercato (FUN-02).
///
/// Prima il dialogo restituiva un `bool?` che significava "puoi uscire", e
/// il salvataggio partiva dentro il dialogo stesso senza essere atteso.
/// Distinguere le tre scelte permette al chiamante di attendere il server
/// prima di decidere se uscire davvero.
enum _SceltaUscita { annulla, esciSenzaSalvare, salvaEdEsci }

/// Stato del listino mentre profilo, rosa e catalogo vengono letti. La forma
/// segue la schermata reale e non anticipa il falso stato `0 / 25`.
class _MercatoInCaricamento extends StatelessWidget {
  const _MercatoInCaricamento({required this.scheletro});

  final bool scheletro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(scheletro ? 'Mercato' : 'Caricamento del mercato'),
      ),
      body: SafeArea(
        child: scheletro
            ? Semantics(
                container: true,
                label: 'Caricamento del mercato',
                child: ExcludeSemantics(
                  child: ListView(
                    key: const ValueKey('market-loading-skeleton'),
                    padding: const EdgeInsets.all(AppLayout.pagePadding),
                    children: [
                      _blocco(140, 24),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: List.generate(
                          4,
                          (index) => Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: index == 3 ? 0 : AppSpacing.sm,
                              ),
                              child: _blocco(40, AppRadius.md),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _blocco(74, AppRadius.lg),
                      const SizedBox(height: AppSpacing.md),
                      for (var i = 0; i < 5; i++) ...[
                        _blocco(76, AppRadius.lg),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              )
            : const Center(child: Text('Caricamento del mercato…')),
      ),
    );
  }

  Widget _blocco(double altezza, double raggio) => Container(
    height: altezza,
    decoration: BoxDecoration(
      color: AppColors.border.withValues(alpha: 0.42),
      borderRadius: BorderRadius.circular(raggio),
    ),
  );
}
