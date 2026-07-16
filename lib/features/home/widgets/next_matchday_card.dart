import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/models/schieramento_window.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format_it.dart';
import '../../../core/widgets/finestra_builder.dart';
import '../../calendar/formazione_giornata_view.dart';

/// Card della prossima giornata con COUNTDOWN protagonista. La finestra di
/// schieramento (blocco a dataInizio−15min) è la stessa fonte di verità di
/// pagina Squadra e banner mercato. Tutta la card apre il calendario.
class NextMatchdayCard extends StatelessWidget {
  const NextMatchdayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return FinestraBuilder(
      builder: (context, finestra) {
        if (finestra.giornataTarget == null) return _emptyState(context);
        return _MatchdayCard(finestra: finestra);
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: Colors.grey.shade400, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Calendario in arrivo. Tocca per vedere le giornate.',
                style: TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}

/// Livello di urgenza della scadenza (colore + etichetta + icona, così lo
/// stato non è comunicato dal solo colore — requisito di accessibilità).
enum _Urgenza { lontano, vicino, urgente, chiuso }

class _MatchdayCard extends StatefulWidget {
  const _MatchdayCard({required this.finestra});

  final FinestraSchieramento finestra;

  @override
  State<_MatchdayCard> createState() => _MatchdayCardState();
}

class _MatchdayCardState extends State<_MatchdayCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Tick al secondo: aggiorna countdown e soglie di colore in tempo reale.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.finestra;
    final giornata = f.giornataTarget!;
    final termine = f.termine;
    final resto = (f.aperta && termine != null)
        ? termine.difference(DateTime.now())
        : Duration.zero;
    final urgenza = _urgenza(f.aperta, resto);
    final tema = _tema(urgenza);

    final sottotitolo = f.aperta
        ? (termine == null
            ? 'Scadenza da definire'
            : 'Chiusura formazioni: ${formatScadenzaIt(termine)}')
        : (f.prossimaApertura == null
            ? 'La tua formazione è in gioco · risultati in arrivo'
            : 'Prossima giornata: ${formatScadenzaIt(f.prossimaApertura!)}');

    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: tema.gradiente,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: tema.gradiente.last.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 6))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('${giornata.numero}ª Giornata',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 6),
                const Icon(Icons.calendar_month_rounded,
                    color: Colors.white70, size: 18),
                const Spacer(),
                _statoPill(tema),
              ],
            ),
            const SizedBox(height: 16),
            // COUNTDOWN protagonista.
            if (urgenza == _Urgenza.chiuso)
              _inCorsoBig()
            else
              _countdown(resto),
            const SizedBox(height: 16),
            Text(sottotitolo,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                // Aperta ⇒ schiera; in corso (chiusa) ⇒ consulta in sola
                // lettura la formazione bloccata di questa giornata.
                onPressed: f.aperta
                    ? () => context.go('/team')
                    : () => _vediFormazione(context, giornata),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: tema.gradiente.last,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                    f.aperta ? 'SCHIERA FORMAZIONE' : 'VEDI LA TUA FORMAZIONE',
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statoPill(_Tema tema) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: Colors.white24, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tema.icona, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          Text(tema.etichetta,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 11)),
        ],
      ),
    );
  }

  Widget _countdown(Duration resto) {
    if (resto.isNegative) resto = Duration.zero;
    final giorni = resto.inDays;
    final blocchi = <(String, String)>[
      if (giorni > 0) ('$giorni', giorni == 1 ? 'GIORNO' : 'GIORNI'),
      ('${resto.inHours % 24}'.padLeft(2, '0'), 'ORE'),
      ('${resto.inMinutes % 60}'.padLeft(2, '0'), 'MIN'),
      ('${resto.inSeconds % 60}'.padLeft(2, '0'), 'SEC'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < blocchi.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(':',
                  style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w900,
                      fontSize: 30)),
            ),
          Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(blocchi[i].$1,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        fontFeatures: [FontFeature.tabularFigures()])),
              ),
              const SizedBox(height: 4),
              Text(blocchi[i].$2,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _inCorsoBig() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.sports_tennis_rounded, color: Colors.white, size: 30),
        SizedBox(width: 10),
        Text('GIORNATA IN CORSO',
            style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5)),
      ],
    );
  }

  void _vediFormazione(BuildContext context, FantagiornataModel giornata) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FormazioneGiornataView(uid: uid, giornata: giornata),
    ));
  }

  _Urgenza _urgenza(bool aperta, Duration resto) {
    if (!aperta || resto <= Duration.zero) return _Urgenza.chiuso;
    if (resto < const Duration(minutes: 30)) return _Urgenza.urgente;
    if (resto < const Duration(hours: 6)) return _Urgenza.vicino;
    return _Urgenza.lontano;
  }

  _Tema _tema(_Urgenza u) => switch (u) {
        _Urgenza.lontano => const _Tema(
            [AppColors.electricBlue, Color(0xFF1E3A8A)],
            Icons.event_available_rounded,
            'IN PROGRAMMA'),
        _Urgenza.vicino => const _Tema(
            [Color(0xFFD97706), Color(0xFFB45309)],
            Icons.timer_rounded,
            'IN CHIUSURA'),
        _Urgenza.urgente => const _Tema(
            [Color(0xFFDC2626), Color(0xFF991B1B)],
            Icons.local_fire_department_rounded,
            'ULTIMI MINUTI'),
        _Urgenza.chiuso => const _Tema(
            [Color(0xFF7C3AED), Color(0xFF5B21B6)],
            Icons.sports_tennis_rounded,
            'IN CORSO'),
      };
}

class _Tema {
  const _Tema(this.gradiente, this.icona, this.etichetta);

  final List<Color> gradiente;
  final IconData icona;
  final String etichetta;
}
