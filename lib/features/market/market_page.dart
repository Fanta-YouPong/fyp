import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/market_service.dart';
import 'bloc/market_bloc.dart';
import 'bloc/market_event.dart';
import 'bloc/market_state.dart';
import 'models/market_draft.dart';
import 'market_players_page.dart';
import 'market_regulation_page.dart';
import 'team_summary_page.dart';

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  late PageController _pageController;

  /// Stato di apertura del mercato per disabilitare la conferma a mercato
  /// chiuso (stream creato una volta: no risottoscrizione a ogni rebuild).
  final Stream<bool> _apertoStream = MarketService().isMercatoApertoStream;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<bool?> _showExitWarning(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Attenzione'),
        content: const Text('Hai modifiche in corso. Vuoi salvare la bozza prima di uscire?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annulla'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Esci senza salvare'),
          ),
          ElevatedButton(
            onPressed: () {
              context.read<MarketBloc>().add(SaveDraft());
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Salva ed esci'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MarketBloc, MarketState>(
      listenWhen: (prev, current) => 
          prev.currentCategoryIndex != current.currentCategoryIndex || 
          prev.status != current.status,
      listener: (context, state) {
        if (state.status == MarketStatus.initial || _pageController.page?.round() != state.currentCategoryIndex) {
          if (_pageController.hasClients) {
            _pageController.animateToPage(
              state.currentCategoryIndex,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
        }

        if (state.status == MarketStatus.saved) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bozza salvata con successo!'),
              backgroundColor: Colors.blue,
              duration: Duration(seconds: 2),
            ),
          );
        }
        
        if (state.status == MarketStatus.completed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Roster confermato e salvato definitivamente!'),
              backgroundColor: Colors.green,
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
              content: Text('Errore: ${state.errorMessage}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      builder: (context, state) {
        if (state.status == MarketStatus.completed || state.status == MarketStatus.alreadyCompleted) {
          return TeamSummaryPage(draft: state.draft);
        }

        final currentCatReal = state.currentCategoryIndex + 1;
        final isLastCategory = state.currentCategoryIndex == 3;
        final isCurrentCatComplete = state.draft.isCategoryComplete(currentCatReal);
        final isFirstCategory = state.currentCategoryIndex == 0;
        
        return PopScope(
          canPop: !state.isDirty,
          onPopInvokedWithResult: (didPop, dynamic result) async {
            if (didPop) return;
            // Bozza con modifiche non salvate: conferma prima di lasciare il mercato.
            final shouldPop = await _showExitWarning(context);
            if (shouldPop == true && context.mounted) {
              context.go('/home');
            }
          },
          child: Scaffold(
                backgroundColor: Theme.of(context).colorScheme.surface,
                appBar: AppBar(
                  title: Text('Mercato - Categoria $currentCatReal'),
                  actions: [
                    TextButton.icon(
                      onPressed: state.isDirty && state.status != MarketStatus.loading
                          ? () => context.read<MarketBloc>().add(SaveDraft())
                          : null,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text("Salva Bozza"),
                      style: TextButton.styleFrom(
                        foregroundColor: state.isDirty 
                            ? Theme.of(context).colorScheme.primary 
                            : Colors.grey.shade400,
                      ),
                    )
                  ],
                ),
                body: Column(
                  children: [
                    const _MarketDeadlineBanner(),
                    _buildProgressBar(state.currentCategoryIndex),
                    _buildBudgetHeader(state.draft.remainingBudget),
                    
                    if (state.draft.remainingBudget < state.minRequiredBudget && !state.draft.isRosterComplete)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        color: Colors.red.shade50,
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Crediti insufficienti! Ti servono almeno ${state.minRequiredBudget} CR per completare gli slot vuoti con i giocatori più economici.',
                                style: TextStyle(color: Colors.red.shade900, fontSize: 13, fontWeight: FontWeight.bold),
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
                              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                            ),
                            onPressed: () => context.read<MarketBloc>().add(PreviousCategory()),
                            child: Icon(Icons.arrow_back_rounded, color: Theme.of(context).colorScheme.primary),
                          ),
                          const SizedBox(width: 12),
                        ],
                        
                        Expanded(
                          // A mercato CHIUSO la conferma è disabilitata (il
                          // backend rifiuta comunque saveRoster): l'utente
                          // capisce subito perché non può salvare.
                          child: StreamBuilder<bool>(
                            stream: _apertoStream,
                            initialData: true,
                            builder: (context, snap) {
                              final aperto = snap.data ?? true;
                              final loading =
                                  state.status == MarketStatus.loading;
                              final abilitato =
                                  aperto && isCurrentCatComplete && !loading;
                              return ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  backgroundColor: !aperto
                                      ? Colors.grey.shade500
                                      : (isCurrentCatComplete
                                          ? Theme.of(context).colorScheme.primary
                                          : Colors.grey.shade400),
                                  disabledBackgroundColor: !aperto
                                      ? Colors.grey.shade500
                                      : Colors.grey.shade400,
                                ),
                                onPressed: abilitato
                                    ? () {
                                        if (isLastCategory) {
                                          context.read<MarketBloc>().add(ConfirmMarket());
                                        } else {
                                          context.read<MarketBloc>().add(ConfirmCategory());
                                        }
                                      }
                                    : null,
                                child: loading
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : Text(
                                        !aperto
                                            ? 'MERCATO CHIUSO'
                                            : (isLastCategory ? 'CONFERMA ROSTER' : 'CONFERMA CATEGORIA $currentCatReal'),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                                      ),
                              );
                            },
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
      backgroundColor: Colors.grey.shade200,
      valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
    );
  } 

  Widget _buildBudgetHeader(int budget) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.02), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('BUDGET RESIDUO', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.bold, fontSize: 14)),
          Text('$budget CR', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w900, fontSize: 20)),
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
                  Text('Acquistati: ${selectedPlayers.length} / $maxPlayers', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  if (isComplete) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.green.shade300)),
                      child: Text('COMPLETATA', style: TextStyle(color: Colors.green.shade700, fontSize: 10, fontWeight: FontWeight.w900)),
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
          child: selectedPlayers.isEmpty
              ? Center(child: Text('Nessun giocatore di $categoryª Categoria', style: TextStyle(color: Colors.grey.shade500)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: selectedPlayers.length,
                  itemBuilder: (context, index) {
                    final player = selectedPlayers[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
                      child: ListTile(
                        leading: CircleAvatar(backgroundImage: NetworkImage(player.avatarUrl), backgroundColor: Colors.blue.shade50),
                        title: Text(player.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${player.prezzo} CR • ${player.sesso}', style: TextStyle(color: Colors.grey.shade600)),
                        trailing: IconButton(
                          icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                          onPressed: () => context.read<MarketBloc>().add(RemovePlayer(player)),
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

/// Banner con la SCADENZA UNICA del mercato (piano v3 B25): mostra data
/// e countdown finché il mercato è aperto; a scadenza superata (o flag
/// chiuso) segnala che la rosa non è più modificabile. Il confine
/// autoritativo resta la callable saveRoster (flag + timestamp).
/// Card con lo stato del mercato: countdown VIVO (ribuild locale ogni
/// secondo) fino alla scadenza unica, poi stato chiuso. Lo stream è
/// creato una sola volta (ri-crearlo a ogni tick = una nuova
/// sottoscrizione Firestore al secondo).
class _MarketDeadlineBanner extends StatefulWidget {
  const _MarketDeadlineBanner();

  @override
  State<_MarketDeadlineBanner> createState() =>
      _MarketDeadlineBannerState();
}

class _MarketDeadlineBannerState extends State<_MarketDeadlineBanner> {
  late final Stream<
          ({bool aperto, DateTime? chiusuraAt, String? riaperturaTesto})>
      _stream = MarketService().marketInfoStream;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
        const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<
        ({bool aperto, DateTime? chiusuraAt, String? riaperturaTesto})>(
      stream: _stream,
      builder: (context, snap) {
        final info = snap.data;
        if (info == null) return const SizedBox.shrink();

        final chiusura = info.chiusuraAt;
        final now = DateTime.now();
        // Ricalcolato a ogni secondo: allo scadere il banner passa da
        // solo a CHIUSO anche senza un nuovo snapshot dal server.
        final aperto = info.aperto &&
            (chiusura == null || now.isBefore(chiusura));

        if (!aperto) return _cardChiuso(info.riaperturaTesto);
        if (chiusura == null) return const SizedBox.shrink();
        return _cardAperto(chiusura.toLocal(),
            chiusura.difference(now));
      },
    );
  }

  /// Banner CHIUSO grande e centrale: uno degli elementi principali della
  /// pagina, riconoscibile a colpo d'occhio (icona + testo + colore di
  /// chiusura). Il testo di riapertura è configurabile (fallback gennaio).
  Widget _cardChiuso(String? riaperturaTesto) {
    final riapertura =
        (riaperturaTesto != null && riaperturaTesto.trim().isNotEmpty)
            ? riaperturaTesto
            : 'durante la sessione di riparazione di gennaio';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF334155), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.20),
                shape: BoxShape.circle),
            child: const Icon(Icons.lock_rounded, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 14),
          const Text('Mercato chiuso',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('Il mercato riaprirà $riapertura.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 6),
          Text('Puoi consultare i giocatori, ma non puoi modificare la rosa.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6), fontSize: 12)),
        ],
      ),
    );
  }

  Widget _cardAperto(DateTime chiusura, Duration resto) {
    final urgente = resto.inHours < 6;
    final colori = urgente
        ? const [Color(0xFFEA580C), Color(0xFFC2410C)]
        : const [Color(0xFF1D4ED8), Color(0xFF1E3A8A)];
    String due(int n) => n.toString().padLeft(2, '0');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: colori,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: colori.first.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          _iconaTonda(urgente
              ? Icons.local_fire_department_rounded
              : Icons.storefront_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    urgente
                        ? 'IL MERCATO STA PER CHIUDERE'
                        : 'MERCATO APERTO',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2)),
                const SizedBox(height: 2),
                Text(
                  'Chiude ${due(chiusura.day)}/${due(chiusura.month)} '
                  'alle ${due(chiusura.hour)}:${due(chiusura.minute)}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _countdown(resto),
        ],
      ),
    );
  }

  Widget _countdown(Duration resto) {
    if (resto.isNegative) return const SizedBox.shrink();
    final giorni = resto.inDays;
    final cifre = <(String, String)>[
      if (giorni > 0) ('$giorni', giorni == 1 ? 'GIORNO' : 'GIORNI'),
      ('${resto.inHours % 24}'.padLeft(2, '0'), 'ORE'),
      ('${resto.inMinutes % 60}'.padLeft(2, '0'), 'MIN'),
      if (giorni == 0)
        ('${resto.inSeconds % 60}'.padLeft(2, '0'), 'SEC'),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < cifre.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 3),
              child: Text(':',
                  style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w900,
                      fontSize: 16)),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cifre[i].$1,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
              const SizedBox(height: 2),
              Text(cifre[i].$2,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _iconaTonda(IconData icona) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        shape: BoxShape.circle,
      ),
      child: Icon(icona, color: Colors.white, size: 22),
    );
  }
}