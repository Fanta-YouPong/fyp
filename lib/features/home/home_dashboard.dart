import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/fyp_rules.dart';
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
import '../../core/widgets/nav_row_card.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/player_avatar_circle.dart';
import '../bootstrap/app_prefetch.dart';
import '../notifications/widgets/notification_bell.dart';
import '../notifications/widgets/notifications_prompt_banner.dart';
import 'widgets/home_command_area.dart';
import 'widgets/home_reminder.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/pagelle_home_section.dart';
import 'widgets/rank_info_card.dart';

/// Home — «Oggi».
///
/// La composizione è quella del design approvato: **testata fissa** (avatar,
/// titolo, squadra, campanella), poi il corpo scorrevole con **una sola
/// superficie di comando**, gli avvisi contestuali, la coppia di metriche e le
/// destinazioni.
///
/// Prima la pagina si apriva con un saluto («Ciao, Gabriele») e il nome della
/// squadra sotto, dentro il corpo scorrevole: la prima riga della Home era una
/// cortesia, spariva appena si scorreva, e portava con sé l'unico punto in cui
/// il nome della squadra era scritto. Ora la testata è fissa e dice dove sei
/// («Oggi») e chi sei (la squadra); il nome della persona vive nel Profilo, che
/// è la schermata che parla di lei.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key, this.marketInfoStream, this.lineupStream});

  /// Stato del mercato, iniettabile nei test come in `MarketPage`. La Home lo
  /// legge perché il suo invito a completare la rosa NON può dichiarare il
  /// mercato aperto senza averlo verificato.
  final Stream<MarketInfo>? marketInfoStream;

  /// Formazione salvata, iniettabile nei test come gli altri stream: il
  /// promemoria d'azione la legge per sapere se resta qualcosa da schierare.
  final Stream<FormazioneSalvata?>? lineupStream;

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

  /// Tri-stato come in `MarketPage`: `null` = non ancora saputo. Collassarlo a
  /// un booleano farebbe dichiarare uno stato del mercato prima di conoscerlo.
  bool? _mercatoAperto;
  StreamSubscription<MarketInfo>? _marketSub;

  /// Pull-to-refresh: cambiando questo tick i widget a FutureBuilder
  /// (posizione, pagelle, verdetto) rifanno la loro query.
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
      body: StreamBuilder<UserModel?>(
        stream: _userProfileStream,
        builder: (context, snapshot) {
          // In attesa della prima emissione vale il profilo precaricato dal
          // loader. Non usiamo `initialData` perché viene ignorato quando il
          // prefetch si conclude dopo la prima build di questo StreamBuilder.
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          if (waiting && _prefetchedProfile == null) {
            return const HomeSkeleton();
          }
          if (snapshot.hasError) {
            return SafeArea(
              child: ErrorState(
                message:
                    'Impossibile caricare il profilo. Controlla la '
                    'connessione e riprova.',
                onRetry: _retryProfilo,
              ),
            );
          }
          final user = waiting ? _prefetchedProfile : snapshot.data;
          if (user == null) {
            return SafeArea(
              child: EmptyState(
                icon: Icons.person_off_rounded,
                title: 'Nessun profilo utente trovato.',
                action: TextButton(
                  onPressed: () => _authService.signOut(),
                  child: const Text('Esci'),
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _testata(context, user),
              Expanded(child: _corpo(context, user)),
            ],
          );
        },
      ),
    );
  }

  /// Testata FISSA: è una delle tre fasce che non scorrono (barra di stato,
  /// testata, barra d'azione). L'avatar è il varco verso il Profilo — nel
  /// design è l'unico ingresso dalla Home.
  Widget _testata(BuildContext context, UserModel user) {
    return PageHeader(
      gap: 14,
      padding: const EdgeInsets.fromLTRB(AppLayout.pagePadding, 6, 6, 14),
      leading: Semantics(
        button: true,
        label: 'Profilo',
        child: InkWell(
          key: const ValueKey('home-profile-avatar'),
          // `push`, non `go`: il Profilo è uscito dalla barra in fondo ed è
          // ora una rotta FUORI dalla shell. Con `go` la shell si smonterebbe
          // — e con lei la barra, il `PopScope` e il dialogo d'uscita — e non
          // ci sarebbe modo di tornare indietro se non col back di sistema.
          onTap: () => context.push('/profile'),
          customBorder: const CircleBorder(),
          child: PlayerAvatarCircle(
            avatarUrl: user.profileImageUrl ?? '',
            name: user.teamName.isEmpty ? user.username : user.teamName,
            radius: 26,
          ),
        ),
      ),
      title: 'Oggi',
      subtitle: user.teamName.isEmpty ? user.username : user.teamName,
      prominentSubtitle: true,
      // La campanella è un'icona di testata, non un link: nel design è
      // nell'inchiostro del testo. Il blu d'azione la faceva leggere come
      // l'elemento più importante della barra.
      trailing: const NotificationBell(color: AppColors.textPrimary),
    );
  }

  Widget _corpo(BuildContext context, UserModel user) {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: SingleChildScrollView(
        // Sempre scrollabile: il pull funziona anche con poco contenuto.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppLayout.pagePadding,
          AppSpacing.lg,
          AppLayout.pagePadding,
          AppSpacing.xl,
        ),
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              // UN SOLO promemoria d'azione, e sopra ogni altra cosa.
              //
              // Prima ce n'erano due che non si conoscevano: l'avviso sulla
              // rosa, scritto qui in linea, e la CTA sulla formazione — che
              // esisteva come widget ma non era montata da nessuna parte. Le
              // loro condizioni erano disgiunte, quindi potevano comparire
              // insieme: e siccome la formazione non è raggiungibile senza
              // rosa, il secondo invito portava su /team perché una schermata
              // dicesse di tornare al Mercato. Ora a decidere è una funzione
              // pura, e ne esce uno solo.
              // L'invito a completare la rosa, quando serve, È la superficie
              // di comando: la prossima giornata scende a striscia sotto di
              // lui (audit UI del 15/10/2026, intervento 4).
              HomeReminder(
                onboardingVisto: user.hasSeenOnboarding,
                rosaCompletata: user.rosterCompletato,
                acquistati: user.roster.length,
                // Il residuo lo scrive il server; a rosa vuota è il budget.
                crediti:
                    user.budgetResiduo ??
                    (user.roster.isEmpty ? FypRules.maxBudget : null),
                mercatoAperto: _mercatoAperto,
              ),

              HomeCommandArea(
                key: ValueKey('command-$_refreshTick'),
                uid: user.id,
                rosaCompleta: user.rosterCompletato,
                comandoOccupato: HomeReminder.mostraRosa(
                  onboardingVisto: user.hasSeenOnboarding,
                  rosaCompletata: user.rosterCompletato,
                ),
                lineupStream: widget.lineupStream,
                onOpenMatchday: (gid) => context.go(
                  '/team?giornata=${Uri.encodeQueryComponent(gid)}',
                ),
              ),

              // Sotto il promemoria d'azione, non sopra: non blocca nulla nel
              // gioco, non costa punti, e la sua chiusura è già ricordata sul
              // dispositivo. Stava per primo, cioè davanti alla sola cosa che
              // costa punti. Si nasconde da sé quando le notifiche sono attive.
              NotificationsPromptBanner(user: user),

              Row(
                spacing: AppSpacing.md,
                children: [
                  Expanded(
                    child: RankInfoCard(
                      key: ValueKey('rank-$_refreshTick'),
                      uid: user.id,
                    ),
                  ),
                  Expanded(
                    child: MetricCard(
                      value: formattaPunti(user.punteggioTotale),
                      unit: 'PT',
                      label: 'Totale',
                      sub: 'da inizio stagione',
                    ),
                  ),
                ],
              ),

              NavRowCard(
                icon: Icons.stars_rounded,
                title: 'Migliori giocatori',
                subtitle: 'Voti di giornata, media, più acquistati e schierati',
                onTap: () => context.push('/top-players'),
              ),

              // "I tuoi Top Players": sezione autonoma che si nasconde da sé
              // (header incluso) senza formazione/voti o nel caso 44.
              PagelleHomeSection(
                key: ValueKey('pagelle-$_refreshTick'),
                uid: user.id,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
