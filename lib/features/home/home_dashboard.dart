import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/layout/responsive.dart';
import '../../core/models/user_model.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/market_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/metric_card.dart';
import '../../core/widgets/status_banner.dart';
import '../bootstrap/app_prefetch.dart';
import '../notifications/widgets/notification_bell.dart';
import '../notifications/widgets/notifications_prompt_banner.dart';
import 'widgets/last_matchday_card.dart';
import 'widgets/next_matchday_card.dart';
import 'widgets/pagelle_home_section.dart';
import 'widgets/rank_info_card.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key, this.marketInfoStream});

  /// Stato del mercato, iniettabile nei test come in [MarketPage]. La Home lo
  /// legge perché il suo invito a completare la rosa NON può dichiarare il
  /// mercato aperto senza averlo verificato.
  final Stream<MarketInfo>? marketInfoStream;

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  late final AuthService _authService;

  /// Non `final`: in caso di errore lo stream va ricreato, altrimenti la
  /// schermata resta bloccata sull'errore fino al riavvio dell'app.
  late Stream<UserModel?> _userProfileStream;
  bool _didInitDeps = false;

  /// Profilo letto durante il loader di avvio: copre l'attesa della prima
  /// emissione dello stream, così la Home nasce popolata invece di mostrare
  /// uno spinner a tutta pagina subito dopo il loader.
  UserModel? _prefetchedProfile;

  /// Tri-stato come in [MarketPage]: `null` = non ancora saputo. Collassarlo a
  /// un booleano farebbe dichiarare uno stato del mercato prima di conoscerlo.
  bool? _mercatoAperto;
  StreamSubscription<MarketInfo>? _marketSub;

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

  /// Ri-sottoscrive il profilo dopo un errore di rete.
  void _retryProfilo() {
    setState(() => _userProfileStream = _authService.getUserProfile());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prefetchedProfile ??= PrefetchScope.maybeOf(context)?.profile;
    // Stream creato una sola volta (non in build): evita la ri-sottoscrizione
    // continua dello StreamBuilder che azzerava il saluto a ogni rebuild.
    if (!_didInitDeps) {
      _authService = AuthServiceScope.of(context);
      _userProfileStream = _authService.getUserProfile();
      _marketSub = (widget.marketInfoStream ?? MarketService().marketInfoStream)
          .listen((info) {
            if (mounted && info.aperto != _mercatoAperto) {
              setState(() => _mercatoAperto = info.aperto);
            }
          });
      _didInitDeps = true;
    }
  }

  @override
  void dispose() {
    _marketSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<UserModel?>(
          stream: _userProfileStream,
          builder: (context, snapshot) {
            // In attesa della prima emissione vale il profilo precaricato dal
            // loader. Non usiamo `initialData` perché viene ignorato quando il
            // prefetch si conclude dopo la prima build di questo StreamBuilder.
            final waiting = snapshot.connectionState == ConnectionState.waiting;
            if (waiting && _prefetchedProfile == null) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.brandBlue),
              );
            }
            if (snapshot.hasError) {
              return ErrorState(
                message:
                    'Impossibile caricare il profilo. Controlla la '
                    'connessione e riprova.',
                onRetry: _retryProfilo,
              );
            }
            final user = waiting ? _prefetchedProfile : snapshot.data;
            if (user == null) {
              return EmptyState(
                icon: Icons.person_off_rounded,
                title: 'Nessun profilo utente trovato.',
                action: TextButton(
                  onPressed: () => _authService.signOut(),
                  child: const Text('Esci'),
                ),
              );
            }

            // Calcolo visibilità Banner e Card
            final needsMarket =
                user.hasSeenOnboarding && !user.rosterCompletato;

            return RefreshIndicator(
              onRefresh: _onRefresh,
              child: SingleChildScrollView(
                // Sempre scrollabile: il pull funziona anche con poco
                // contenuto.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.pagePadding,
                  vertical: AppSpacing.lg,
                ),
                child: ContentWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Visibile solo dopo aver scelto "Farlo dopo".
                      if (needsMarket) ...[
                        const StatusBanner(
                          kind: StatusKind.warning,
                          title: 'Attenzione',
                          message:
                              'La tua squadra non è completa. Non '
                              'riceverai punti finché non finisci il mercato!',
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // Sotto l'avviso sulla rosa incompleta, che è più
                      // urgente: due inviti in cima si annullano a vicenda.
                      // Si nasconde da solo quando le notifiche sono attive.
                      NotificationsPromptBanner(user: user),

                      // La Home non ha AppBar: la campanella vive qui, accanto
                      // al saluto, allineata in alto (il nome può andare a capo).
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ciao, ${user.username}',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  user.teamName,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const NotificationBell(),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      if (needsMarket) ...[
                        StatusBanner(
                          // Il titolo dichiarava SEMPRE "Mercato Aperto", anche
                          // a mercato chiuso: la Home contraddiceva la pagina
                          // Mercato, che nello stesso momento diceva "Il
                          // mercato è chiuso". Con lo stato ancora ignoto non
                          // si afferma nulla: l'invito a completare la rosa
                          // vale comunque, perché la prima rosa si può creare
                          // anche a mercato chiuso.
                          kind: _mercatoAperto == false
                              ? StatusKind.warning
                              : StatusKind.info,
                          icon: Icons.storefront_rounded,
                          title: switch (_mercatoAperto) {
                            true => 'Mercato aperto',
                            false => 'Ultima possibilità',
                            null => 'Completa la tua rosa',
                          },
                          message: _mercatoAperto == false
                              ? 'Il mercato è chiuso ma non hai ancora '
                                    'completato la squadra. Puoi crearla ora.'
                              : 'Devi acquistare ancora dei giocatori per '
                                    'completare i 25 slot obbligatori della '
                                    'tua rosa.',
                          action: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => context.go('/market'),
                              child: const Text('Vai al mercato'),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],

                      Row(
                        children: [
                          Expanded(
                            child: RankInfoCard(
                              key: ValueKey('rank-$_refreshTick'),
                              uid: user.id,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            child: MetricCard(
                              icon: Icons.star_rounded,
                              iconColor: AppColors.gold,
                              value: formattaPunti(user.punteggioTotale),
                              unit: 'PT',
                              label: 'Punteggio',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      const NextMatchdayCard(),
                      const SizedBox(height: AppSpacing.xl),

                      LastMatchdayCard(
                        key: ValueKey('last-$_refreshTick'),
                        uid: user.id,
                      ),

                      // Accesso alla pagina "Migliori giocatori" (piano v3).
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                        child: _NavRow(
                          icon: Icons.stars_rounded,
                          title: 'Migliori giocatori',
                          subtitle:
                              'Voti di giornata, media, più acquistati '
                              'e schierati',
                          onTap: () => context.push('/top-players'),
                        ),
                      ),

                      // "I tuoi Top Players": sezione autonoma che si nasconde
                      // da sé (header incluso) senza formazione/voti o nel
                      // caso 44.
                      PagelleHomeSection(
                        key: ValueKey('pagelle-$_refreshTick'),
                        uid: user.id,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Riga di navigazione verso una pagina secondaria: icona in pastiglia,
/// titolo, sottotitolo e chevron. `InkWell` e non `GestureDetector`, così il
/// tocco ha un riscontro visivo ed è raggiungibile da tastiera.
class _NavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.brandBlueSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.brandBlue, size: 24),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textDisabled,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
