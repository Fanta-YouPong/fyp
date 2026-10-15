import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/fyp_rules.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/player_row_card.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/vote_badge.dart';
import 'models/roster_filter.dart';
import 'widgets/stato_vuoto_scorrevole.dart';
import '../../core/widgets/player_detail_sheet.dart';

class TeamRosterSection extends StatefulWidget {
  const TeamRosterSection({
    super.key,
    required this.players,
    this.header,
    this.vuota,
    this.onPlayerTap,
    this.now = DateTime.now,
  });

  final List<PlayerModel> players;

  /// Al posto di testata, ricerca e filtri quando la rosa non ha NESSUN
  /// atleta: senza atleti non c'e' niente da filtrare, e lo stato vuoto
  /// della ricerca («Nessun atleta con questi filtri») diceva il falso a chi
  /// non ne aveva toccato nessuno (audit UI del 15/10/2026, intervento 3).
  final Widget? vuota;

  /// Blocco sopra ricerca e filtri (nella pagina Squadra, la scadenza della
  /// giornata). Scorre via con loro.
  final Widget? header;
  final ValueChanged<PlayerModel>? onPlayerTap;
  final DateTime Function() now;

  @override
  State<TeamRosterSection> createState() => _TeamRosterSectionState();
}

class _TeamRosterSectionState extends State<TeamRosterSection> {
  String _query = '';
  int? _category;
  String? _gender;

  RosterFilter get _filter =>
      RosterFilter(query: _query, category: _category, gender: _gender);

  void _azzera() => setState(() {
    _query = '';
    _category = null;
    _gender = null;
  });

  @override
  Widget build(BuildContext context) {
    if (widget.players.isEmpty && widget.vuota != null) return widget.vuota!;
    final players = filterRoster(widget.players, _filter);
    // Testata e filtri scorrono via con l'elenco (fyp#138): fissi sopra un
    // `Expanded`, col testo grande lasciavano all'elenco altezza zero.
    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        if (widget.header case final header?) SliverToBoxAdapter(child: header),
        SliverToBoxAdapter(
          child: _RosterFilters(
            query: _query,
            queryChanged: (value) => setState(() => _query = value),
            category: _category,
            // Toggle: ritoccare la categoria attiva la deseleziona. Fa a meno
            // della chip "Tutte", che ripeteva lo stato di default gia' leggibile
            // dall'assenza di selezione.
            categoryChanged: (value) =>
                setState(() => _category = _category == value ? null : value),
            gender: _gender,
            genderChanged: (value) =>
                setState(() => _gender = _gender == value ? null : value),
            onReset: _azzera,
          ),
        ),
      ],
      body: players.isEmpty
          // Stato vuoto CONDIVISO, e mai un vicolo cieco: il passo
          // successivo — togliere i filtri — sta dentro lo stato stesso.
          // Scorrevole anch'esso: al 200% non sta nell'altezza dello schermo.
          ? StatoVuotoScorrevole(
              primary: true,
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Nessun atleta con questi filtri.',
                message: 'Prova ad allargare la ricerca.',
                action: OutlinedButton(
                  onPressed: _azzera,
                  child: const Text('Azzera i filtri'),
                ),
              ),
            )
          : _category == null
          ? _GroupedRoster(players: players, onPlayerTap: widget.onPlayerTap)
          : _CategoryRoster(
              players: players,
              now: widget.now(),
              onPlayerTap: widget.onPlayerTap,
            ),
    );
  }
}

class _RosterFilters extends StatelessWidget {
  const _RosterFilters({
    required this.query,
    required this.queryChanged,
    required this.category,
    required this.categoryChanged,
    required this.gender,
    required this.genderChanged,
    required this.onReset,
  });

  final String query;
  final ValueChanged<String> queryChanged;
  final int? category;
  final ValueChanged<int> categoryChanged;
  final String? gender;
  final ValueChanged<String> genderChanged;
  final VoidCallback onReset;

  bool get _hasFilters =>
      query.trim().isNotEmpty || category != null || gender != null;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          key: const Key('roster-filters'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('roster-name-filter'),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r"[A-Za-zÀ-ÖØ-öø-ÿ'’ \-]"),
                ),
              ],
              onChanged: queryChanged,
              textInputAction: TextInputAction.search,
              // La ricerca filtra già a ogni carattere: "Cerca" non ha altro
              // da fare che togliersi di mezzo e mostrare i risultati.
              onSubmitted: (_) => chiudiTastiera(),
              decoration: const InputDecoration(
                hintText: 'Cerca per nome completo',
                prefixIcon: Icon(Icons.search_rounded),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Categoria e genere in un'unica riga scorrevole invece di due
            // righe impilate: meno ingombro verticale, piu' spazio ai
            // giocatori. Un separatore verticale sottile tiene i due gruppi
            // distinti senza le etichette "Tutte"/"Tutti".
            SingleChildScrollView(
              key: const Key('roster-category-filter'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var value = 1; value <= 4; value++) ...[
                    if (value > 1) const SizedBox(width: 6),
                    AppFilterChip(
                      key: Key('roster-category-$value'),
                      label: '$valueª',
                      selected: category == value,
                      onTap: () => categoryChanged(value),
                      accent: AppColors.categoria(value),
                      accentSoft: AppColors.categoriaSoft(value),
                    ),
                  ],
                  Container(
                    key: const Key('roster-gender-filter'),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 1,
                    height: 24,
                    color: AppColors.border,
                  ),
                  AppFilterChip(
                    key: const Key('roster-gender-m'),
                    label: 'M',
                    selected: gender == 'M',
                    onTap: () => genderChanged('M'),
                    accent: AppColors.genderM,
                    accentSoft: AppColors.brandBlueSoft,
                  ),
                  const SizedBox(width: 6),
                  AppFilterChip(
                    key: const Key('roster-gender-f'),
                    label: 'F',
                    selected: gender == 'F',
                    onTap: () => genderChanged('F'),
                    accent: AppColors.genderF,
                    accentSoft: AppColors.errorSoft,
                  ),
                ],
              ),
            ),
            // "Azzera" appare solo quando c'e' qualcosa da azzerare: a filtri
            // spenti sarebbe un pulsante inerte che aggiunge rumore.
            if (_hasFilters)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const Key('roster-filters-reset'),
                  onPressed: onReset,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Azzera filtri'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 36),
                    // Alto 36 alla vista, ma l'area di tocco resta quella predefinita di
                    // 48 dp: `shrinkWrap` la riduceva a 36 (#33).
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupedRoster extends StatelessWidget {
  const _GroupedRoster({required this.players, this.onPlayerTap});

  final List<PlayerModel> players;
  final ValueChanged<PlayerModel>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    final categories =
        players.map((player) => player.categoria).toSet().toList()..sort();
    return ListView(
      // Controller interno del `NestedScrollView`.
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.sm,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      children: [
        for (final category in categories) ...[
          // Intestazione di sezione condivisa: la quota di categoria e' una
          // regola di gioco e va scritta, non lasciata contare.
          SectionHeader(
            title: '$categoryª categoria',
            count:
                '${players.where((p) => p.categoria == category).length}'
                ' / ${FypRules.rosterCategoryLimits[category] ?? 0}',
            complete:
                players.where((p) => p.categoria == category).length ==
                FypRules.rosterCategoryLimits[category],
          ),
          for (final player in players.where(
            (player) => player.categoria == category,
          ))
            _RosterCard(
              player: player,
              detailed: false,
              onTap: onPlayerTap == null ? null : () => onPlayerTap!(player),
            ),
        ],
      ],
    );
  }
}

class _CategoryRoster extends StatelessWidget {
  const _CategoryRoster({
    required this.players,
    required this.now,
    this.onPlayerTap,
  });

  final List<PlayerModel> players;
  final DateTime now;
  final ValueChanged<PlayerModel>? onPlayerTap;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      primary: true,
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pagePadding,
        AppSpacing.md,
        AppLayout.pagePadding,
        AppSpacing.xl,
      ),
      itemCount: players.length,
      itemBuilder: (context, index) {
        final player = players[index];
        // Un'eta' non plausibile (data mancante o futura) NON si annuncia
        // come «Non disponibile» dentro la riga di contesto: in una riga fitta
        // sarebbe l'unica parola lunga, e direbbe che manca un dato che
        // l'utente non puo' comunque fornire. Semplicemente non compare.
        final eta = isPlausiblePlayerBirthDate(player.dataNascita, now)
            ? playerAgeLabel(player.dataNascita, now)
            : null;
        return _RosterCard(
          player: player,
          detailed: true,
          ageLabel: eta,
          onTap: onPlayerTap == null ? null : () => onPlayerTap!(player),
        );
      },
    );
  }
}

class _RosterCard extends StatelessWidget {
  const _RosterCard({
    required this.player,
    required this.detailed,
    this.ageLabel,
    this.onTap,
  });

  final PlayerModel player;
  final bool detailed;
  final String? ageLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // RIGA ATLETA del design system, non una Card generica: dorso di
    // categoria, avatar con le iniziali tinte, media nella pastiglia del voto.
    // Era una `Card` con un avatar che mostrava la stessa icona di persona per
    // tutti e la media scritta `7.5` col punto decimale.
    final meta = <String>[
      '${player.categoria}ª',
      player.sesso,
      '${player.prezzo} CR',
      if (detailed) 'rank ${player.rank}',
      if (detailed && ageLabel != null) ageLabel!,
    ].join(' · ');

    return Padding(
      key: Key('roster-player-${player.id}'),
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlayerRowCard(
        name: player.nome,
        meta: meta,
        categoria: player.categoria,
        fascia: player.fascia,
        avatarUrl: player.avatarUrl,
        onTap: onTap,
        nomeIntero: true,
        trailing: [
          VoteBadge(
            key: Key('roster-average-${player.id}'),
            value: player.media,
            variant: VoteBadgeVariant.riga,
          ),
        ],
      ),
    );
  }
}
