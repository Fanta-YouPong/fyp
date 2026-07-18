# Baseline — Redesign UI/UX FantaYouPong (`fyp`)

Data: 2026-07-17

## Isolamento Git

| Voce | Valore |
| --- | --- |
| Worktree Claude Code | `C:/Users/gabri/FYPUSer/fyp-claude-ui` |
| Branch Claude Code | `feature/claude-professional-ui-ux-redesign` |
| Commit iniziale (base) | `457ca2ca8fe36e5b9bebd4e778c131914ddba34d` — `refactor(home): card giornata unificata sulla finestra di schieramento` |
| Base condivisa | il commit iniziale coincide con `main` e `origin/main` |
| Working tree Claude all'avvio | pulita (nessuna modifica preesistente) |

### Worktree rilevati (non toccati)

1. `C:/Users/gabri/FYPUSer/fyp` — worktree principale, **HEAD detached** a `457ca2c`. Contiene il file non tracciato `errori.txt`: registrato come stato esterno, **non** copiato né incluso nel redesign.
2. `C:/Users/gabri/FYPUSer/fyp/.claude/worktrees/formazione-ux` — branch `claude/unifica-finestra-card`, stesso commit `457ca2c`. Potenzialmente in uso da un'altra sessione (Codex o precedente): **non** modificato, **non** rimosso.
3. `C:/Users/gabri/FYPUSer/fyp-claude-ui` — worktree dedicato a Claude Code (questo).

Branch locali esistenti non usati da questo lavoro: `claude/buongiorno-d53494`, `claude/formazione-ux`, `claude/unifica-finestra-card`, `claude/unifica-score-colors`, `main`.

Conferme:

- nessun file esterno al worktree Claude è stato modificato;
- il branch della directory originale non è stato cambiato;
- nessun merge/rebase/cherry-pick da altri branch;
- la sessione è stata avviata da un worktree del repository `gestfyp` (`C:/Users/gabri/FYP2.0/gestfyp/.claude/worktrees/remote-control-1d3aed`, branch `claude/remote-control-1d3aed`): usato solo come punto di partenza della shell, nessun file toccato.

## Ambiente

| Voce | Valore |
| --- | --- |
| OS | Windows 11 Home 64-bit, 25H2 (build 10.0.26200), locale it-IT |
| Shell | Git Bash (POSIX) + PowerShell 7 |
| Flutter | 3.44.1 stable (revision `924134a44c`, 2026-05-29) |
| Dart | 3.12.1 stable |
| DevTools | 2.57.0 |
| Android toolchain | OK, Android SDK 36.1.0 |
| Visual Studio (Windows desktop) | incompleto (Build Tools 2019) — irrilevante: target del progetto sono mobile e web |
| iOS | non disponibile su Windows — limite d'ambiente, non errore del progetto |

### Dispositivi disponibili

- Windows (desktop) — non target
- Chrome (web) 150
- Edge (web) 150
- **Nessun dispositivo Android fisico collegato** al momento della baseline → nessun rischio di conflitto con Codex sul device. Il redesign userà Flutter Web, widget test e build APK senza installazione.

## Stato iniziale del progetto

- `flutter pub get`: OK (25 package con versioni più recenti bloccate dai constraint — preesistente, non modificato).
- `flutter analyze`: **No issues found** (9.1s).
- `flutter test`: **69/69 passati** (include `schieramento_window_test.dart` e `score_colors_test.dart`).
- Errori/warning preesistenti: nessuno.
- Test preesistenti falliti: nessuno.

## Note operative

- La shell della sessione riparte dalla directory d'avvio: ogni comando è eseguito con `cd` esplicito in `fyp-claude-ui`.
- Il dispositivo Android fisico ha priorità Codex: nessun `flutter run` su device fisico durante questo lavoro.
- Vietati (auto-imposti): push, merge, rebase, cherry-pick, reset --hard, clean, stash sulla directory originale, rimozione worktree, commit senza autorizzazione.
