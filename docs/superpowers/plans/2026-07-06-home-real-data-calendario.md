# Home reale: calendario fantagiornate + timer — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rendere la `HomeDashboard` interamente data-driven, introdurre il documento calendario delle fantagiornate e far dipendere il timer di giornata dalla deadline reale letta da Firestore.

**Architecture:** Un `SeasonService` legge in sola lettura la collection `fantagiornate`; una funzione pura `prossimaGiornata` seleziona la giornata da mostrare; la home consuma lo stream e sostituisce ogni dato mock con dati reali (rank, ultimo score, rosa), oppure con stati vuoti intenzionali quando il dato non esiste.

**Tech Stack:** Flutter, cloud_firestore, StreamBuilder/FutureBuilder, funzioni pure per la logica testabile. Nessuna nuova dipendenza (date formattate a mano, `intl` non presente).

Spec di riferimento: `docs/superpowers/specs/2026-07-06-home-real-data-calendario-design.md`

---

### Task 0: Documento calendario JSON (template)

**Goal:** Creare il file sorgente del calendario con formato documentato e entry di esempio, pronto per essere compilato e importato dal repo admin/gestFYP.

**Files:**
- Create: `docs/data/fantagiornate.json`

**Acceptance Criteria:**
- [ ] Array JSON valido con almeno 2 entry di esempio
- [ ] Ogni entry ha `numero`, `tipo`, `stato`, `dataInizio`, `dataFine`, `deadline`
- [ ] Date in ISO 8601 con offset esplicito (`+02:00`/`+01:00`)
- [ ] Commento/intestazione con le convenzioni di formato (in un file `.md` gemello, poiché JSON non ammette commenti)

**Verify:** `python -c "import json; json.load(open('docs/data/fantagiornate.json'))"` → nessun errore

**Steps:**

- [ ] **Step 1: Creare il file JSON di esempio**

`docs/data/fantagiornate.json`:
```json
[
  {
    "numero": 1,
    "tipo": "campionato",
    "stato": "programmata",
    "dataInizio": "2026-09-13T15:00:00+02:00",
    "dataFine": "2026-09-13T18:00:00+02:00",
    "deadline": "2026-09-13T14:00:00+02:00"
  },
  {
    "numero": 2,
    "tipo": "campionato",
    "stato": "programmata",
    "dataInizio": "2026-09-20T15:00:00+02:00",
    "dataFine": "2026-09-20T18:00:00+02:00",
    "deadline": "2026-09-20T14:00:00+02:00"
  }
]
```

- [ ] **Step 2: Creare la nota di formato**

`docs/data/fantagiornate.README.md`:
```markdown
# Calendario fantagiornate — formato

Array JSON, una entry per giornata. Import (repo admin) → collection `fantagiornate`,
id documento `g01`, `g02`… (upsert idempotente su `numero`).

| Campo | Tipo | Obbligatorio | Valori |
|---|---|---|---|
| numero | int | sì | ≥1, univoco |
| tipo | string | sì | campionato \| torneo \| ci \| giovanile |
| stato | string | sì | programmata \| aperta \| chiusa \| calcolata |
| dataInizio | ISO 8601 | sì | offset esplicito (+02:00 legale / +01:00 solare) |
| dataFine | ISO 8601 | sì | offset esplicito |
| deadline | ISO 8601 | no | scadenza schieramento; se assente → deadline = dataInizio |

Lato import: convertire le 3 date in `Timestamp` Firestore (NON stringhe).
Il timer in home conta verso `deadline`.
```

- [ ] **Step 3: Validare e commit**

Run: `python -c "import json; json.load(open('docs/data/fantagiornate.json'))"`
Expected: nessun output/errore
```bash
git add docs/data/fantagiornate.json docs/data/fantagiornate.README.md
git commit -m "docs(calendario): template JSON fantagiornate con formato documentato"
```

---

### Task 1: SeasonService + funzione pura `prossimaGiornata`

**Goal:** Servizio di lettura del calendario `fantagiornate` e logica pura, testata, per selezionare la giornata da mostrare in home.

**Files:**
- Create: `lib/core/services/season_service.dart`
- Test: `test/core/season_logic_test.dart`

**Acceptance Criteria:**
- [ ] `giornateStream` legge `fantagiornate` ordinata per `dataInizio`
- [ ] `prossimaGiornata` ritorna la giornata `aperta` se presente, altrimenti la `programmata` con scadenza futura più vicina, altrimenti `null`
- [ ] Fallback `deadline` → `dataInizio` quando `deadline` è null
- [ ] Tutti i test passano

**Verify:** `flutter test test/core/season_logic_test.dart` → All tests passed

**Steps:**

- [ ] **Step 1: Scrivere i test (RED)**

`test/core/season_logic_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/models/fantagiornata_model.dart';
import 'package:fyp/core/services/season_service.dart';

FantagiornataModel g({
  required int numero,
  required StatoGiornata stato,
  DateTime? deadline,
  DateTime? dataInizio,
}) =>
    FantagiornataModel(
      id: 'g$numero',
      numero: numero,
      stato: stato,
      dataInizio: dataInizio,
      deadline: deadline,
    );

void main() {
  final now = DateTime(2026, 9, 10, 12, 0);

  test('lista vuota → null', () {
    expect(prossimaGiornata(const [], now), isNull);
  });

  test('tutte passate → null', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 1)),
    ];
    expect(prossimaGiornata(list, now), isNull);
  });

  test('una aperta ha priorità sulle programmate future', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.aperta, deadline: DateTime(2026, 9, 20)),
      g(numero: 2, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 12)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 1);
  });

  test('sceglie la programmata futura con scadenza più vicina', () {
    final list = [
      g(numero: 3, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 25)),
      g(numero: 2, stato: StatoGiornata.programmata, deadline: DateTime(2026, 9, 14)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 2);
  });

  test('deadline null → usa dataInizio come scadenza', () {
    final list = [
      g(numero: 1, stato: StatoGiornata.programmata, dataInizio: DateTime(2026, 9, 15)),
    ];
    expect(prossimaGiornata(list, now)!.numero, 1);
  });
}
```

- [ ] **Step 2: Eseguire i test (verifica RED)**

Run: `flutter test test/core/season_logic_test.dart`
Expected: FAIL — `prossimaGiornata`/`season_service.dart` non esistono

- [ ] **Step 3: Implementare il servizio + funzione pura (GREEN)**

`lib/core/services/season_service.dart`:
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/fantagiornata_model.dart';

/// Accesso al calendario delle fantagiornate (sola lettura lato client:
/// le scritture avvengono solo da admin/Cloud Function).
class SeasonService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Stream del calendario ordinato per data d'inizio. I documenti senza
  /// dataInizio non partecipano (orderBy li esclude).
  Stream<List<FantagiornataModel>> get giornateStream => _firestore
      .collection('fantagiornate')
      .orderBy('dataInizio')
      .snapshots()
      .map((snap) => snap.docs.map(FantagiornataModel.fromFirestore).toList());
}

/// Seleziona la giornata da mostrare in home. Funzione pura → testabile senza
/// Firestore. Priorità: giornata `aperta`; poi la `programmata` con scadenza
/// (deadline, o dataInizio se null) futura più vicina; altrimenti `null`.
FantagiornataModel? prossimaGiornata(
    List<FantagiornataModel> giornate, DateTime now) {
  for (final g in giornate) {
    if (g.stato == StatoGiornata.aperta) return g;
  }
  FantagiornataModel? best;
  DateTime? bestWhen;
  for (final g in giornate) {
    if (g.stato != StatoGiornata.programmata) continue;
    final when = g.deadline ?? g.dataInizio;
    if (when == null || !when.isAfter(now)) continue;
    if (bestWhen == null || when.isBefore(bestWhen)) {
      best = g;
      bestWhen = when;
    }
  }
  return best;
}
```

- [ ] **Step 4: Eseguire i test (verifica GREEN)**

Run: `flutter test test/core/season_logic_test.dart`
Expected: All tests passed

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/season_service.dart test/core/season_logic_test.dart
git commit -m "feat(calendario): SeasonService e selezione pura prossimaGiornata con test"
```

---

### Task 2: Utility formato countdown e scadenza italiana

**Goal:** Funzioni pure per formattare il countdown (`Xg Yh Zm`) e la scadenza in italiano (`Sabato, ore 15:00`), testate.

**Files:**
- Create: `lib/core/utils/date_format_it.dart`
- Test: `test/core/date_format_it_test.dart`

**Acceptance Criteria:**
- [ ] `formatCountdown(Duration)` ritorna `Xg Yh Zm`; durata negativa → `0g 0h 0m`
- [ ] `formatScadenzaIt(DateTime)` ritorna `<Giorno>, ore HH:mm` con giorni italiani
- [ ] Tutti i test passano

**Verify:** `flutter test test/core/date_format_it_test.dart` → All tests passed

**Steps:**

- [ ] **Step 1: Scrivere i test (RED)**

`test/core/date_format_it_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/utils/date_format_it.dart';

void main() {
  test('countdown giorni/ore/minuti', () {
    expect(formatCountdown(const Duration(days: 2, hours: 14, minutes: 30)),
        '2g 14h 30m');
  });

  test('countdown sotto il giorno', () {
    expect(formatCountdown(const Duration(hours: 3, minutes: 5)), '0g 3h 5m');
  });

  test('countdown negativo → zero', () {
    expect(formatCountdown(const Duration(seconds: -10)), '0g 0h 0m');
  });

  test('scadenza in italiano', () {
    // 2026-09-19 è un sabato.
    expect(formatScadenzaIt(DateTime(2026, 9, 19, 15, 0)), 'Sabato, ore 15:00');
  });

  test('scadenza con minuti a due cifre', () {
    expect(formatScadenzaIt(DateTime(2026, 9, 14, 9, 5)), 'Lunedì, ore 09:05');
  });
}
```

- [ ] **Step 2: Eseguire i test (verifica RED)**

Run: `flutter test test/core/date_format_it_test.dart`
Expected: FAIL — `date_format_it.dart` non esiste

- [ ] **Step 3: Implementare le utility (GREEN)**

`lib/core/utils/date_format_it.dart`:
```dart
const List<String> _giorniIt = [
  'Lunedì', 'Martedì', 'Mercoledì', 'Giovedì', 'Venerdì', 'Sabato', 'Domenica',
];

/// Countdown compatto `Xg Yh Zm`. Durata negativa trattata come zero.
String formatCountdown(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final g = d.inDays;
  final h = d.inHours % 24;
  final m = d.inMinutes % 60;
  return '${g}g ${h}h ${m}m';
}

/// Scadenza leggibile in italiano: `<Giorno>, ore HH:mm`.
String formatScadenzaIt(DateTime d) {
  final giorno = _giorniIt[d.weekday - 1]; // DateTime.weekday: Lun=1..Dom=7
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '$giorno, ore $hh:$mm';
}
```

- [ ] **Step 4: Eseguire i test (verifica GREEN)**

Run: `flutter test test/core/date_format_it_test.dart`
Expected: All tests passed

- [ ] **Step 5: Commit**

```bash
git add lib/core/utils/date_format_it.dart test/core/date_format_it_test.dart
git commit -m "feat(home): utility formato countdown e scadenza italiana con test"
```

---

### Task 3: `LeaderboardService.getUserRank`

**Goal:** Metodo leggero per ottenere la posizione reale dell'utente riusando la query di aggregazione `count()` già presente nel servizio.

**Files:**
- Modify: `lib/features/leaderboard/services/leaderboard_service.dart`

**Acceptance Criteria:**
- [ ] Nuovo metodo `Future<int> getUserRank(double punteggio)` = (conteggio utenti `role==user` con punteggio strettamente maggiore) + 1
- [ ] Riusa il pattern `count()` già usato in `getLeaderboard`
- [ ] `flutter analyze` pulito

**Verify:** `flutter analyze lib/features/leaderboard/services/leaderboard_service.dart` → No issues found

**Steps:**

- [ ] **Step 1: Aggiungere il metodo**

In `lib/features/leaderboard/services/leaderboard_service.dart`, dentro la classe `LeaderboardService`, aggiungere:
```dart
  /// Posizione assoluta dato un punteggio: quanti utenti 'user' hanno un
  /// punteggio strettamente maggiore, +1. Query di aggregazione economica.
  Future<int> getUserRank(double punteggio) async {
    final countQuery = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'user')
        .where('punteggioTotale', isGreaterThan: punteggio)
        .count()
        .get();
    return (countQuery.count ?? 0) + 1;
  }
```

- [ ] **Step 2: Verificare l'analisi statica**

Run: `flutter analyze lib/features/leaderboard/services/leaderboard_service.dart`
Expected: No issues found

- [ ] **Step 3: Commit**

```bash
git add lib/features/leaderboard/services/leaderboard_service.dart
git commit -m "feat(leaderboard): metodo getUserRank per posizione reale in home"
```

---

### Task 4: Card giornata con timer reale (`NextMatchdayCard`)

**Goal:** Sostituire la action card mock con una card guidata dal calendario: titolo giornata reale, countdown live verso la deadline, scadenza formattata, stato "Calendario in arrivo" se nessuna giornata futura.

**Files:**
- Create: `lib/features/home/widgets/next_matchday_card.dart`
- Modify: `lib/features/home/home_dashboard.dart` (rimuove `_buildActionCard`, usa il nuovo widget)

**Acceptance Criteria:**
- [ ] La card consuma `SeasonService.giornateStream` + `prossimaGiornata`
- [ ] Titolo `Nª Giornata`, countdown live (aggiornamento ogni minuto) verso `deadline ?? dataInizio`, scadenza via `formatScadenzaIt`
- [ ] Nessuna giornata futura → stato "Calendario in arrivo", nessun countdown
- [ ] Bottone "SCHIERA FORMAZIONE" abilitato solo se `giornata.isSchierabile`, naviga a `/team`
- [ ] Nessuna stringa mock (`2g 14h 30m`, `1ª Giornata`, `Scadenza: Sabato`) residua

**Verify:** `flutter analyze lib/features/home/` → No issues found

**Steps:**

- [ ] **Step 1: Creare il widget**

`lib/features/home/widgets/next_matchday_card.dart`:
```dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/fantagiornata_model.dart';
import '../../../core/services/season_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format_it.dart';

/// Card della prossima giornata con countdown live verso la deadline.
class NextMatchdayCard extends StatefulWidget {
  const NextMatchdayCard({super.key});

  @override
  State<NextMatchdayCard> createState() => _NextMatchdayCardState();
}

class _NextMatchdayCardState extends State<NextMatchdayCard> {
  final SeasonService _seasonService = SeasonService();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Aggiornamento al minuto: sufficiente per un countdown Xg Yh Zm.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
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
    return StreamBuilder<List<FantagiornataModel>>(
      stream: _seasonService.giornateStream,
      builder: (context, snapshot) {
        final giornate = snapshot.data ?? const <FantagiornataModel>[];
        final giornata = prossimaGiornata(giornate, DateTime.now());
        if (giornata == null) {
          return _emptyState(snapshot.connectionState == ConnectionState.waiting);
        }
        return _matchdayCard(context, giornata);
      },
    );
  }

  Widget _matchdayCard(BuildContext context, FantagiornataModel giornata) {
    final scadenza = giornata.deadline ?? giornata.dataInizio;
    final countdown =
        scadenza == null ? '—' : formatCountdown(scadenza.difference(DateTime.now()));
    final schierabile = giornata.isSchierabile;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.electricBlue, AppColors.electricBlue.withValues(alpha: 0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.electricBlue.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${giornata.numero}ª Giornata', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 4),
                    Text(countdown, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            scadenza == null ? 'Scadenza da definire' : 'Scadenza: ${formatScadenzaIt(scadenza)}',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: schierabile ? () => context.go('/team') : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.electricBlue,
                disabledBackgroundColor: Colors.white38,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(schierabile ? 'SCHIERA FORMAZIONE' : 'FORMAZIONE NON ANCORA APERTA',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(bool loading) {
    return Container(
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
          Expanded(
            child: Text(
              loading ? 'Caricamento calendario…' : 'Calendario in arrivo. Nessuna giornata in programma.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Collegare il widget in home e rimuovere `_buildActionCard`**

In `lib/features/home/home_dashboard.dart`:
- aggiungere l'import: `import 'widgets/next_matchday_card.dart';`
- sostituire la riga `_buildActionCard(context),` con `const NextMatchdayCard(),`
- eliminare l'intero metodo `Widget _buildActionCard(BuildContext context) { ... }` (righe ~215-266)

- [ ] **Step 3: Verificare l'analisi statica**

Run: `flutter analyze lib/features/home/`
Expected: No issues found

- [ ] **Step 4: Commit**

```bash
git add lib/features/home/
git commit -m "feat(home): card giornata con countdown live dipendente dal calendario"
```

---

### Task 5: Rimozione mock residui — rank reale, ultima giornata reale/nascosta, top player reali

**Goal:** Sostituire gli ultimi dati mock della home con dati reali o stati vuoti: posizione reale, card Ultima Giornata dallo score reale (nascosta se assente), Top Player dalla rosa reale con badge voto grigio.

**Files:**
- Create: `lib/features/home/widgets/last_matchday_card.dart`
- Create: `lib/features/home/widgets/top_players_slider.dart`
- Create: `lib/features/home/widgets/rank_info_card.dart`
- Modify: `lib/features/home/home_dashboard.dart` (usa i nuovi widget, rimuove `_buildLastMatchdayCard`, `_buildTopPlayersSlider`, `_buildInfoCard` per la posizione, e il `12°` fisso)

**Acceptance Criteria:**
- [ ] Posizione mostra il rank reale via `LeaderboardService.getUserRank`; `—` durante il caricamento
- [ ] Ultima Giornata legge l'ultimo doc in `users/{uid}/scores` (per `calcolatoAt` desc, limit 1) → punti reali; **card assente** se nessuno score
- [ ] Top Player mostra i giocatori della rosa reale (fino a 5, per `rank` migliore), nome + `Nª Cat` + avatar, badge voto grigio (`AppColors.voteColorFor(null)`, testo `SV`)
- [ ] Nessuna stringa mock (`12°`, `+ 75.5`, `Nessun malus`, `Mutti L.`, `Bobocica`, `Puppo A.`) residua in `home_dashboard.dart`

**Verify:** `flutter analyze lib/features/home/` → No issues found; poi grep di conferma (Step 5)

**Steps:**

- [ ] **Step 1: Widget rank reale**

`lib/features/home/widgets/rank_info_card.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../leaderboard/services/leaderboard_service.dart';

/// Card "Posizione" con rank reale. Fetch una sola volta per [punteggio]
/// (evita refetch a ogni rebuild dello StreamBuilder genitore).
class RankInfoCard extends StatefulWidget {
  final double punteggio;
  const RankInfoCard({super.key, required this.punteggio});

  @override
  State<RankInfoCard> createState() => _RankInfoCardState();
}

class _RankInfoCardState extends State<RankInfoCard> {
  final LeaderboardService _service = LeaderboardService();
  late Future<int> _rankFuture;

  @override
  void initState() {
    super.initState();
    _rankFuture = _service.getUserRank(widget.punteggio);
  }

  @override
  void didUpdateWidget(RankInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.punteggio != widget.punteggio) {
      _rankFuture = _service.getUserRank(widget.punteggio);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _rankFuture,
      builder: (context, snapshot) {
        final value = snapshot.hasData ? '${snapshot.data}°' : '—';
        return GestureDetector(
          onTap: () => context.go('/leaderboard'),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.leaderboard_rounded, color: AppColors.electricBlue, size: 28),
                const SizedBox(height: 12),
                Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
                Text('Posizione', style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
              ],
            ),
          ),
        );
      },
    );
  }
}
```

- [ ] **Step 2: Widget Ultima Giornata (reale/nascosta)**

`lib/features/home/widgets/last_matchday_card.dart`:
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/models/giornata_score_model.dart';
import '../last_matchday_page.dart';

/// Card "Ultima Giornata": mostra il punteggio reale dell'ultimo score
/// calcolato. Se non esiste alcuno score, la card non viene renderizzata.
class LastMatchdayCard extends StatelessWidget {
  final String uid;
  const LastMatchdayCard({super.key, required this.uid});

  Future<GiornataScoreModel?> _lastScore() async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('scores')
        .orderBy('calcolatoAt', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return GiornataScoreModel.fromFirestore(snap.docs.first);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GiornataScoreModel?>(
      future: _lastScore(),
      builder: (context, snapshot) {
        final score = snapshot.data;
        if (score == null) return const SizedBox.shrink(); // nascosta se assente
        final segno = score.punti >= 0 ? '+ ' : '- ';
        final valore = score.punti.abs().toStringAsFixed(1);
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: GestureDetector(
            onTap: () {
              Navigator.of(context, rootNavigator: true)
                  .push(MaterialPageRoute(builder: (_) => const LastMatchdayPage()));
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                    child: Icon(Icons.trending_up_rounded, color: Colors.green.shade600, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Ultima Giornata', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                        Text('Tocca per il dettaglio', style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                  ),
                  Text('$segno$valore', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: Colors.green.shade600)),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
```

- [ ] **Step 3: Widget Top Player (rosa reale, badge grigio)**

`lib/features/home/widgets/top_players_slider.dart`:
```dart
import 'package:flutter/material.dart';
import '../../../core/models/player_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../team/services/lineup_service.dart';

/// Slider "Top Player" dalla rosa reale dell'utente. Nessun voto disponibile
/// ancora → badge grigio (SV). Ordina per rank migliore, mostra fino a 5.
class TopPlayersSlider extends StatefulWidget {
  final String uid;
  const TopPlayersSlider({super.key, required this.uid});

  @override
  State<TopPlayersSlider> createState() => _TopPlayersSliderState();
}

class _TopPlayersSliderState extends State<TopPlayersSlider> {
  final LineupService _service = LineupService();
  late Future<List<PlayerModel>> _rosterFuture;

  @override
  void initState() {
    super.initState();
    _rosterFuture = _service.getRosterPlayers(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      child: FutureBuilder<List<PlayerModel>>(
        future: _rosterFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
          }
          final roster = List<PlayerModel>.from(snapshot.data ?? const <PlayerModel>[])
            ..sort((a, b) => a.rank.compareTo(b.rank));
          final top = roster.take(5).toList();
          if (top.isEmpty) {
            return Align(
              alignment: Alignment.centerLeft,
              child: Text('Nessun giocatore in rosa', style: TextStyle(color: Colors.grey.shade500)),
            );
          }
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: top.length,
            itemBuilder: (context, index) => _playerCard(top[index]),
          );
        },
      ),
    );
  }

  Widget _playerCard(PlayerModel p) {
    final grey = AppColors.voteColorFor(null); // SV = senza voto
    return Container(
      width: 110,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
            backgroundImage: p.avatarUrl.isNotEmpty ? NetworkImage(p.avatarUrl) : null,
            child: p.avatarUrl.isEmpty ? const Icon(Icons.person, color: AppColors.electricBlue) : null,
          ),
          const SizedBox(height: 8),
          Text(p.nome, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87), overflow: TextOverflow.ellipsis, maxLines: 1),
          Text('${p.categoria}ª Cat', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: grey.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
            child: Text('SV', style: TextStyle(color: grey, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Collegare i widget in home e rimuovere i metodi mock**

In `lib/features/home/home_dashboard.dart`:
- aggiungere gli import:
```dart
import 'widgets/rank_info_card.dart';
import 'widgets/last_matchday_card.dart';
import 'widgets/top_players_slider.dart';
```
- nella `Row` posizione/punteggio, sostituire il primo `Expanded(child: _buildInfoCard('Posizione', '12°', ...))` con `Expanded(child: RankInfoCard(punteggio: user.punteggioTotale))` (lasciare invariato il secondo `_buildInfoCard('Punteggio', ...)`)
- sostituire `_buildLastMatchdayCard(context),` con `LastMatchdayCard(uid: user.id),` (e rimuovere il `SizedBox(height: 24)` duplicato ora gestito dal padding interno della card)
- sostituire `_buildTopPlayersSlider(),` con `TopPlayersSlider(uid: user.id),`
- eliminare i metodi `_buildLastMatchdayCard`, `_buildTopPlayersSlider`, e l'import ora inutile `import 'last_matchday_page.dart';` (spostato dentro `last_matchday_card.dart`)
- `_buildInfoCard` resta (serve ancora per "Punteggio")

- [ ] **Step 5: Verificare analisi + assenza mock**

Run: `flutter analyze lib/features/home/`
Expected: No issues found

Run: `grep -nE "12°|2g 14h 30m|\+ 75\.5|Nessun malus|Mutti L\.|Bobocica|Puppo A\.|1ª Giornata" lib/features/home/home_dashboard.dart`
Expected: nessun risultato

- [ ] **Step 6: Commit**

```bash
git add lib/features/home/
git commit -m "feat(home): rank reale, ultima giornata da score reale, top player da rosa"
```

---

### Task 6: Verifica finale end-to-end

**Goal:** Confermare che l'intera app compila, i test passano e la home non contiene più dati mock.

**Files:** (nessuna modifica; sola verifica)

**Acceptance Criteria:**
- [ ] `flutter analyze` pulito sull'intero progetto
- [ ] `flutter test` tutti verdi
- [ ] Nessuna stringa mock nella home

**Verify:** vedi Steps

**Steps:**

- [ ] **Step 1: Analisi statica completa**

Run: `flutter analyze`
Expected: No issues found

- [ ] **Step 2: Test suite**

Run: `flutter test`
Expected: All tests passed

- [ ] **Step 3: Grep anti-mock**

Run: `grep -rnE "12°|2g 14h 30m|\+ 75\.5|Nessun malus|Mutti L\.|Bobocica|Puppo A\." lib/features/home/`
Expected: nessun risultato

- [ ] **Step 4 (manuale, con Gabriele): prova visiva sull'emulatore**

Con l'emulatore avviato e almeno una giornata `programmata` futura nella collection `fantagiornate`:
- home mostra `Nª Giornata`, countdown che scala, scadenza formattata
- svuotando `fantagiornate` → card "Calendario in arrivo"
- senza documenti in `users/{uid}/scores` → card Ultima Giornata assente
- rosa popolata → Top Player reali con badge grigio SV

---

## Note di verifica end-to-end complessiva

1. `flutter analyze` + `flutter test` verdi (Task 6).
2. Prova manuale sull'emulatore dopo l'import del calendario dal repo admin (Task 6 Step 4).
3. La dipendenza del timer dal calendario è il cuore: verificare che modificando `deadline`/`stato` in Firestore la card reagisca (countdown, stato schierabile, empty state).
