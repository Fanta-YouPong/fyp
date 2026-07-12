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
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              backgroundColor: isCurrentCatComplete 
                                ? Theme.of(context).colorScheme.primary 
                                : Colors.grey.shade400,
                            ),
                            onPressed: state.status == MarketStatus.loading ? null : (
                                isCurrentCatComplete
                                  ? () {
                                      if (isLastCategory) {
                                        context.read<MarketBloc>().add(ConfirmMarket());
                                      } else {
                                        context.read<MarketBloc>().add(ConfirmCategory());
                                      }
                                    }
                                  : null
                            ),
                            child: state.status == MarketStatus.loading 
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : Text(
                                  isLastCategory ? 'CONFERMA ROSTER' : 'CONFERMA CATEGORIA $currentCatReal',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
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
class _MarketDeadlineBanner extends StatelessWidget {
  const _MarketDeadlineBanner();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<({bool aperto, DateTime? chiusuraAt})>(
      stream: MarketService().marketInfoStream,
      builder: (context, snap) {
        final info = snap.data;
        if (info == null) return const SizedBox.shrink();

        if (!info.aperto) {
          return Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.red.shade50,
            child: Row(
              children: [
                Icon(Icons.lock, color: Colors.red.shade700, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mercato CHIUSO: la rosa non è più modificabile. '
                    'Puoi ancora cambiare la formazione fino alle deadline '
                    'delle giornate.',
                    style: TextStyle(
                        color: Colors.red.shade900,
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        }

        final chiusura = info.chiusuraAt;
        if (chiusura == null) return const SizedBox.shrink();

        final resto = chiusura.difference(DateTime.now());
        final giorni = resto.inDays;
        final ore = resto.inHours % 24;
        final minuti = resto.inMinutes % 60;
        final countdown = giorni > 0
            ? '$giorni g $ore h'
            : (resto.inHours > 0 ? '$ore h $minuti min' : '$minuti min');
        String due(int n) => n.toString().padLeft(2, '0');
        final l = chiusura.toLocal();
        final urgente = resto.inHours < 6;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: urgente ? Colors.orange.shade50 : Colors.blue.shade50,
          child: Row(
            children: [
              Icon(Icons.schedule,
                  color:
                      urgente ? Colors.orange.shade800 : Colors.blue.shade800,
                  size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Il mercato chiude ${due(l.day)}/${due(l.month)} alle '
                  '${due(l.hour)}:${due(l.minute)} (tra $countdown). '
                  'Dopo la chiusura la rosa resta bloccata per tutta la '
                  'settimana.',
                  style: TextStyle(
                      color: urgente
                          ? Colors.orange.shade900
                          : Colors.blue.shade900,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}