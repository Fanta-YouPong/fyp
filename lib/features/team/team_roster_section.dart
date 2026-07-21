import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_filter_chip.dart';
import '../../core/widgets/dismiss_keyboard.dart';
import '../../core/theme/score_colors.dart';
import 'models/roster_filter.dart';
import '../../core/widgets/player_detail_sheet.dart';

class TeamRosterSection extends StatefulWidget {
  const TeamRosterSection({
    super.key,
    required this.players,
    this.onPlayerTap,
    this.now = DateTime.now,
  });

  final List<PlayerModel> players;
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
    final players = filterRoster(widget.players, _filter);
    return Column(
      children: [
        _RosterFilters(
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
        Expanded(
          child: players.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Nessun giocatore con questi filtri.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : _category == null
              ? _GroupedRoster(
                  players: players,
                  onPlayerTap: widget.onPlayerTap,
                )
              : _CategoryRoster(
                  players: players,
                  now: widget.now(),
                  onPlayerTap: widget.onPlayerTap,
                ),
        ),
      ],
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
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final category in categories) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              '$categoryª Categoria',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.brandBlue,
                fontWeight: FontWeight.w900,
              ),
            ),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: players.length,
      itemBuilder: (context, index) {
        final player = players[index];
        return _RosterCard(
          player: player,
          detailed: true,
          ageLabel: playerAgeLabel(player.dataNascita, now),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('roster-player-${player.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _avatar(player, detailed ? 34 : 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.nome,
                      softWrap: true,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('${player.sesso} · ${player.prezzo} CR'),
                        if (detailed) Text('Rank ${player.rank}'),
                        if (detailed) Text(ageLabel!),
                        Text(
                          player.media?.toStringAsFixed(1) ?? 'S.V.',
                          key: Key('roster-average-${player.id}'),
                          style: TextStyle(
                            color: scoreColor(player.media),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(PlayerModel player, double radius) {
    final hasAvatar = player.avatarUrl.trim().isNotEmpty;
    return CircleAvatar(
      key: Key('roster-avatar-${player.id}'),
      radius: radius,
      backgroundColor: AppColors.brandBlue.withValues(alpha: 0.1),
      backgroundImage: hasAvatar ? NetworkImage(player.avatarUrl) : null,
      child: hasAvatar
          ? null
          : Icon(
              Icons.person_outline_rounded,
              size: radius,
              color: AppColors.brandBlue,
            ),
    );
  }
}
