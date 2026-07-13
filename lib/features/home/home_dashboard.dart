import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import '../../core/models/user_model.dart';
import 'widgets/incomplete_lineup_card.dart';
import 'widgets/next_matchday_card.dart';
import 'widgets/rank_info_card.dart';
import 'widgets/last_matchday_card.dart';
import 'widgets/pagelle_home_section.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  late final AuthService _authService;
  late final Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;

  /// Pull-to-refresh: cambiando questo tick i widget a FutureBuilder
  /// (posizione, pagelle, ultima giornata) rifanno la loro query.
  int _refreshTick = 0;
  bool _refreshing = false;

  Future<void> _onRefresh() async {
    if (_refreshing) return; // niente refresh concorrenti
    _refreshing = true;
    setState(() => _refreshTick++);
    // Il profilo/mercato/calendario sono a stream (già live): si attende un
    // istante che i FutureBuilder ri-creati completino, senza ricreare l'app.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _refreshing = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Stream creato una sola volta (non in build): evita la ri-sottoscrizione
    // continua dello StreamBuilder che azzerava il saluto a ogni rebuild.
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _userProfileStream = _authService.getUserProfile();
      _didInitDeps = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: StreamBuilder<UserModel?>(
          stream: _userProfileStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 56, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text('Impossibile caricare il profilo.\nControlla la connessione e riprova.',
                          textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              );
            }
            final user = snapshot.data;
            if (user == null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Nessun profilo utente trovato.', style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    TextButton(onPressed: () => _authService.signOut(), child: const Text('Esci')),
                  ],
                ),
              );
            }

            // Calcolo visibilità Banner e Card
            final needsMarket = user.hasSeenOnboarding && !user.rosterCompletato;

            return RefreshIndicator(
              color: AppColors.electricBlue,
              onRefresh: _onRefresh,
              child: SingleChildScrollView(
              // Sempre scrollabile: il pull funziona anche con poco contenuto.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // BANNER DI AVVISO (Visibile solo dopo aver cliccato "Farlo Dopo")
                  if (needsMarket) ...[
                    _buildIncompleteMarketBanner(),
                    const SizedBox(height: 16),
                  ],

                  Text('Ciao, ${user.username} 👋', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 4),
                  Text(user.teamName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey.shade600)),
                  const SizedBox(height: 24),

                  // CARD DEDICATA AL MERCATO
                  if (needsMarket) ...[
                    _buildIncompleteMarketCard(context),
                    const SizedBox(height: 24),
                  ],

                  // CTA FORMAZIONE (solo a rosa completa: mutuamente
                  // esclusiva con la card mercato; visibilità interna
                  // pilotata da lineup salvata + finestra di schieramento).
                  if (user.rosterCompletato)
                    IncompleteLineupCard(uid: user.id),

                  Row(
                    children: [
                      Expanded(
                          child: RankInfoCard(
                              key: ValueKey('rank-$_refreshTick'),
                              uid: user.id)),
                      const SizedBox(width: 16),
                      Expanded(child: _buildInfoCard('Punteggio', '${user.punteggioTotale} PT', Icons.star_rounded, AppColors.metallicGold)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  const NextMatchdayCard(),
                  const SizedBox(height: 24),

                  LastMatchdayCard(
                      key: ValueKey('last-$_refreshTick'), uid: user.id),

                  // Accesso alla pagina "Migliori giocatori" (piano v3).
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: GestureDetector(
                      onTap: () => context.push('/top-players'),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                  color: AppColors.electricBlue
                                      .withValues(alpha: 0.08),
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.stars_rounded,
                                  color: AppColors.electricBlue, size: 28),
                            ),
                            const SizedBox(width: 16),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Migliori giocatori',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Colors.black87)),
                                  Text('Voti di giornata, media, più '
                                      'acquistati e schierati',
                                      style: TextStyle(
                                          color: Colors.grey, fontSize: 13)),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded,
                                color: Colors.grey.shade400),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // "I tuoi Top Players": sezione autonoma che si nasconde da
                  // sé (header incluso) senza formazione/voti o nel caso 44.
                  PagelleHomeSection(
                      key: ValueKey('pagelle-$_refreshTick'), uid: user.id),
                ],
              ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildIncompleteMarketBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Attenzione: la tua squadra non è completa. Non riceverai punti finché non finisci il mercato!',
              style: TextStyle(color: Colors.orange.shade900, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncompleteMarketCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.electricBlue.withValues(alpha: 0.3), width: 2),
        boxShadow: [BoxShadow(color: AppColors.electricBlue.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storefront_rounded, color: AppColors.electricBlue),
              SizedBox(width: 8),
              Text('Mercato Aperto', style: TextStyle(color: AppColors.electricBlue, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Devi acquistare ancora dei giocatori per completare i 25 slot obbligatori della tua rosa.',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.go('/market'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.electricBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('VAI AL MERCATO', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, String value, IconData icon, Color iconColor, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.05), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 12),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
            Text(title, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

}