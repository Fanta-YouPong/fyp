# Leaderboard: Modal Dettaglio Squadra + Rimozione Mock Generator — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers-extended-cc:subagent-driven-development (recommended) or superpowers-extended-cc:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sostituire la navigazione a pagina intera del dettaglio squadra con una bottom sheet modale draggabile (Material 3), con voto del giocatore come elemento visivo dominante (badge pill colorato per fascia) e prezzo de-enfatizzato; rimuovere completamente la funzionalità di generazione dei 55 utenti mock.

**Architecture:** Si mantiene l'architettura esistente (Bloc + Service). `UserDetailBloc` e `LineupService` restano invariati: cambia solo il layer di presentazione (nuovo file `user_detail_sheet.dart` al posto di `user_detail_page.dart`). I colori semantici dei voti e la funzione di mappatura fascia→colore vengono aggiunti ad `AppColors` (unico punto del tema), testati in unità.

**Tech Stack:** Flutter, flutter_bloc, go_router (invariato), Firebase (invariato). Palette Tailwind coerente con i colori esistenti (electricBlue=blue-700, rubberRed=rose-600, metallicGold=amber-400).

**Decisioni approvate dall'utente (2026-07-05):**
1. Fonte del voto = `PlayerModel.punteggioMedio` (già caricato, zero query extra). `punteggioMedio == 0` ⇒ SV.
2. Modal = `showModalBottomSheet` + `DraggableScrollableSheet` (apre a 75%, espandibile a 95%).
3. Colori voto = nuove costanti semantiche in `AppColors` (palette Tailwind).

**Assunzione dichiarata (caso limite):** voto > 10 (possibile con bonus) ⇒ verde scuro, stessa fascia di voto = 10.

---

### Task 1: Colori semantici dei voti in AppColors (con test)

**Goal:** Aggiungere ad `AppColors` le costanti colore per le fasce di voto e la funzione pura `voteColorFor(double?)`, con unit test che coprono tutti i casi limite.

**Files:**
- Modify: `lib/core/theme/app_colors.dart`
- Test: `test/vote_color_test.dart` (Create)

**Acceptance Criteria:**
- [ ] `AppColors` espone `voteRed`, `voteOrange`, `voteYellow`, `voteGreen`, `voteDarkGreen`, `voteGrey` come `static const Color`
- [ ] `AppColors.voteColorFor(double?)` implementa: null→grigio, ≤4→rosso, (4,6)→arancione, [6,8)→giallo, [8,10)→verde, ≥10→verde scuro
- [ ] Test unitari passano per tutti i confini di fascia (4.0, 6.0, 8.0, 10.0) e per SV

**Verify:** `flutter test test/vote_color_test.dart` → tutti i test PASS

**Steps:**

- [ ] **Step 1: Scrivere i test (falliranno: le API non esistono ancora)**

Creare `test/vote_color_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/theme/app_colors.dart';

void main() {
  group('AppColors.voteColorFor', () {
    test('SV (null) → grigio', () {
      expect(AppColors.voteColorFor(null), AppColors.voteGrey);
    });

    test('voto <= 4 → rosso (inclusi 0 e il confine 4.0)', () {
      expect(AppColors.voteColorFor(0), AppColors.voteRed);
      expect(AppColors.voteColorFor(2.5), AppColors.voteRed);
      expect(AppColors.voteColorFor(4.0), AppColors.voteRed);
    });

    test('4 < voto < 6 → arancione', () {
      expect(AppColors.voteColorFor(4.1), AppColors.voteOrange);
      expect(AppColors.voteColorFor(5.9), AppColors.voteOrange);
    });

    test('6 <= voto < 8 → giallo', () {
      expect(AppColors.voteColorFor(6.0), AppColors.voteYellow);
      expect(AppColors.voteColorFor(7.9), AppColors.voteYellow);
    });

    test('8 <= voto < 10 → verde', () {
      expect(AppColors.voteColorFor(8.0), AppColors.voteGreen);
      expect(AppColors.voteColorFor(9.9), AppColors.voteGreen);
    });

    test('voto >= 10 → verde scuro (i bonus possono superare il 10)', () {
      expect(AppColors.voteColorFor(10.0), AppColors.voteDarkGreen);
      expect(AppColors.voteColorFor(12.5), AppColors.voteDarkGreen);
    });
  });
}
```

- [ ] **Step 2: Eseguire i test per verificarne il fallimento**

Run: `flutter test test/vote_color_test.dart`
Expected: FAIL — `voteColorFor` / `voteGrey` non definiti

- [ ] **Step 3: Implementare in `lib/core/theme/app_colors.dart`**

Aggiungere dentro la classe `AppColors`, dopo `metallicGold`:

```dart
  // Colori semantici per le fasce di voto (palette Tailwind, coerente con
  // electricBlue=blue-700, rubberRed=rose-600, metallicGold=amber-400).
  static const Color voteRed = rubberRed;               // voto <= 4
  static const Color voteOrange = Color(0xFFEA580C);    // 4 < voto < 6  (orange-600)
  static const Color voteYellow = Color(0xFFD97706);    // 6 <= voto < 8 (amber-600, leggibile su sfondo chiaro)
  static const Color voteGreen = Color(0xFF16A34A);     // 8 <= voto < 10 (green-600)
  static const Color voteDarkGreen = Color(0xFF166534); // voto >= 10    (green-800)
  static const Color voteGrey = Color(0xFF64748B);      // SV            (slate-500)

  /// Colore della fascia di voto. [voto] null ⇒ SV (senza voto).
  /// Voti oltre il 10 (bonus) ricadono nella fascia del 10 (verde scuro).
  static Color voteColorFor(double? voto) {
    if (voto == null) return voteGrey;
    if (voto <= 4) return voteRed;
    if (voto < 6) return voteOrange;
    if (voto < 8) return voteYellow;
    if (voto < 10) return voteGreen;
    return voteDarkGreen;
  }
```

- [ ] **Step 4: Eseguire i test per verificare il pass**

Run: `flutter test test/vote_color_test.dart`
Expected: PASS (6 test)

- [ ] **Step 5: Commit**

```bash
git add lib/core/theme/app_colors.dart test/vote_color_test.dart
git commit -m "feat(theme): add semantic vote colors and voteColorFor mapping with tests"
```

---

### Task 2: Bottom sheet dettaglio squadra al posto della pagina

**Goal:** Creare `user_detail_sheet.dart` (bottom sheet draggabile con header squadra, sezioni Titolari/Panchina/Riserve, badge voto dominante e prezzo de-enfatizzato), collegarla al tap sulla card della classifica ed eliminare `user_detail_page.dart`.

**Files:**
- Create: `lib/features/leaderboard/user_detail_sheet.dart`
- Modify: `lib/features/leaderboard/leaderboard_page.dart:11` (import), `:176` (onTap)
- Delete: `lib/features/leaderboard/user_detail_page.dart`

**Acceptance Criteria:**
- [ ] Il tap su una card della classifica apre una bottom sheet (slide-up Material) invece di una pagina
- [ ] La sheet apre al 75%, è trascinabile fino al 95%, ha drag handle e angoli arrotondati (24)
- [ ] Header: teamName, "Mister: username", punteggio totale (dati già disponibili, nessuna query extra)
- [ ] Ogni riga giocatore mostra: nome, categoria, sesso, e il badge voto come elemento più evidente
- [ ] Badge voto: pill con sfondo tinto (alpha 0.12), bordo tinto, testo bold 18 nel colore di fascia via `AppColors.voteColorFor`; "SV" quando `punteggioMedio == 0`
- [ ] Prezzo de-enfatizzato: accorpato alla riga metadati ("Cat: 2ª M · 14 CR"), grigio, fontSize 12, peso normale
- [ ] Stati Loading/Error/roster vuoto gestiti come nella vecchia pagina
- [ ] `user_detail_page.dart` eliminato; `UserDetailBloc`/`LineupService` invariati
- [ ] `flutter analyze` senza nuovi warning

**Verify:** `flutter analyze` → No issues found; `flutter test` → PASS

**Steps:**

- [ ] **Step 1: Creare `lib/features/leaderboard/user_detail_sheet.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/models/user_model.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';
import '../team/services/lineup_service.dart';
import 'bloc/user_detail_bloc.dart';
import 'bloc/user_detail_event.dart';
import 'bloc/user_detail_state.dart';

/// Apre il dettaglio squadra in una bottom sheet modale draggabile
/// (Material 3), al posto della vecchia navigazione a pagina intera.
Future<void> showUserDetailSheet(BuildContext context, UserModel user) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BlocProvider(
      create: (_) => UserDetailBloc(LineupService())..add(LoadUserDetail(user.id)),
      child: UserDetailSheet(user: user),
    ),
  );
}

class UserDetailSheet extends StatelessWidget {
  final UserModel user;

  const UserDetailSheet({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Drag handle (Material 3)
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              _SheetHeader(user: user),
              Expanded(
                child: BlocBuilder<UserDetailBloc, UserDetailState>(
                  builder: (context, state) {
                    if (state is UserDetailLoading) {
                      return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
                    }

                    if (state is UserDetailError) {
                      return Center(
                        child: Text('Errore: ${state.message}', style: const TextStyle(color: AppColors.rubberRed)),
                      );
                    }

                    if (state is UserDetailLoaded) {
                      final draft = state.draft;

                      if (draft.roster.isEmpty) {
                        return Center(
                          child: Text(
                            'Questa squadra non ha ancora completato il mercato.',
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        );
                      }

                      // Se ha completato il mercato ma non ha inserito la formazione,
                      // tutti i giocatori figureranno in automatico come "riserve".
                      return ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.only(bottom: 24.0),
                        children: [
                          _buildPlayerSection('Titolari (11)', draft.titolari),
                          _buildPlayerSection('Panchina (in ordine di subentro)', draft.panchina, showOrder: true),
                          _buildPlayerSection(
                            draft.titolari.isEmpty ? 'Rosa Completa' : 'Riserve (Non convocati)',
                            draft.riserve,
                          ),
                        ],
                      );
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlayerSection(String title, List<PlayerModel> players, {bool showOrder = false}) {
    if (players.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        ...players.asMap().entries.map((entry) {
          final index = entry.key;
          final player = entry.value;
          return _PlayerCard(player: player, order: showOrder ? index + 1 : null);
        }),
      ],
    );
  }
}

// Header con i dati già disponibili dalla classifica (nessuna query extra).
class _SheetHeader extends StatelessWidget {
  final UserModel user;

  const _SheetHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          const Icon(Icons.account_circle_rounded, size: 48, color: AppColors.electricBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.teamName,
                  style: const TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.w900),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text('Mister: ${user.username}', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                user.punteggioTotale.toStringAsFixed(1),
                style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900, fontSize: 20),
              ),
              Text('PT', style: TextStyle(color: Colors.grey.shade500, fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}

// Card giocatore: gerarchia visiva con il voto dominante e prezzo de-enfatizzato.
class _PlayerCard extends StatelessWidget {
  final PlayerModel player;
  final int? order;

  const _PlayerCard({required this.player, this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8.0, left: 16.0, right: 16.0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          if (order != null) ...[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                shape: BoxShape.circle,
              ),
              child: Text('$order', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(width: 12),
          ],
          CircleAvatar(
            backgroundImage: NetworkImage(player.avatarUrl),
            backgroundColor: AppColors.electricBlue.withValues(alpha: 0.1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.nome, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                // Prezzo de-enfatizzato: accorpato ai metadati, piccolo e grigio.
                Text(
                  'Cat: ${player.categoria}ª ${player.sesso} · ${player.prezzo} CR',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _VoteBadge(voto: player.punteggioMedio > 0 ? player.punteggioMedio : null),
        ],
      ),
    );
  }
}

/// Badge "pill" del voto: l'elemento visivamente dominante della card.
/// [voto] null ⇒ SV (senza voto).
class _VoteBadge extends StatelessWidget {
  final double? voto;

  const _VoteBadge({required this.voto});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.voteColorFor(voto);
    final label = voto == null ? 'SV' : voto.toStringAsFixed(1);

    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Text(
        label,
        semanticsLabel: voto == null ? 'Senza voto' : 'Voto $label',
        style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18),
      ),
    );
  }
}
```

- [ ] **Step 2: Collegare la sheet in `lib/features/leaderboard/leaderboard_page.dart`**

Sostituire l'import (riga 11):

```dart
// PRIMA:
import 'user_detail_page.dart';
// DOPO:
import 'user_detail_sheet.dart';
```

Sostituire l'onTap (riga 176):

```dart
// PRIMA:
onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => UserDetailPage(user: user))),
// DOPO:
onTap: () => showUserDetailSheet(context, user),
```

- [ ] **Step 3: Eliminare la vecchia pagina**

```bash
git rm lib/features/leaderboard/user_detail_page.dart
```

- [ ] **Step 4: Verificare analisi statica e test**

Run: `flutter analyze`
Expected: No issues found

Run: `flutter test`
Expected: tutti PASS

- [ ] **Step 5: Verifica manuale (app in esecuzione)**

Aprire la Classifica → tap su una squadra → la sheet sale dal basso al 75%, trascinabile; voti colorati per fascia; prezzo piccolo e grigio nei metadati; chiusura con swipe-down o tap sullo scrim.

- [ ] **Step 6: Commit**

```bash
git add lib/features/leaderboard/user_detail_sheet.dart lib/features/leaderboard/leaderboard_page.dart
git commit -m "feat(leaderboard): replace user detail page with draggable bottom sheet, vote-first hierarchy"
```

---

### Task 3: Rimozione della funzionalità di generazione mock

**Goal:** Eliminare ogni traccia della funzionalità che genera i 55 utenti mock (FAB, import, servizio), lasciando intatti i dati mock già presenti su Firestore e i dati mock di visualizzazione inline (home_dashboard, last_matchday_page).

**Files:**
- Modify: `lib/features/leaderboard/leaderboard_page.dart:13` (import), `:131-136` (FAB)
- Delete: `lib/core/services/mock_data_service.dart`

**Acceptance Criteria:**
- [ ] Nessun FloatingActionButton nella pagina Classifica
- [ ] `mock_data_service.dart` eliminato
- [ ] `grep -ri "MockDataService\|generateMockUsers\|mock_data_service" lib/` → zero risultati
- [ ] I mock inline di `home_dashboard.dart` e `last_matchday_page.dart` NON vengono toccati (sono dati di visualizzazione, non la feature di generazione)
- [ ] `flutter analyze` senza issues

**Verify:** `flutter analyze` → No issues found; grep senza risultati

**Steps:**

- [ ] **Step 1: Rimuovere da `leaderboard_page.dart`**

Rimuovere l'import (riga 13):

```dart
import '../../core/services/mock_data_service.dart';
```

Rimuovere il blocco FAB (righe 131-136):

```dart
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await MockDataService.generateMockUsersAndLineups();
        },
        child: const Icon(Icons.add),
      ),
```

(la parentesi di chiusura dello `Scaffold` resta: `body: ...),` seguito da `);`)

- [ ] **Step 2: Eliminare il servizio**

```bash
git rm lib/core/services/mock_data_service.dart
```

- [ ] **Step 3: Verificare l'assenza di riferimenti residui**

Run: `grep -ri "MockDataService\|generateMockUsers\|mock_data_service" lib/ test/`
Expected: nessun risultato

Run: `flutter analyze`
Expected: No issues found

- [ ] **Step 4: Commit**

```bash
git add lib/features/leaderboard/leaderboard_page.dart
git commit -m "chore(leaderboard): remove mock users generation feature (FAB and MockDataService)"
```

---

## Note tecniche dall'analisi

- **State management:** invariato (Bloc). La sheet crea il proprio `UserDetailBloc` alla apertura e lo smaltisce alla chiusura via `BlocProvider` — stesso ciclo di vita della vecchia pagina, zero rebuild extra sulla classifica sottostante.
- **Performance:** nessuna query aggiuntiva (il voto usa `punteggioMedio` già caricato). Le card sono `StatelessWidget`; la lista della classifica usa già `ListView.builder`.
- **Accessibilità:** il voto non è comunicato solo dal colore (testo numerico sempre presente + `semanticsLabel`); amber-600/orange-600 scelti al posto delle varianti chiare per garantire contrasto su sfondo chiaro.
- **Router:** `UserDetailPage` non era registrata in `app_router.dart` (era pushata imperativamente) ⇒ nessuna route da rimuovere.
- **Nessun breaking change:** modelli, servizi, bloc ed eventi invariati.
