import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/moderation/blocked_users_store.dart';
import '../../core/theme/brand_scene.dart';
import '../../core/utils/score_format.dart';
import '../../core/utils/date_format_it.dart';
import '../result_share/result_share.dart';
import 'cup_catalog.dart';
import 'cup_badge.dart';
import 'cup_index_page.dart' show CupCalendarClock, cupSeasonIcon;
import 'cup_result.dart';
import 'cup_standings_page.dart';

export 'cup_result.dart' show CupEntry, CupResult;

class CupPage extends StatefulWidget {
  const CupPage({super.key, this.id = 'autunno', this.load, this.changes});

  final String id;
  final Future<CupResult> Function()? load;
  final Stream<void>? changes;

  @override
  State<CupPage> createState() => _CupPageState();
}

class _CupPageState extends State<CupPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _animation;
  late Future<CupResult> _result;
  StreamSubscription<void>? _subscription;
  Future<CupResult>? _activeRead;
  bool _refreshQueued = false;
  int _observation = 0;
  late final _dates = widget.load == null ? watchCupDates() : null;
  late final _statuses = widget.load == null ? watchCupStatuses() : null;
  final _startingAnimations = <String>{};

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
      value: 1,
    );
    WidgetsBinding.instance.addObserver(this);
    _observe();
  }

  void _observe() {
    final observation = ++_observation;
    _subscription?.cancel();
    _activeRead = null;
    _refreshQueued = false;
    if (widget.load == null && widget.changes == null) {
      final initial = Completer<CupResult>();
      var waitingForFirst = true;
      _result = initial.future.timeout(
        const Duration(seconds: 12),
        onTimeout: () {
          waitingForFirst = false;
          throw TimeoutException('Caricamento della coppa');
        },
      );
      _subscription = watchCup(widget.id).listen(
        (_) {
          if (!mounted || observation != _observation) return;
          if (waitingForFirst) {
            waitingForFirst = false;
            initial.complete(_activeRead ?? _read());
          } else {
            _reload();
          }
        },
        onError: (Object error, StackTrace stack) {
          if (waitingForFirst) {
            waitingForFirst = false;
            initial.completeError(error, stack);
          }
        },
      );
      return;
    }
    _result = _read();
    final changes = widget.changes;
    _subscription = changes?.listen(
      (_) => _reload(),
      onError: (Object _) {
        // Le letture esplicite conservano il proprio stato d'errore.
      },
    );
  }

  void _reload() {
    if (_activeRead != null) {
      _refreshQueued = true;
      return;
    }
    final next = _read();
    setState(() {
      _result = next;
    });
  }

  Future<CupResult> _read() {
    final observation = _observation;
    final id = widget.id;
    final next = Future<CupResult>.sync(
      () => widget.load?.call() ?? loadCup(id, summary: true),
    ).timeout(const Duration(seconds: 10));
    _activeRead = next;
    void finished() {
      if (!mounted || observation != _observation) return;
      _activeRead = null;
      if (_refreshQueued) {
        _refreshQueued = false;
        _reload();
      }
    }

    unawaited(
      next.then<void>((result) {
        if (mounted &&
            observation == _observation &&
            !_refreshQueued &&
            result.official &&
            result.uid != null &&
            !MediaQuery.disableAnimationsOf(context) &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          unawaited(_playOnce(id, result.uid!));
        }
        finished();
      }, onError: (Object _, StackTrace _) => finished()),
    );
    return next;
  }

  @override
  void didUpdateWidget(CupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.changes != widget.changes ||
        oldWidget.load != widget.load) {
      _animation.value = 1;
      _observe();
    }
  }

  Future<void> _playOnce(String id, String uid) async {
    final key = 'fyp.cup.2026-27.$id.$uid';
    if (!_startingAnimations.add(key)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || widget.id != id || prefs.getBool(key) == true) return;
      await prefs.setBool(key, true);
      if (mounted &&
          widget.id == id &&
          !MediaQuery.disableAnimationsOf(context) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _animation.forward(from: 0);
      }
    } catch (_) {
      // Il riepilogo resta accessibile quando lo storage locale è assente.
    } finally {
      _startingAnimations.remove(key);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _animation.isAnimating) {
      _animation.value = 1;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    _animation.dispose();
    super.dispose();
  }

  Widget _reveal(double start, double end, Widget child) {
    final t = MediaQuery.disableAnimationsOf(context)
        ? 1.0
        : Curves.easeOutCubic.transform(
            ((_animation.value - start) / (end - start)).clamp(0.0, 1.0),
          );
    return ExcludeSemantics(
      excluding: t < 1,
      child: Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
    );
  }

  void _standings(CupResult result) {
    final id = widget.id;
    Navigator.of(context)
        .push<bool>(
          MaterialPageRoute<bool>(
            builder: (context) => CupStandingsPage(
              result: result,
              load: widget.load == null
                  ? (after) => loadCupPage(id, result, after)
                  : null,
              isCurrent: widget.load == null
                  ? watchCupRevision(id, result)
                  : null,
            ),
          ),
        )
        .then((refresh) {
          if (mounted && refresh == true) _reload();
        });
  }

  @override
  Widget build(BuildContext context) {
    final title = cupDefinitions[widget.id]?.name ?? 'Coppa';
    final ids = cupDefinitions.keys.toList();
    final index = ids.indexOf(widget.id);
    final nextId = index >= 0 && index + 1 < ids.length ? ids[index + 1] : null;
    final theme = Theme.of(context).textTheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return StreamBuilder<Map<String, DateTime>>(
      stream: _dates,
      builder: (context, dates) => StreamBuilder<Map<String, CupStatus>>(
        stream: _statuses,
        builder: (context, statuses) => CupCalendarClock(
          dates: dates.data?.values ?? const [],
          builder: (context, now) {
            final startsAt = dates.data?[widget.id];
            final nextStart = dates.data?[nextId];
            final upcoming = startsAt != null && now.isBefore(startsAt);
            final visibleNext =
                nextId != null &&
                !(statuses.data?[nextId]?.closed ?? false) &&
                cupVisible(
                  nextStart,
                  now,
                  hasResults: statuses.data?[nextId]?.played ?? false,
                );
            return Scaffold(
              backgroundColor: AppColors.brandDark,
              appBar: AppBar(
                title: Text(title),
                actions: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Icon(cupSeasonIcon(widget.id)),
                  ),
                ],
              ),
              body: DecoratedBox(
                decoration: const BoxDecoration(gradient: BrandScene.sfondo),
                child: SafeArea(
                  child: FutureBuilder<CupResult>(
                    key: ValueKey(widget.id),
                    future: _result,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      }
                      if (snapshot.hasError || snapshot.data == null) {
                        return Center(
                          child: FilledButton.icon(
                            icon: const Icon(Icons.refresh),
                            onPressed: _reload,
                            label: Text(
                              snapshot.error is CupUpdating
                                  ? 'Risultati in aggiornamento · Riprova'
                                  : 'Riprova a caricare la coppa',
                            ),
                          ),
                        );
                      }
                      final result = snapshot.data!;
                      if (widget.load == null &&
                          !cupVisible(
                            startsAt,
                            now,
                            hasResults: result.played > 0 || result.closed,
                          )) {
                        return Center(
                          child: Text(
                            dates.connectionState == ConnectionState.waiting
                                ? 'Caricamento calendario…'
                                : 'Questa coppa non è ancora disponibile.',
                            style: const TextStyle(color: Colors.white),
                          ),
                        );
                      }
                      final personal = result.personal;
                      final titleStyle = theme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      );
                      return AnimatedBuilder(
                        animation: _animation,
                        builder: (context, _) {
                          final playing =
                              result.official &&
                              !reduced &&
                              _animation.value < 1;
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 620,
                                ),
                                child: DefaultTextStyle(
                                  style: (theme.bodyLarge ?? const TextStyle())
                                      .copyWith(color: Colors.white),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: playing
                                            ? TextButton(
                                                style: TextButton.styleFrom(
                                                  foregroundColor: Colors.white,
                                                  minimumSize: const Size(
                                                    64,
                                                    48,
                                                  ),
                                                ),
                                                onPressed: () =>
                                                    _animation.value = 1,
                                                child: const Text('Salta'),
                                              )
                                            : const SizedBox(height: 48),
                                      ),
                                      Semantics(
                                        header: true,
                                        child: Text(
                                          result.official
                                              ? 'Coppa conclusa'
                                              : result.closed
                                              ? 'Premiazione in verifica'
                                              : upcoming
                                              ? 'Coppa in programma'
                                              : 'Coppa in corso',
                                          textAlign: TextAlign.center,
                                          style: titleStyle,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        cupDefinitions.containsKey(widget.id)
                                            ? cupRoundLabel(widget.id)
                                            : '',
                                        textAlign: TextAlign.center,
                                      ),
                                      if (upcoming)
                                        Text(
                                          'Inizia il ${formatGiornoMeseIt(startsAt.toLocal())}',
                                          textAlign: TextAlign.center,
                                        ),
                                      if (!upcoming &&
                                          !result.closed &&
                                          result.total > 0) ...[
                                        Text(
                                          '${result.played} di ${result.total} giornate pubblicate',
                                          textAlign: TextAlign.center,
                                          style: theme.bodyMedium?.copyWith(
                                            color: BrandScene.inchiostroTenue,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            for (
                                              var i = 0;
                                              i < result.total;
                                              i++
                                            )
                                              Expanded(
                                                child: Container(
                                                  margin:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 2,
                                                      ),
                                                  height: 5,
                                                  decoration: BoxDecoration(
                                                    color: i < result.played
                                                        ? BrandScene.azione
                                                        : BrandScene
                                                              .bordoRiquadro,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                      if (result.official)
                                        _reveal(
                                          .05,
                                          .32,
                                          _Trophy(
                                            official: result.official,
                                            celebration: playing
                                                ? ((_animation.value - .55) /
                                                          .37)
                                                      .clamp(0.0, 1.0)
                                                : 0,
                                          ),
                                        ),
                                      if (result.official) ...[
                                        if (result.winners.contains(
                                          result.uid,
                                        )) ...[
                                          _reveal(
                                            .50,
                                            .75,
                                            Text(
                                              result.winners.length > 1
                                                  ? 'Hai vinto a pari merito!'
                                                  : 'Hai vinto la coppa!',
                                              textAlign: TextAlign.center,
                                              style: theme.titleMedium
                                                  ?.copyWith(
                                                    color: const Color(
                                                      0xFFFFD987,
                                                    ),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                        ],
                                        for (final e in result.entries.where(
                                          (e) => e.rank <= 3,
                                        ))
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 12,
                                            ),
                                            child: _reveal(
                                              e.rank == 1
                                                  ? .52
                                                  : e.rank == 2
                                                  ? .35
                                                  : .21,
                                              e.rank == 1
                                                  ? .75
                                                  : e.rank == 2
                                                  ? .57
                                                  : .44,
                                              _PodiumRow(
                                                entry: e,
                                                cupId: widget.id,
                                                sharedWin:
                                                    result.winners.length > 1,
                                              ),
                                            ),
                                          ),
                                      ],
                                      const SizedBox(height: 12),
                                      if (!upcoming)
                                        _PersonalPlacement(
                                          entry: personal,
                                          verified:
                                              !result.closed || result.official,
                                          provisional: !result.closed,
                                        ),
                                      if (result.played > 0 &&
                                          (!result.closed ||
                                              result.official)) ...[
                                        const SizedBox(height: 20),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: BrandScene.azione,
                                            foregroundColor:
                                                BrandScene.suAzione,
                                            minimumSize: const Size(0, 48),
                                          ),
                                          onPressed: () {
                                            _animation.value = 1;
                                            _standings(result);
                                          },
                                          child: Text(
                                            result.official
                                                ? 'Classifica completa'
                                                : 'Classifica provvisoria',
                                          ),
                                        ),
                                      ],
                                      if (!playing) ...[
                                        if (result.official &&
                                            personal != null &&
                                            !personal.anonymous &&
                                            personal.rank <= 3)
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(0, 48),
                                            ),
                                            onPressed: () => showResultShare(
                                              context,
                                              ShareableResult(
                                                competition: title,
                                                team: personal.team,
                                                points: personal.points,
                                                rank: personal.rank,
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.ios_share_rounded,
                                            ),
                                            label: const Text(
                                              'Condividi piazzamento',
                                            ),
                                          ),
                                        if (result.official && visibleNext) ...[
                                          const SizedBox(height: 20),
                                          const Divider(
                                            color: BrandScene.bordoRiquadro,
                                          ),
                                          ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            textColor: Colors.white,
                                            iconColor:
                                                BrandScene.inchiostroTenue,
                                            title: Text(
                                              cupDefinitions[nextId]!.name,
                                            ),
                                            subtitle: Text(
                                              'Prossima coppa · ${cupRoundLabel(nextId)}',
                                              style: const TextStyle(
                                                color:
                                                    BrandScene.inchiostroTenue,
                                              ),
                                            ),
                                            trailing: const Icon(
                                              Icons.chevron_right,
                                            ),
                                            onTap: () => context.push(
                                              '/leaderboard/coppe/$nextId',
                                            ),
                                          ),
                                        ],
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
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

class _Trophy extends StatelessWidget {
  const _Trophy({required this.official, required this.celebration});
  final bool official;
  final double celebration;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  (official ? const Color(0xFFFFCF70) : Colors.white)
                      .withValues(alpha: .26),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          if (celebration > 0 && celebration < 1)
            RepaintBoundary(
              child: CustomPaint(
                size: const Size(210, 120),
                painter: _TrophyParticles(celebration),
              ),
            ),
          Icon(
            official ? Icons.emoji_events_rounded : Icons.emoji_events_outlined,
            size: 72,
            color: official
                ? const Color(0xFFFFCF70)
                : BrandScene.inchiostroTenue,
            shadows: official
                ? const [Shadow(color: Color(0xB3FFAA36), blurRadius: 22)]
                : null,
          ),
        ],
      ),
    );
  }
}

class _TrophyParticles extends CustomPainter {
  const _TrophyParticles(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final side = i.isEven ? -1 : 1;
      final dx = side * (30 + (i % 4) * 9) * (1 + progress / 2);
      final dy = ((i % 6) - 2.5) * 14 * progress;
      paint.color = (i % 3 == 0 ? Colors.white : const Color(0xFFFFCF70))
          .withValues(alpha: (1 - progress) * .85);
      canvas.drawCircle(center + Offset(dx, dy), 1.5 + i % 3, paint);
    }
  }

  @override
  bool shouldRepaint(_TrophyParticles oldDelegate) =>
      oldDelegate.progress != progress;
}

const _tabular = [FontFeature.tabularFigures()];

class _PersonalPlacement extends StatelessWidget {
  const _PersonalPlacement({
    required this.entry,
    required this.verified,
    required this.provisional,
  });

  final CupEntry? entry;
  final bool verified;
  final bool provisional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final value = !verified
        ? 'In verifica'
        : entry == null
        ? 'Non classificato'
        : '${entry!.rank}° · ${formattaPunti(entry!.points)} pt';
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: BrandScene.riquadro,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                provisional && entry != null
                    ? 'La tua posizione provvisoria'
                    : 'La tua posizione',
                style: theme.labelLarge?.copyWith(
                  color: BrandScene.inchiostroTenue,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: theme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({
    required this.entry,
    required this.cupId,
    required this.sharedWin,
  });
  final CupEntry entry;
  final String cupId;
  final bool sharedWin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final first = entry.rank == 1;
    final medal = switch (entry.rank) {
      1 => const Color(0xFFFFD987),
      2 => const Color(0xFFDDE7F1),
      _ => const Color(0xFFFFBE9E),
    };
    final stacked = first || MediaQuery.textScalerOf(context).scale(16) > 23;
    final points = Text(
      '${formattaPunti(entry.points)} pt',
      style: theme.titleMedium?.copyWith(
        color: first ? medal : Colors.white,
        fontWeight: FontWeight.w700,
        fontFeatures: _tabular,
      ),
    );
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: first ? medal.withValues(alpha: .11) : BrandScene.riquadro,
          border: Border.all(
            color: first
                ? medal.withValues(alpha: .54)
                : BrandScene.bordoRiquadro,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!first) ...[
                CupBadge(award: (cup: cupId, rank: entry.rank)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (first)
                      Text(
                        sharedWin ? '1º posto a pari merito' : 'Vincitore',
                        style: theme.labelMedium?.copyWith(color: medal),
                      ),
                    Text(
                      nomeMascherato(context, entry.id, entry.label),
                      style: (first ? theme.titleLarge : theme.titleMedium)
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (!BlockedUsersScope.isBloccato(context, entry.id) &&
                        entry.team.isNotEmpty &&
                        entry.username.isNotEmpty)
                      Text(
                        '@${entry.username}',
                        style: theme.bodySmall?.copyWith(
                          color: BrandScene.inchiostroTenue,
                        ),
                      ),
                    if (stacked) ...[const SizedBox(height: 4), points],
                  ],
                ),
              ),
              if (!stacked) ...[const SizedBox(width: 10), points],
              if (first) ...[
                const SizedBox(width: 10),
                Icon(Icons.emoji_events_rounded, color: medal, size: 36),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
