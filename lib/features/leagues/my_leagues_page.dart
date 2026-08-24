import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/league_model.dart';
import '../../core/services/invite_link.dart';
import '../../core/services/leagues_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/profile_avatar_button.dart';
import '../../core/widgets/dashed_border.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeletons.dart';
import 'bloc/my_leagues_cubit.dart';
import 'widgets/league_visuals.dart';

/// Elenco delle leghe private dell'utente.
///
/// Le leghe sono PRIVATE E SU INVITO: non c'è ricerca, non c'è un catalogo, e
/// questa pagina è l'unico posto da cui si vedono. Chi non è stato invitato
/// non sa nemmeno che una lega esista, ed è voluto.
class MyLeaguesPage extends StatefulWidget {
  const MyLeaguesPage({super.key, this.serviceOverride, this.uidOverride});

  /// Iniezione per i test widget (nessun Firebase in prova).
  final LeaguesService? serviceOverride;
  final String? uidOverride;

  @override
  State<MyLeaguesPage> createState() => _MyLeaguesPageState();
}

class _MyLeaguesPageState extends State<MyLeaguesPage> {
  late final MyLeaguesCubit _cubit;

  @override
  void initState() {
    super.initState();
    final uid =
        widget.uidOverride ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    _cubit = MyLeaguesCubit(
      service: widget.serviceOverride ?? LeaguesService(),
      uid: uid,
    )..avvia();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leghe private'),
          // Varco verso il Profilo, che ha lasciato la barra in fondo.
          actions: const [ProfileAvatarButton(), SizedBox(width: 4)],
        ),
        body: SafeArea(
          child: ContentWidth(
            child: BlocBuilder<MyLeaguesCubit, MyLeaguesState>(
              builder: (context, state) => switch (state) {
                MyLeaguesLoading() => const _ScheletroLeghe(),
                MyLeaguesError(:final message) => ErrorState(
                  message: message,
                  onRetry: _cubit.avvia,
                ),
                MyLeaguesReady(vuoto: true) => _StatoVuoto(
                  onCrea: () => context.push('/leghe/nuova'),
                ),
                MyLeaguesReady() => _Elenco(state: state),
              },
            ),
          ),
        ),
        floatingActionButton: BlocBuilder<MyLeaguesCubit, MyLeaguesState>(
          builder: (context, state) {
            // Il pulsante compare solo a elenco non vuoto: nello stato
            // vuoto la chiamata all'azione è già al centro dello schermo, e
            // due inviti a fare la stessa cosa sono uno di troppo.
            if (state is! MyLeaguesReady || state.vuoto) {
              return const SizedBox.shrink();
            }
            if (state.limiteRaggiunto) return const SizedBox.shrink();
            return FloatingActionButton.extended(
              onPressed: () => context.push('/leghe/nuova'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crea lega'),
            );
          },
        ),
      ),
    );
  }
}

class _ScheletroLeghe extends StatelessWidget {
  const _ScheletroLeghe();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pagePadding,
        vertical: AppSpacing.lg,
      ),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, _) => const SkeletonBox(height: 84),
    );
  }
}

class _StatoVuoto extends StatelessWidget {
  const _StatoVuoto({required this.onCrea});

  final VoidCallback onCrea;

  @override
  Widget build(BuildContext context) {
    // Lo stato vuoto dice ENTRAMBE le vie d'ingresso, perché sono due e non
    // una: si crea una lega, oppure ci si fa invitare. Chi aspetta un invito
    // non ha niente da toccare qui, e non doverlo scoprire per tentativi è
    // metà del lavoro di questa schermata.
    // Il campo del codice sta ANCHE qui, non solo in fondo all'elenco. Prima
    // era costruito dentro `_Elenco`: chi era appena stato invitato — che ha
    // per definizione zero leghe — cadeva in questo stato vuoto e non trovava
    // da nessuna parte il modo di usare l'invito appena ricevuto.
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        AppSpacing.xxl,
      ),
      children: [
        EmptyState(
          icon: Icons.shield_outlined,
          title: 'Nessuna lega privata',
          message:
              'Sfida i tuoi amici e scopri chi ne capisce davvero di ping pong.\n'
              'Crea la tua lega, oppure entra con il codice di un invito.',
          action: FilledButton.icon(
            onPressed: onCrea,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Crea lega'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const EntraConCodice(),
      ],
    );
  }
}

class _Elenco extends StatelessWidget {
  const _Elenco({required this.state});

  final MyLeaguesReady state;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.lg,
        AppLayout.pagePadding,
        // Spazio in fondo per il pulsante flottante: senza, copre l'ultima riga.
        AppSpacing.xxl * 2.5,
      ),
      // +2: la riga del limite e il campo per entrare con un codice.
      itemCount: state.leghe.length + 2,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, i) {
        if (i == state.leghe.length) return _RigaLimite(state: state);
        if (i == state.leghe.length + 1) return const EntraConCodice();
        final lega = state.leghe[i];
        return _CardLega(
          lega: lega,
          onTap: () => context.push('/leghe/${lega.leagueId}'),
        );
      },
    );
  }
}

/// Riga di coda che dichiara il limite personale.
///
/// Non è decorazione: il limite di cinque leghe è la ragione per cui, un
/// giorno, un invito verrà rifiutato. Dirlo qui — dove l'utente vede quante
/// ne ha — evita che lo scopra sulla pagina di conferma di un invito, dove
/// non può farci niente.
class _RigaLimite extends StatelessWidget {
  const _RigaLimite({required this.state});

  final MyLeaguesReady state;

  @override
  Widget build(BuildContext context) {
    final testo = state.limiteRaggiunto
        ? 'Hai raggiunto il massimo di ${LeagueRules.maxLeaguePerUtente} leghe. '
              'Per entrarne in una nuova devi prima uscire da una.'
        : '${state.leghe.length} di ${LeagueRules.maxLeaguePerUtente} leghe usate.';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Text(
        testo,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: state.limiteRaggiunto
              ? AppColors.warning
              : AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// Come si entra in una lega: **il codice d'invito**.
///
/// Sta in fondo all'elenco e dentro lo stato vuoto, col contorno tratteggiato
/// — la forma che il sistema riserva a «qui manca qualcosa»: qui manca una
/// lega, e questo è il modo di trovarla.
///
/// **Perché un codice e non un link.** Un link d'invito porta con sé un
/// dominio, e un dominio è un pezzo d'infrastruttura che l'invito non dovrebbe
/// richiedere: se non è associato all'app si apre il browser, se cambia gli
/// inviti vecchi muoiono, e comunque compare dentro l'app un indirizzo che con
/// le leghe non c'entra. Un codice si legge ad alta voce, si scrive in un
/// messaggio, si detta al telefono, e non dipende da niente.
///
/// Il campo accetta **anche un indirizzo incollato per intero**: chi riceve un
/// messaggio inoltrato incolla tutto, e rispondergli «codice non valido»
/// mentre il codice è lì dentro sarebbe esatto e inutile.
class EntraConCodice extends StatefulWidget {
  const EntraConCodice({super.key});

  @override
  State<EntraConCodice> createState() => _EntraConCodiceState();
}

class _EntraConCodiceState extends State<EntraConCodice> {
  final _controller = TextEditingController();
  String? _errore;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _entra() {
    final codice = codiceDaTestoIncollato(_controller.text);
    if (codice == null) {
      setState(() {
        _errore = _controller.text.trim().isEmpty
            ? 'Scrivi il codice che hai ricevuto.'
            : 'Questo non sembra un codice d\'invito.';
      });
      return;
    }
    setState(() => _errore = null);
    // La validità la stabilisce il server: qui si è solo evitato un viaggio
    // di rete per qualcosa che non ha nemmeno la forma di un codice. La
    // pagina di conferma interroga `resolveLeagueInvite` e racconta l'esito.
    context.push(leagueInviteLocation(codice));
  }

  @override
  Widget build(BuildContext context) {
    final testo = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: DashedBorder(
        child: Padding(
          padding: const EdgeInsets.all(AppLayout.pagePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceDim,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  Icons.key_outlined,
                  size: 24,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Hai un codice d\'invito?', style: testo.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Scrivilo qui sotto per entrare nella lega.',
                style: testo.bodyLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _controller,
                // Il codice è opaco e distingue maiuscole e minuscole: nessuna
                // correzione automatica, nessuna maiuscola d'inizio frase.
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _entra(),
                onChanged: (_) {
                  if (_errore != null) setState(() => _errore = null);
                },
                decoration: InputDecoration(
                  labelText: 'Codice d\'invito',
                  hintText: 'Incolla o scrivi il codice',
                  errorText: _errore,
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _entra,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Entra nella lega'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardLega extends StatelessWidget {
  const _CardLega({required this.lega, required this.onTap});

  final LeagueMembershipSummary lega;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              LeagueLogo(name: lega.name, logoUrl: lega.logoUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lega.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // Il nome della lega e' il TITOLO della riga: era in
                      // `titleSmall` (14/700), un gradino sotto ogni altro
                      // titolo di card dell'app.
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        LeagueModeChip(mode: lega.mode),
                        LeagueMembersChip(memberCount: lega.memberCount),
                        LeagueStatusChip(status: lega.status),
                        if (lega.role.puoAmministrare)
                          _RuoloChip(role: lega.role),
                      ],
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

class _RuoloChip extends StatelessWidget {
  const _RuoloChip({required this.role});

  final LeagueRole role;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.podiumGoldSoft,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        role.etichetta.toUpperCase(),
        // Inchiostro del PODIO, non la tinta di CATEGORIA: `gold` e' il token
        // della 1ª categoria atleta e qui significava un'altra cosa.
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: AppColors.podiumGold),
      ),
    );
  }
}
