import 'package:flutter/material.dart';

import '../models/player_model.dart';
import '../services/fascia_config.dart';
import '../theme/app_colors.dart';
import '../theme/score_colors.dart';
import 'fascia_badge.dart';
import 'player_avatar_circle.dart';

int playerAge(DateTime birthDate, DateTime now) {
  var age = now.year - birthDate.year;
  if (now.month < birthDate.month ||
      (now.month == birthDate.month && now.day < birthDate.day)) {
    age--;
  }
  return age;
}

bool isPlausiblePlayerBirthDate(DateTime birthDate, DateTime now) {
  final age = playerAge(birthDate, now);
  return !birthDate.isAfter(now) && age >= 1 && age <= 120;
}

String playerBirthDateLabel(DateTime birthDate, DateTime now) =>
    isPlausiblePlayerBirthDate(birthDate, now)
    ? _formatDate(birthDate)
    : 'Non disponibile';

String playerAgeLabel(DateTime birthDate, DateTime now) =>
    isPlausiblePlayerBirthDate(birthDate, now)
    ? '${playerAge(birthDate, now)} anni'
    : 'Non disponibile';

Future<void> showPlayerDetailSheet(
  BuildContext context,
  PlayerModel player, {
  DateTime? now,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => PlayerDetailSheet(player: player, now: now),
);

class PlayerDetailSheet extends StatelessWidget {
  const PlayerDetailSheet({super.key, required this.player, this.now});

  final PlayerModel player;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final referenceDate = now ?? DateTime.now();
    final birthDate = player.dataNascita;
    final media = player.media;
    final fascia = player.fascia;
    final def = fascia == null
        ? null
        : fasceUfficiali
              .tabellaFor(player.sesso)
              .where((f) => f.label == fascia)
              .firstOrNull;
    return DraggableScrollableSheet(
      key: const Key('player-detail-sheet'),
      expand: false,
      initialChildSize: .86,
      minChildSize: .5,
      maxChildSize: .96,
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.center,
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Chiudi dettaglio giocatore',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            _PlayerAvatar(player: player),
            const SizedBox(height: 16),
            Text(
              player.nome,
              textAlign: TextAlign.center,
              softWrap: true,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            // La fascia ufficiale, grande e nella tinta della categoria,
            // subito sotto il nome: è la prima cosa che il listone dice
            // dell'atleta.
            if (fascia != null) ...[
              const SizedBox(height: 12),
              Center(
                child: FasciaBadge(
                  key: const Key('player-detail-fascia'),
                  fascia: fascia,
                  size: FasciaBadgeSize.grande,
                ),
              ),
            ],
            const SizedBox(height: 24),
            _DetailValue(label: 'Genere', value: player.sesso),
            _DetailValue(label: 'Categoria', value: '${player.categoria}ª'),
            if (fascia != null)
              _DetailValue(
                label: 'Fascia',
                // Il range su una riga sua: spezzato a metà («41–» / «70»)
                // non si legge più come un intervallo.
                value: [
                  '$fascia · ${fasciaPerEsteso(fascia)}',
                  if (def != null)
                    'Rank ${def.rankMin}–${def.rankMax} '
                        '${player.sesso.toUpperCase() == 'F' ? 'fra le donne' : 'fra gli uomini'}',
                ].join('\n'),
              ),
            _DetailValue(label: 'Rank', value: '${player.rank}'),
            _DetailValue(label: 'Prezzo', value: '${player.prezzo} crediti'),
            _DetailValue(
              label: 'Data di nascita',
              value: playerBirthDateLabel(birthDate, referenceDate),
            ),
            _DetailValue(
              label: 'Età',
              value: playerAgeLabel(birthDate, referenceDate),
            ),
            _DetailValue(
              label: 'Media',
              // Una media è un VOTO: sempre un decimale, come la pastiglia e
              // come le medie del mercato e della formazione. Quello che
              // mancava era la virgola.
              value: media == null
                  ? 'S.V.'
                  : media.toStringAsFixed(1).replaceAll('.', ','),
              valueColor: scoreColor(media),
            ),
            _DetailValue(
              label: 'Presenze a voto',
              value: '${player.presenzeAVoto}',
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({required this.player});

  final PlayerModel player;

  @override
  Widget build(BuildContext context) {
    // `PlayerAvatarCircle` e non `CircleAvatar` + `NetworkImage`: senza un
    // gestore d'errore, un avatar che non carica (429 di DiceBear, telefono
    // offline) arrivava a `FlutterError.onError` e Crashlytics lo contava
    // come arresto anomalo.
    return Center(
      child: PlayerAvatarCircle(
        avatarUrl: player.avatarUrl.trim(),
        name: player.nome,
        categoria: player.categoria,
        radius: 48,
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 2),
        Text(
          value,
          softWrap: true,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
