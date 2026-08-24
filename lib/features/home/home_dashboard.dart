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
import '../../core/widgets/status_banner.dart';
import '../bootstrap/app_prefetch.dart';
import '../notifications/widgets/notification_bell.dart';
import '../notifications/widgets/notifications_prompt_banner.dart';
import 'widgets/home_command_area.dart';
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
  const HomeDashboard({super.key, this.marketInfoStream});

  /// Stato del mercato, iniettabile nei test come in `MarketPage`. La Home lo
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
            return const SafeArea(
              child: Center(
                child: CircularProgressIndicator(color: AppColors.brandBlue),
              ),
            );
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
    // Visibile solo dopo aver scelto "Farlo dopo".
    final needsMarket = user.hasSeenOnboarding && !user.rosterCompletato;
    final mancanti = FypRules.totalRosterSize - user.roster.length;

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
              // Si nasconde da sé quando le notifiche sono attive.
              NotificationsPromptBanner(user: user),

              // UN SOLO avviso sulla rosa, non due.
              //
              // Prima ce n'erano due in fila: un «Attenzione, la tua squadra
              // non è completa» e, poco sotto, un secondo riquadro con il
              // bottone per il mercato. Due inviti alla stessa azione si
              // annullano a vicenda e nessuno dei due dice il numero. Ora è un
              // avviso solo, e porta il motivo con la cifra.
              if (needsMarket)
                StatusBanner(
                  key: const ValueKey('home-roster-incomplete'),
                  kind: _mercatoAperto == false
                      ? StatusKind.warning
                      : StatusKind.info,
                  icon: Icons.storefront_rounded,
                  // Con lo stato del mercato ancora ignoto non si afferma
                  // nulla: l'invito a completare la rosa vale comunque, perché
                  // la prima rosa si può creare anche a mercato chiuso.
                  title: switch (_mercatoAperto) {
                    true => 'Mercato aperto',
                    false => 'Ultima possibilità',
                    null => 'Completa la tua rosa',
                  },
                  message: _messaggioRosa(mancanti),
                  actionLabel: 'Vai al mercato',
                  onAction: () => context.go('/market'),
                ),

              HomeCommandArea(
                key: ValueKey('command-$_refreshTick'),
                uid: user.id,
                onOpenMatchday: (gid) => context.go(
                  '/team?giornata=${Uri.encodeQueryComponent(gid)}',
                ),
              ),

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

  /// «Ogni divieto porta il suo motivo, con i numeri» — e l'accordo di numero
  /// vale anche a 1. Con un roster vuoto il conteggio non aggiunge nulla e si
  /// scrive la frase piena.
  String _messaggioRosa(int mancanti) {
    if (mancanti <= 0 || mancanti >= FypRules.totalRosterSize) {
      return 'Devi ancora completare i ${FypRules.totalRosterSize} slot '
          'obbligatori della rosa: senza, non ricevi punti.';
    }
    final atleti = mancanti == 1 ? 'atleta' : 'atleti';
    return 'Ti manca${mancanti == 1 ? '' : 'no'} $mancanti $atleti: la rosa '
        'non è ancora confermabile e non ricevi punti.';
  }
}
