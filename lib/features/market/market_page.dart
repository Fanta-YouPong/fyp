import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_mode/app_mode_notifier.dart';
import '../../core/diagnostics/market_load_trace.dart';
import '../../core/utils/error_messages.dart';
import '../../core/models/player_model.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/widgets/error_state.dart';
import 'widgets/roster_slot_placeholder.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/market_service.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_draft.dart';
import 'services/market_closed_notice_service.dart';
import 'market_players_page.dart';
import 'market_regulation_page.dart';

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

  String get corpoDialog => _sessione == null
      ? 'Il mercato è chiuso. Da qui puoi consultare il listino, ma non '
            'modificare la rosa.'
      : 'Il mercato riaprirà con ${_sessione!}. Da qui puoi consultare il '
            'listino, ma non modificare la rosa.';

  String get banner => _sessione == null
      ? 'Mercato chiuso · solo consultazione.'
      : 'Mercato chiuso · riapre con ${_sessione!}. Solo consultazione.';
}

class MarketPage extends StatefulWidget {
  const MarketPage({
    super.key,
    this.marketInfoStream,
    this.closedNoticeStore,
    this.onExit,
    this.trace = MarketLoadTrace.disabled,
  });

  /// Stato del mercato: apertura E testi configurabili. Serve il record
  /// completo, non il solo booleano: i messaggi di chiusura devono citare la
  /// riapertura configurata in `config/market`, mai un mese scritto nel codice.
  final Stream<MarketInfo>? marketInfoStream;
  final MarketClosedNoticeStore? closedNoticeStore;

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

  /// Stato di apertura del mercato: guida la matrice (aperto × rosa
  /// completata). Aggiornato via setState dallo stream corrente.
  bool? _aperto;

  /// Descrizione della prossima riapertura, da `config/market`. `null` = non
  /// configurata: i messaggi non devono nominare alcun mese.
  String? _riaperturaSessione;
  StreamSubscription<MarketInfo>? _apertoSub;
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
    _subscribeMarketOpen();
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bozza salvata con successo!'),
              backgroundColor: AppColors.info,
              duration: Duration(seconds: 2),
            ),
          );
        }

        if (state.status == MarketStatus.completed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Roster confermato e salvato definitivamente!'),
              backgroundColor: AppColors.selectedInk,
              duration: Duration(seconds: 3),
            ),
          );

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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(friendlyError(state.errorMessage ?? '')),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      builder: (context, state) {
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
            uid: AuthServiceScope.of(context).currentUser?.uid,
            noticeStore: widget.closedNoticeStore,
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
              title: Text(
                state.isEditMode
                    ? 'Modifica rosa · Cat. $currentCatReal'
                    : 'Mercato - Categoria $currentCatReal',
              ),
              actions: [
                TextButton.icon(
                  onPressed:
                      state.isDirty &&
                          state.status != MarketStatus.loading &&
                          !solaLettura
                      ? () => context.read<MarketBloc>().add(SaveDraft())
                      : null,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text("Salva Bozza"),
                  style: TextButton.styleFrom(
                    foregroundColor: state.isDirty
                        ? Theme.of(context).colorScheme.primary
                        : AppColors.textDisabled,
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                // A mercato APERTO nessuno striscione (rimosso il banner
                // "MERCATO APERTO": budget e progressione bastano). A
                // mercato chiuso resta l'avviso "ultima possibilità", che
                // non blocca il completamento della prima rosa.
                if (!isOpen)
                  _UltimaPossibilitaBanner(
                    riaperturaSessione: _riaperturaSessione,
                  ),
                _buildProgressBar(state.currentCategoryIndex),
                _buildBudgetHeader(state.draft.remainingBudget),

                if (state.draft.remainingBudget < state.minRequiredBudget &&
                    !state.draft.isRosterComplete)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    color: AppColors.errorSoft,
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Crediti insufficienti! Ti servono almeno ${state.minRequiredBudget} CR per completare gli slot vuoti con i giocatori più economici.',
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 4,
                    itemBuilder: (context, index) {
                      return _buildCategoryView(index + 1, state);
                    },
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    if (!isFirstCategory) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 20,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          ),
                        ),
                        onPressed: () =>
                            context.read<MarketBloc>().add(PreviousCategory()),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],

                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          backgroundColor: isCurrentCatComplete && !solaLettura
                              ? Theme.of(context).colorScheme.primary
                              : AppColors.textDisabled,
                        ),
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
                                  final ok = await _confermaDefinitiva(context);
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
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isLastCategory
                                    ? 'CONFERMA ROSTER'
                                    : 'CONFERMA CATEGORIA $currentCatReal',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(int currentIndex) {
    return LinearProgressIndicator(
      value: (currentIndex + 1) / 4,
      minHeight: 6,
      backgroundColor: AppColors.border,
      valueColor: AlwaysStoppedAnimation<Color>(
        Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Widget _buildBudgetHeader(int budget) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'BUDGET RESIDUO',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          Text(
            '$budget CR',
            style: const TextStyle(
              color: AppColors.selectedInk,
              fontWeight: FontWeight.w900,
              fontSize: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryView(int category, MarketState state) {
    final selectedPlayers = state.draft.getPlayersByCategory(category);
    final maxPlayers = MarketDraft.categoryLimits[category]!;
    final isComplete = selectedPlayers.length == maxPlayers;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Acquistati: ${selectedPlayers.length} / $maxPlayers',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (isComplete) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.selectedSoft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.selected),
                      ),
                      child: Text(
                        'COMPLETATA',
                        style: TextStyle(
                          color: AppColors.selectedInk,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              ElevatedButton.icon(
                onPressed: !isComplete
                    ? () {
                        final marketBloc = context.read<MarketBloc>();
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(
                            builder: (_) => BlocProvider.value(
                              value: marketBloc,
                              child: const MarketPlayersPage(),
                            ),
                          ),
                        );
                      }
                    : null,
                icon: const Icon(Icons.person_add_rounded, size: 20),
                label: const Text('Cerca'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          // Giocatori acquistati seguiti dai posti ancora liberi. Con la
          // categoria vuota restava una scritta grigia in mezzo allo schermo,
          // che non diceva quanti giocatori servissero: i placeholder danno
          // alla rosa una forma fin dall'inizio. Spariscono da soli man mano
          // che gli acquisti li sostituiscono, e riappaiono a una rimozione,
          // perché il loro numero è derivato dal conteggio.
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: maxPlayers,
            itemBuilder: (context, index) {
              if (index >= selectedPlayers.length) {
                return RosterSlotPlaceholder(
                  categoria: category,
                  numero: index - selectedPlayers.length + 1,
                );
              }
              final player = selectedPlayers[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    // Guardia sull'url vuoto, come in ogni altra schermata:
                    // NetworkImage('') solleva NetworkImageLoadException
                    // invece di degradare. Qui era l'unico punto che ne
                    // faceva a meno.
                    backgroundImage: player.avatarUrl.isNotEmpty
                        ? NetworkImage(player.avatarUrl)
                        : null,
                    backgroundColor: AppColors.brandBlueSoft,
                    child: player.avatarUrl.isEmpty
                        ? const Icon(
                            Icons.person_rounded,
                            color: AppColors.brandBlue,
                          )
                        : null,
                  ),
                  title: Text(
                    player.nome,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${player.prezzo} CR • ${player.sesso}',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.remove_circle_outline,
                      color: AppColors.error,
                    ),
                    onPressed: () =>
                        context.read<MarketBloc>().add(RemovePlayer(player)),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Avviso "ultima possibilità" mostrato quando il mercato è chiuso ma la
/// prima rosa non è ancora stata completata: NON blocca la creazione.
class _UltimaPossibilitaBanner extends StatelessWidget {
  const _UltimaPossibilitaBanner({this.riaperturaSessione});

  /// Riapertura configurata; `null` = nessuna data da citare.
  final String? riaperturaSessione;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ultima possibilità',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Il mercato è chiuso ma non hai ancora completato la '
                  'squadra. Puoi crearla ora: dopo la conferma la rosa sarà '
                  'bloccata. '
                  '${_CopyMercatoChiuso(riaperturaSessione).riapertura}',
                  style: TextStyle(fontSize: 12, color: AppColors.warning),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Modalità "Consultazione listino" a mercato chiuso con rosa completata:
/// modal informativo una-tantum per account + reminder + catalogo in
/// SOLA LETTURA (chip categoria, ricerca, filtri, ordinamento; nessuna
/// azione di acquisto/rimozione/conferma né contatori).
class _ConsultazioneListino extends StatefulWidget {
  const _ConsultazioneListino({
    required this.players,
    required this.uid,
    required this.noticeStore,
    required this.mercatoAperto,
    this.riaperturaSessione,
  });

  /// Riapertura configurata; `null` = nessuna data da citare.
  final String? riaperturaSessione;

  final List<PlayerModel> players;
  final String? uid;
  final MarketClosedNoticeStore? noticeStore;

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
  int _categoria = 0; // 0 = Tutti
  String _sesso = 'Tutti';
  String _query = '';
  PlayerSort _sort = PlayerSort.prezzoDesc;

  /// L'avviso si reclama una volta sola per montaggio, anche se lo stato del
  /// mercato cambia piu' volte.
  bool _noticeRichiesto = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _claimAndShowNotice());
  }

  @override
  void didUpdateWidget(covariant _ConsultazioneListino oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Al primo frame lo stato del mercato puo' essere ancora sconosciuto:
    // senza questo, l'avviso non comparirebbe mai perche' il tentativo
    // iniziale trova `null` e si ferma.
    if (oldWidget.mercatoAperto != widget.mercatoAperto) {
      _claimAndShowNotice();
    }
  }

  Future<void> _claimAndShowNotice() async {
    // L'avviso spiega che la rosa non e' piu' modificabile: a mercato
    // aperto, o prima di saperlo, direbbe il falso.
    if (widget.mercatoAperto != false) return;
    if (_noticeRichiesto) return;
    _noticeRichiesto = true;
    final uid = widget.uid;
    if (uid == null) return;

    final bool shouldShow;
    try {
      final store = widget.noticeStore ?? FirestoreMarketClosedNoticeStore();
      shouldShow = await store.claim(uid);
    } catch (_) {
      return;
    }
    if (!mounted || !shouldShow) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.lock_rounded, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            const Text(
              'Mercato chiuso',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        content: Text(
          _CopyMercatoChiuso(widget.riaperturaSessione).corpoDialog,
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var lista = widget.players.where((p) {
      final okCat = _categoria == 0 || p.categoria == _categoria;
      final okSesso = _sesso == 'Tutti' || p.sesso == _sesso;
      final okNome = _query.isEmpty || p.nome.toLowerCase().contains(_query);
      return okCat && okSesso && okNome;
    }).toList();
    lista.sort(
      (a, b) => switch (_sort) {
        PlayerSort.prezzoDesc => b.prezzo.compareTo(a.prezzo),
        PlayerSort.prezzoAsc => a.prezzo.compareTo(b.prezzo),
        // Media viva desc; i senza-voto (null) in coda.
        PlayerSort.mediaDesc => (b.media ?? -1).compareTo(a.media ?? -1),
        PlayerSort.nomeAsc => a.nome.compareTo(b.nome),
        PlayerSort.nomeDesc => b.nome.compareTo(a.nome),
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.mercatoAperto == false ? 'Consultazione listino' : 'Listino',
          style: const TextStyle(
            color: AppColors.brandBlue,
            fontWeight: FontWeight.w900,
          ),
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
      body: Column(
        children: [
          // Reminder mostrato SOLO a mercato chiuso (mercatoAperto == false).
          // Con `null` (stato ancora sconosciuto) o `true` non compare: a
          // mercato aperto il titolo dice "Listino" e il pulsante "Modifica
          // rosa" e' attivo, e un banner "Mercato chiuso · Solo consultazione"
          // accanto a quel pulsante direbbe il falso. Stessa condizione del
          // titolo (sopra) e dell'avviso che si reclama in _claimAndShowNotice.
          if (widget.mercatoAperto == false)
            Container(
              width: double.infinity,
              color: AppColors.border,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _CopyMercatoChiuso(widget.riaperturaSessione).banner,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              textInputAction: TextInputAction.search,
              // La ricerca filtra già a ogni carattere: "Cerca" non ha altro
              // da fare che togliersi di mezzo e mostrare i risultati.
              onSubmitted: (_) => chiudiTastiera(),
              decoration: InputDecoration(
                hintText: 'Cerca per nome...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.brandBlue,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in const [0, 1, 2, 3, 4])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppFilterChip(
                      label: c == 0 ? 'Tutti' : '$cª cat',
                      selected: _categoria == c,
                      onTap: () => setState(() => _categoria = c),
                      // "Tutti" non è una categoria: resta neutro, così le
                      // quattro tinte restano riferite a qualcosa.
                      accent: c == 0 ? null : AppColors.categoria(c),
                      accentSoft: c == 0 ? null : AppColors.categoriaSoft(c),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              for (final s in const ['Tutti', 'M', 'F'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: AppFilterChip(
                    label: s,
                    selected: _sesso == s,
                    onTap: () => setState(() => _sesso = s),
                    accent: switch (s) {
                      'M' => AppColors.genderM,
                      'F' => AppColors.genderF,
                      _ => null,
                    },
                    accentSoft: switch (s) {
                      'M' => AppColors.brandBlueSoft,
                      'F' => AppColors.errorSoft,
                      _ => null,
                    },
                  ),
                ),
              const Spacer(),
              PopupMenuButton<PlayerSort>(
                initialValue: _sort,
                onSelected: (v) => setState(() => _sort = v),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: PlayerSort.prezzoDesc,
                    child: Text('Prezzo ↓'),
                  ),
                  PopupMenuItem(
                    value: PlayerSort.prezzoAsc,
                    child: Text('Prezzo ↑'),
                  ),
                  PopupMenuItem(
                    value: PlayerSort.mediaDesc,
                    child: Text('Media ↓'),
                  ),
                  PopupMenuItem(
                    value: PlayerSort.nomeAsc,
                    child: Text('Nome A-Z'),
                  ),
                  PopupMenuItem(
                    value: PlayerSort.nomeDesc,
                    child: Text('Nome Z-A'),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(Icons.sort_rounded, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      const Text('Ordina'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: lista.isEmpty
                ? Center(
                    child: Text(
                      'Nessun giocatore.',
                      style: TextStyle(color: AppColors.textDisabled),
                    ),
                  )
                : ListView.builder(
                    itemCount: lista.length,
                    itemBuilder: (context, i) {
                      final p = lista[i];
                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.brandBlue.withValues(
                              alpha: 0.1,
                            ),
                            backgroundImage: p.avatarUrl.isNotEmpty
                                ? NetworkImage(p.avatarUrl)
                                : null,
                            child: p.avatarUrl.isEmpty
                                ? const Icon(
                                    Icons.person,
                                    color: AppColors.brandBlue,
                                  )
                                : null,
                          ),
                          title: Text(
                            p.nome,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          isThreeLine: true,
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // La fascia è un dato tecnico del listino: non
                              // viene mostrata all'utente in nessuna schermata.
                              Text(
                                '${p.categoria}ª cat · ${p.sesso}',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              MediaBadge(player: p),
                            ],
                          ),
                          trailing: Text(
                            '${p.prezzo} CR',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: AppColors.selectedInk,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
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
