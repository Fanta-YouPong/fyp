import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/auth_service.dart';
import '../../core/router/auth_notifier.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _isLoading = false;

  Future<void> _completeOnboarding(bool goToMarket) async {
    setState(() => _isLoading = true);

    // Cattura PRIMA del gap async (CLAUDE.md: MAI BuildContext attraverso gap async).
    // GoRouter è di proprietà di _FantaYouPongAppState → vive per tutta la sessione,
    // indipendente dal ciclo di vita di questo widget.
    final auth   = AuthScope.of(context);
    final router = GoRouter.of(context);
    final uid    = AuthServiceScope.of(context).currentUser?.uid;

    try {
      if (uid != null) {
        // set(merge:true): scrive il flag sia se il documento esiste sia se manca.
        // update() invece fallirebbe con 'not-found' su un doc utente assente.
        await FirebaseFirestore.instance.collection('users').doc(uid).set(
          {'hasSeenOnboarding': true},
          SetOptions(merge: true),
        );
      }

      // Aggiorna il notifier (sincrono): needsOnboarding = false da subito.
      // Il redirect valuta la nuova destinazione vedendo già _hasSeenOnboarding = true
      // → nessun loop verso /onboarding.
      auth.markOnboardingSeen();
      router.go(goToMarket ? '/market' : '/home');
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore di salvataggio: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.electricBlue,
      body: SafeArea(
        // Il LayoutBuilder legge l'altezza reale dello schermo
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(), // Evita l'effetto rimbalzo eccessivo
              child: ConstrainedBox(
                // Forza la colonna ad essere ALMENO alta quanto lo schermo
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight( // Permette agli Spacer di funzionare dentro il SingleChildScrollView
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        // Padding generale leggermente ridotto per recuperare spazio
                        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Spacer(flex: 2),

                            Image.asset(
                              'assets/logo.png',
                              height: 70, // Ridotto da 80 a 70
                              errorBuilder: (context, error, stackTrace) => const Icon(
                                Icons.sports_tennis_rounded,
                                size: 70,
                                color: Colors.white,
                              ),
                            ),

                            const Spacer(flex: 1), // Sostituito SizedBox fisso con Spacer
                            
                            const Text(
                              'Benvenuto in\nFanta YouPong!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 30, // Ridotto da 32
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Il tuo club è stato fondato con successo. Prima di poter schierare la formazione, devi costruire la tua rosa.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 15),
                            ),

                            const Spacer(flex: 2),

                            // Regole Box (Padding interni ottimizzati)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                children: [
                                  _buildRule(Icons.monetization_on_rounded, 'Hai 350 Crediti', 'Gestisci il budget.'),
                                  const SizedBox(height: 12),
                                  _buildRule(Icons.groups_rounded, 'Acquista 25 Giocatori', 'Rispetta i limiti.'),
                                  const SizedBox(height: 12),
                                  _buildRule(Icons.calendar_month_rounded, 'Schiera 11 Titolari', 'Ogni giornata.'),
                                ],
                              ),
                            ),

                            const Spacer(flex: 3),

                            // Pulsanti
                            if (_isLoading)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24.0),
                                child: Center(child: CircularProgressIndicator(color: Colors.white)),
                              )
                            else ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16.0),
                                child: ElevatedButton(
                                  onPressed: () => _completeOnboarding(true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.metallicGold,
                                    foregroundColor: Colors.black87,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('INIZIA MERCATO', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _completeOnboarding(false),
                                child: const Text('Fallo dopo', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRule(IconData icon, String title, String desc) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: Icon(icon, color: AppColors.electricBlue),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
              Text(desc, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}