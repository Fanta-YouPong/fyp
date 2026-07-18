# Design system FantaYouPong

Fonte unica di verità visiva. Nessuna dipendenza esterna: Material 3 + token.

## Struttura

```
lib/core/theme/
  app_colors.dart   # token colore semantici (brand storico #042E65 / #0F64A6)
  app_tokens.dart   # AppSpacing, AppRadius, AppBreakpoints, AppLayout
  app_theme.dart    # buildAppTheme(): ColorScheme + TextTheme + component themes
  score_colors.dart # scoreColor() — scala voti UFFICIALE (regola di gioco, intoccabile)
lib/core/layout/
  responsive.dart   # AppSize (compact/medium/expanded), context.appSize, ContentWidth
lib/core/widgets/   # componenti condivisi
lib/core/utils/
  error_messages.dart # friendlyError()
```

## Token colore (`AppColors`)

| Ruolo | Token | Valore |
| --- | --- | --- |
| Brand ink (titoli, numeri, superfici di enfasi) | `brandDark` | `#042E65` |
| Azione (bottoni, link, focus) | `brandBlue` | `#0F64A6` |
| Azione pressed | `brandBlueDark` | `#0A4A7E` |
| Evidenza leggera / selected soft | `brandBlueSoft` | `#E8F1F8` |
| Background pagina | `background` | `#F8FAFC` |
| Superficie card | `surface` | `#FFFFFF` |
| Superficie attenuata / skeleton | `surfaceDim` | `#F1F5F9` |
| Bordi e divider | `border` / `divider` | `#E2E8F0` |
| Testo primario | `textPrimary` | `#0F172A` |
| Testo secondario (AA su bianco) | `textSecondary` | `#475569` |
| Testo disabilitato | `textDisabled` | `#94A3B8` |
| Successo / selezione | `success`+`successSoft`, `selected` | `#15803D` / `#EAF6EF` |
| Attenzione | `warning`+`warningSoft` | `#B45309` / `#FDF4E7` |
| Errore / distruttivo | `error`+`errorSoft` | `#E11D48` / `#FDEDF1` |
| Info | `info`+`infoSoft` | = brandBlue |
| Podio 1°/2°/3° | `gold`/`silver`/`bronze` (+Soft) | `#B45309`/`#64748B`/`#92400E` |
| Fasce voto | `voteRed…voteGrey` | INVARIATE (regola di gioco) |

Regola: nei widget SOLO token o `Theme.of(context)`; nessun colore letterale.
Dark mode futura: si ridefiniscono i token/ColorScheme, non le schermate.

## Tipografia (`TextTheme`, font di sistema)

| Ruolo | Stile | Uso |
| --- | --- | --- |
| `displaySmall` | 32/w800 tabular | numeri chiave (metriche) |
| `headlineMedium` | 24/w800 | titolo pagina fuori AppBar |
| `headlineSmall` | 20/w700 | titoli dialog |
| `titleLarge` | 18/w700 brandDark | titolo AppBar |
| `titleMedium` | 16/w700 | titoli card/sezione |
| `titleSmall` | 14-15/w700 | nomi giocatore, titoli banner |
| `bodyLarge/Medium` | 16/14 w400 | testo |
| `bodySmall` | 13 w400 textSecondary | metadati (mai per contenuti primari) |
| `labelLarge` | 15/w700 | bottoni |
| `labelMedium/Small` | 13/12 w600 | etichette sezione, caption |

Regole: sentence case (mai TUTTO MAIUSCOLO), niente emoji, numeri importanti
con `FontFeature.tabularFigures()`.

## Spazi, raggi, layout (`app_tokens.dart`)

- Spacing: 4 / 8 / 12 / 16 / 24 / 32 (`AppSpacing.xs…xxl`).
- Radius: 8 badge/chip · 12 bottoni/input/righe · 16 card · 20 sheet.
- Breakpoint: `<600` compact · `600–1023` medium · `≥1024` expanded.
- Max width contenuto: 720 (medium) · 1080 (expanded) · form 440.
- Target touch minimo: 48dp (`AppLayout.minTouchTarget`).

## Navigazione responsive

`ScaffoldWithNavBar`: NavigationBar in basso (compact) / NavigationRail con
logo (medium, estesa su expanded). Stessa lista di destinazioni, icone
outlined/rounded coerenti (Squadra = `groups`, NON il pallone da calcio).
Ogni pagina avvolge il body in `ContentWidth`.

## Componenti condivisi (`lib/core/widgets/`)

| Componente | Uso |
| --- | --- |
| `PlayerTile` | riga giocatore unificata (squadra/mercato/classifica): orderIndex, selected, `disabledReason` (il blocco spiega sempre il motivo), showPrice, showAverage, trailing actions |
| `VoteBadge` | punteggio con scala ufficiale; null ⇒ SV; `caption:` per "Media"; semantica esplicita |
| `PlayerAvatarCircle` | avatar con fallback iniziali (niente errori di rete a video) |
| `CountersHeader` | pannello contatori su navy (selettore formazione, mercato); completamento = icona+colore |
| `SectionHeader` | titolo sezione + conteggio (verde a completamento) |
| `StatusBanner` | banner success/warning/error/info con azione |
| `MetricCard` | metrica dashboard (valore display + label), focusabile |
| `EmptyState` / `ErrorState` | stati vuoto/errore standard con CTA/retry |
| `SkeletonBox/PlayerTile/List` | loading strutturale statico (no shimmer) |
| `showAppSnack` | snackbar semantiche (success/error/info) |
| `showConfirmDialog` | conferme standard, variante destructive |
| `CustomTextField` | input form con helperText e toggle password |
| `AuthScaffold` + `AuthErrorBanner` | impalcatura pagine auth |

Feature-specific: `DeadlineBanner`, `LineupLockBadge`, `AddCta` (team);
`AuthScaffold` (auth). I widget di dominio stanno nella feature, i primitivi
in core.

## Regole d'uso

1. Stati espliciti ovunque: loading (skeleton), empty, error (retry), success,
   disabled CON motivo.
2. Il colore non è mai l'unico segnale (icona o testo sempre presenti).
3. Errori all'utente solo via `friendlyError()`.
4. Stream Firestore creati una volta sola, mai in `build`.
5. Niente business logic nei widget: vincoli da `FypRules`, finestra da
   `FinestraBuilder`.
6. Animazioni solo funzionali, ≤250ms.
