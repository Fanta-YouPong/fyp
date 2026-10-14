import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/models/league_model.dart';
import '../../core/services/leagues_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import 'bloc/create_league_cubit.dart';
import 'widgets/league_visuals.dart';
import '../../core/widgets/avviso_chiudibile.dart';

/// Creazione di una lega privata.
///
/// Il modulo raccoglie nome e modalità e basta: chi crea diventa fondatore E
/// membro nella stessa transazione lato server, quindi qui non c'è nessun
/// passo «aggiungi te stesso» da sbagliare.
///
/// Lo stemma personalizzato non c'è in questa versione: caricarlo dal client
/// richiede un percorso di upload fidato che oggi non esiste (le regole dello
/// Storage non possono verificare l'appartenenza a una lega che, al momento
/// dell'upload, non è ancora stata creata). Fino ad allora lo stemma è
/// generato dalle iniziali — mostrato qui in anteprima, così non sembra
/// un'assenza ma una scelta.
class CreateLeaguePage extends StatefulWidget {
  const CreateLeaguePage({super.key, this.serviceOverride});

  final LeaguesService? serviceOverride;

  @override
  State<CreateLeaguePage> createState() => _CreateLeaguePageState();
}

class _CreateLeaguePageState extends State<CreateLeaguePage> {
  late final CreateLeagueCubit _cubit;
  final _nomeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cubit = CreateLeagueCubit(
      service: widget.serviceOverride ?? LeaguesService(),
    );
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocListener<CreateLeagueCubit, CreateLeagueState>(
        listenWhen: (prima, dopo) =>
            prima.leagueIdCreata != dopo.leagueIdCreata &&
            dopo.leagueIdCreata != null,
        listener: (context, state) {
          // `pushReplacement`: tornando indietro dal dettaglio si finisce
          // nell'elenco, non di nuovo sul modulo di creazione già inviato.
          context.pushReplacement('/leghe/${state.leagueIdCreata}');
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Crea una lega')),
          body: SafeArea(
            child: ContentWidth(
              maxWidth: AppLayout.formMaxWidth,
              child: BlocBuilder<CreateLeagueCubit, CreateLeagueState>(
                builder: (context, state) => _Modulo(
                  state: state,
                  controller: _nomeController,
                  cubit: _cubit,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Modulo extends StatelessWidget {
  const _Modulo({
    required this.state,
    required this.controller,
    required this.cubit,
  });

  final CreateLeagueState state;
  final TextEditingController controller;
  final CreateLeagueCubit cubit;

  @override
  Widget build(BuildContext context) {
    // L'errore sul campo compare solo dopo che l'utente ha scritto qualcosa:
    // aprire il modulo e trovarlo già in rosso è un rimprovero preventivo.
    final erroreNome = state.nome.isEmpty ? null : validaNomeLega(state.nome);

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pagePadding,
        vertical: AppSpacing.lg,
      ),
      children: [
        Center(
          child: LeagueLogo(
            name: state.nome.isEmpty ? '?' : state.nome,
            size: 72,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: controller,
          onChanged: cubit.cambiaNome,
          enabled: !state.inCorso,
          maxLength: LeagueRules.nomeMaxCaratteri,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Nome della lega',
            hintText: 'Es. Amici del ping pong',
            errorText: erroreNome,
            prefixIcon: const Icon(Icons.shield_outlined),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Modalità', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        _OpzioneModalita(
          mode: LeagueMode.points,
          selezionata: state.mode == LeagueMode.points,
          descrizione:
              'Vince chi accumula più punti FantaYouPong. Stesso punteggio '
              'della classifica generale, ristretto ai membri della lega.',
          onTap: state.inCorso
              ? null
              : () => cubit.cambiaModalita(LeagueMode.points),
        ),
        const SizedBox(height: AppSpacing.sm),
        _OpzioneModalita(
          mode: LeagueMode.headToHead,
          selezionata: state.mode == LeagueMode.headToHead,
          descrizione:
              'Sfide uno contro uno: vittoria ${HeadToHeadPoints.win} punti, '
              'pareggio ${HeadToHeadPoints.draw}, sconfitta '
              '${HeadToHeadPoints.loss}. Per iniziare servono almeno '
              '${LeagueRules.minMembriHeadToHead} membri, in numero pari: '
              'fino ad allora la lega resta in formazione.',
          onTap: state.inCorso
              ? null
              : () => cubit.cambiaModalita(LeagueMode.headToHead),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Le leghe sono private: si entra solo con un invito. Puoi far parte '
          'di ${LeagueRules.maxLeaguePerUtente} leghe al massimo, e ogni lega '
          'può arrivare a ${LeagueRules.maxMembri} membri.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (state.errore != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _BannerErrore(messaggio: state.errore!),
        ],
        const SizedBox(height: AppSpacing.xl),
        FilledButton(
          onPressed: state.puoInviare ? cubit.crea : null,
          child: state.inCorso
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Crea lega'),
        ),
      ],
    );
  }
}

class _OpzioneModalita extends StatelessWidget {
  const _OpzioneModalita({
    required this.mode,
    required this.selezionata,
    required this.descrizione,
    required this.onTap,
  });

  final LeagueMode mode;
  final bool selezionata;
  final String descrizione;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selezionata ? AppColors.brandBlueSoft : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selezionata ? AppColors.brandBlue : AppColors.border,
            width: selezionata ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selezionata
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selezionata ? AppColors.brandBlue : AppColors.textDisabled,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LeagueModeChip(mode: mode),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    descrizione,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerErrore extends StatelessWidget {
  const _BannerErrore({required this.messaggio});

  final String messaggio;

  @override
  Widget build(BuildContext context) {
    return AvvisoChiudibile(
      contenuto: messaggio,
      builder: (context, chiudi) => _avviso(context, chiudi),
    );
  }

  Widget _avviso(BuildContext context, VoidCallback chiudi) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              messaggio,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ),
          ChiudiAvvisoButton(color: AppColors.error, onPressed: chiudi),
        ],
      ),
    );
  }
}
