# Inventario asset

Stati: **bozza** (in repo, non approvato) · **approvato** (dal titolare, non
ancora caricato) · **live** (caricato e pubblicato) · **da produrre**.
Misure verificate rileggendo i file (`make_assets.py`, `frame_screenshots.py`,
`check_listing.py`) il 16/10/2026. Nulla è live.

## 1 · Testi

Percorsi relativi a `docs/store-growth/listing/`.

| Nome | Percorso | Scopo | Store | Misura verificata | Stato | Approvazione | Variante |
|---|---|---|---|---|---|---|---|
| Nome app | `app-store/name.txt` | ricerca + identità | Apple | 26/30 | bozza | serve | principale |
| Sottotitolo | `app-store/subtitle.txt` | ricerca + promessa | Apple | 24/30 | bozza | serve | principale |
| Keyword | `app-store/keywords.txt` | ricerca | Apple | 98/100 byte | bozza | serve | principale |
| Testo promozionale | `app-store/promotional_text.txt` | stagione in corso | Apple | 148/170 | bozza | serve | principale |
| Descrizione | `app-store/description.txt` | conversione | Apple | 1662/4000 | bozza | serve | principale |
| Promo CPP Agonisti | `app-store/cpp-agonisti/promotional_text.txt` | CPP | Apple | 146/170 | bozza | serve | CPP |
| Promo CPP Società | `app-store/cpp-societa/promotional_text.txt` | CPP | Apple | 136/170 | bozza | serve | CPP |
| Promo CPP Leghe | `app-store/cpp-leghe/promotional_text.txt` | CPP | Apple | 146/170 | bozza | serve | CPP |
| Evento E1 | `app-store/events/e1-aggiornamento-2-1-2/` | riattivazione | Apple | 22/30 · 41/50 · 112/120 | bozza | serve | evento |
| Evento E2 | `app-store/events/e2-torneo-categoria-g6/` | giornata pronostici | Apple | 28/30 · 32/50 · 113/120 | bozza, **needs info** | serve | evento |
| Evento E3 | `app-store/events/e3-torneo-456-g9/` | giornata pronostici | Apple | 28/30 · 34/50 · 111/120 | bozza, **needs info** | serve | evento |
| Titolo | `google-play/title.txt` | ricerca + identità | Play | 26/30 | bozza | serve | principale |
| Descrizione breve | `google-play/short_description.txt` | conversione + ricerca | Play | 78/80 | bozza | serve | principale (controllo X3) |
| Descrizione completa | `google-play/full_description.txt` | ricerca + conversione | Play | 1818/4000 | bozza | serve | principale |
| Scheda Agonisti | `google-play/cpp-agonisti/` | scheda personalizzata | Play | 26/30 · 68/80 | bozza | serve | personalizzata |
| Scheda Società | `google-play/cpp-societa/` | scheda personalizzata | Play | 26/30 · 72/80 | bozza | serve | personalizzata |
| Scheda Leghe | `google-play/cpp-leghe/` | scheda personalizzata | Play | 26/30 · 71/80 | bozza | serve | personalizzata |
| Note 2.1.2 | `docs/release/2.1.2-bozza.md` §3 | novità versione | entrambi | 433/500 | bozza | serve | — |

## 2 · Grafiche

Percorsi relativi a `docs/store-growth/assets/`.

| Nome | Percorso | Scopo | Store | Misura verificata | Stato | Approvazione | Variante |
|---|---|---|---|---|---|---|---|
| Feature graphic | `google-play/feature-graphic.png` | testata della scheda | Play | 1024×500 PNG RGB, 81 KB | bozza | serve | principale |
| E1 card | `app-store/events/e1-card-1920x1080.png` | card evento | Apple | 1920×1080 RGB | bozza | serve | — |
| E1 dettaglio | `app-store/events/e1-detail-1080x1920.png` | pagina evento | Apple | 1080×1920 RGB | bozza | serve | — |
| E2 card | `app-store/events/e2-card-1920x1080.png` | card evento | Apple (+ Play Promotional Content) | 1920×1080 RGB | bozza | serve | — |
| E2 dettaglio | `app-store/events/e2-detail-1080x1920.png` | pagina evento | Apple | 1080×1920 RGB | bozza | serve | — |
| E3 card | `app-store/events/e3-card-1920x1080.png` | card evento | Apple (+ Play Promotional Content) | 1920×1080 RGB | bozza | serve | — |
| E3 dettaglio | `app-store/events/e3-detail-1080x1920.png` | pagina evento | Apple | 1080×1920 RGB | bozza | serve | — |
| Screenshot 1-6 | `screenshots/{apple-6.9,apple-6.5,play}/` | conversione | entrambi | 1320×2868 · 1284×2778 · 1080×1920 (dallo script) | **da produrre**: servono le catture dal device | serve | sequenza X1 |
| Icona store 512 | — | Play | Play | 512×512 | **da verificare** in console: deve restare l'icona del binario | — | — |

Le grafiche usano solo logo (`assets/logo.png`), font del tema (Manrope,
Archivo) e colori del marchio (`brandDark` #042E65, `brandBlue` #0F64A6,
rosso #E11D48). Rigenerabili con `python3 tool/store_growth/make_assets.py`.

## 3 · Come si aggiorna

Cambia lo stato di una riga solo chi fa l'azione: «approvato» quando il
titolare lo scrive in DECISIONS.md; «live» quando è pubblicato in console,
con la data.
