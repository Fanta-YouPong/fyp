import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/moderation/blocked_users_store.dart';
import '../../core/utils/score_format.dart';
import '../../core/widgets/report_sheet.dart';
import 'cup_result.dart';

class CupStandingsPage extends StatefulWidget {
  const CupStandingsPage({
    super.key,
    required this.result,
    this.load,
    this.isCurrent,
  });

  final CupResult result;
  final Future<List<CupEntry>> Function(CupEntry?)? load;
  final Stream<bool>? isCurrent;

  @override
  State<CupStandingsPage> createState() => _CupStandingsPageState();
}

class _CupStandingsPageState extends State<CupStandingsPage> {
  final _entries = <CupEntry>[];
  bool _busy = false;
  bool _more = true;
  Object? _error;
  StreamSubscription<bool>? _revision;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    if (widget.load == null) {
      _entries.addAll(widget.result.entries);
      _more = false;
    } else {
      _revision = widget.isCurrent?.listen((current) {
        if (!current) _expire();
      }, onError: (Object _) {});
      _next();
    }
  }

  void _expire() {
    if (!mounted || _expired) return;
    setState(() {
      _expired = true;
      _entries.clear();
      _busy = false;
      _more = false;
      _error = const CupUpdating();
    });
  }

  @override
  void dispose() {
    _revision?.cancel();
    super.dispose();
  }

  Future<void> _next() async {
    if (_busy || !_more) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await widget.load!(_entries.lastOrNull).timeout(
        const Duration(seconds: 10),
      );
      if (!mounted || _expired) return;
      setState(() {
        _entries.addAll(page);
        _more = page.length == cupPageSize;
        _busy = false;
      });
    } catch (error) {
      if (!mounted || _expired) return;
      if (error is CupUpdating) {
        _expire();
        return;
      }
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.result.official
            ? 'Classifica completa'
            : 'Classifica provvisoria',
      ),
    ),
    body: SafeArea(
      child: ListView.builder(
        itemCount: _entries.length + 1,
        itemBuilder: (context, index) {
          if (index == _entries.length) {
            if (_busy) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_error is CupUpdating) {
              return ListTile(
                title: const Text(
                  'Risultati aggiornati. Riapri la classifica per vedere la nuova versione.',
                ),
                onTap: () => Navigator.of(context).pop(true),
              );
            }
            if (_more) {
              return Center(
                child: TextButton(
                  onPressed: _next,
                  child: Text(
                    _error == null
                        ? 'Carica altre squadre'
                        : 'Riprova a caricare la classifica',
                  ),
                ),
              );
            }
            return _entries.isEmpty
                ? const ListTile(title: Text('Nessuna squadra in classifica.'))
                : const SizedBox.shrink();
          }
          final entry = _entries[index];
          final blocked = BlockedUsersScope.isBloccato(context, entry.id);
          final points = '${formattaPunti(entry.points)} pt';
          return ListTile(
            selected: entry.id == widget.result.uid,
            leading: Text('${entry.rank}°'),
            title: Text(nomeMascherato(context, entry.id, entry.label)),
            subtitle: Text(
              !blocked && entry.team.isNotEmpty && entry.username.isNotEmpty
                  ? '@${entry.username} · $points'
                  : points,
            ),
            trailing:
                entry.anonymous || blocked || entry.id == widget.result.uid
                ? null
                : IconButton(
                    tooltip: 'Segnala ${entry.label}',
                    icon: const Icon(Icons.flag_outlined),
                    onPressed: () => showReportSheet(
                      context,
                      target: ReportTarget(
                        tipo: ReportTargetType.utente,
                        id: entry.id,
                        nomeVisibile: entry.label,
                      ),
                    ),
                  ),
          );
        },
      ),
    ),
  );
}
