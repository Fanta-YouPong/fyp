import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import '../../core/models/user_model.dart';
import 'last_matchday_page.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  late final AuthService _authService;
  late final Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;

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

            return SingleChildScrollView(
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

                  Row(
                    children: [
                      Expanded(child: _buildInfoCard('Posizione', '12°', Icons.leaderboard_rounded, AppColors.electricBlue, onTap: () => context.go('/leaderboard'))),
                      const SizedBox(width: 16),
                      Expanded(child: _buildInfoCard('Punteggio', '${user.punteggioTotale} PT', Icons.star_rounded, AppColors.metallicGold)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _buildActionCard(context),
                  const SizedBox(height: 24),

                  _buildLastMatchdayCard(context),
                  const SizedBox(height: 24),

                  const Text('I tuoi Top Player', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 12),
                  _buildTopPlayersSlider(),
                  const SizedBox(height: 24),
                ],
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

  Widget _buildActionCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.electricBlue, AppColors.electricBlue.withValues(alpha:0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.electricBlue.withValues(alpha:0.3), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('1ª Giornata', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: const Row(
                  children: [
                    Icon(Icons.timer_rounded, color: Colors.white, size: 16),
                    SizedBox(width: 4),
                    Text('2g 14h 30m', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Scadenza: Sabato, ore 15:00', style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.go('/team'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.electricBlue,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('SCHIERA FORMAZIONE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastMatchdayCard(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Push sul root navigator: pagina a schermo intero sopra la bottom nav.
        Navigator.of(context, rootNavigator: true)
            .push(MaterialPageRoute(builder: (_) => const LastMatchdayPage()));
      },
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
              decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
              child: Icon(Icons.trending_up_rounded, color: Colors.green.shade600, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ultima Giornata', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                  Text('Nessun malus registrato', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                ],
              ),
            ),
            Text('+ 75.5', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: Colors.green.shade600)),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildTopPlayersSlider() {
    final mockPlayers = [
      {'name': 'Mutti L.', 'cat': '1ª Cat', 'score': '8.5'},
      {'name': 'Bobocica', 'cat': '1ª Cat', 'score': '7.0'},
      {'name': 'Puppo A.', 'cat': '2ª Cat', 'score': '6.5'},
    ];

    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: mockPlayers.length,
        itemBuilder: (context, index) {
          final p = mockPlayers[index];
          return Container(
            width: 110,
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.electricBlue.withValues(alpha:0.1),
                  child: const Icon(Icons.person, color: AppColors.electricBlue),
                ),
                const SizedBox(height: 8),
                Text(p['name']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87), overflow: TextOverflow.ellipsis),
                Text(p['cat']!, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.metallicGold.withValues(alpha:0.2), borderRadius: BorderRadius.circular(8)),
                  child: Text('${p['score']} pt', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12)),
                )
              ],
            ),
          );
        },
      ),
    );
  }
}