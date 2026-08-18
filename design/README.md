# Design — quale fonte comanda

## Autorità corrente

**Revision adottata da questo commit Git:** `design/current/`.

È una copia versionata delle sorgenti autoritative del Published Design System,
con il loro fingerprint. Il codice Flutter di questa revision implementa
**questa** snapshot, non «l'ultimo design».

**Upstream:** progetto Claude Design
`7b0ce218-afb1-4a91-a582-256644559b7a` — *FantaYouPong Design System*,
namespace `FantaYouPongDesignSystem_7b0ce2`. È il posto dove il design nasce ed
evolve, e si legge via `DesignSync`.

## Regola per i cambiamenti futuri

Se il DS live cambia dopo questo freeze:

> **NON implementare in silenzio i nuovi valori live.**

Prima si fa, in quest'ordine: **confronta** live contro `design/current/` →
**approva** le modifiche → **crea un nuovo freeze** → **poi** implementa.

Serve a impedire che il bersaglio si muova mentre il codice lo insegue. Un
redesign che cambia mentre lo si scrive non si finisce mai, e nessuno riesce
più a dire se una differenza è un bug o una modifica di design non registrata.

## Gerarchia

1. **Regolamento FYP + vincoli di accessibilità e piattaforma.** Vincono su
   tutto. Se il design contraddice una regola di gioco, si segue la regola e si
   annota lo scostamento.
2. **`design/current/`** — la revision adottata e congelata.
3. **Published live Claude Design System** — upstream per le modifiche future
   approvate.
4. **`docs/design-deviations.md`** — spiega perché un'implementazione approvata
   può differire dalla revision adottata. **Non è una fonte che supera il DS.**
5. **Export e reference legacy** — solo evidenza storica.
6. **Estrapolazione** — ammessa, ma sempre dichiarata come tale.

## Cosa c'è dentro `design/current/`

| File | Cosa |
|---|---|
| `source/` | 18 sorgenti autoritative: fondamenta, tipografia, metriche di componente, `VoteBadge`, regole di autorità, avviso legacy |
| `SOURCE_DIGESTS.sha256` | SHA-256 di ogni file, ordinati per path |
| `ADOPTION.json` | identità della revision + fingerprint aggregato |

La snapshot è **selettiva di proposito**: non è una copia del Design System. UI
kit, guideline complete, PNG di reference e componenti non ancora implementati
restano upstream e si leggono via `DesignSync`.

## Perché `_ds_manifest.json` non è l'artefatto di freeze

`_ds_manifest.json` è **intenzionalmente NON usato** come artefatto di adozione.

Durante DS-2 il manifest generato è rimasto stale sia dopo le scritture via
`DesignSync` sia dopo un salvataggio dalla UI di Claude Design, mentre le
sorgenti autoritative risultavano aggiornate correttamente. Non contiene
`tokens/components.css`, né le metriche di `VoteBadge`, né i token di tipografia
tecnica.

La revision adottata è quindi identificata dalla snapshot versionata delle
sorgenti e dal suo set di digest SHA-256.

> `updatedAt` del progetto **non è un identificatore di revision**: si è visto
> restare fermo dopo dieci scritture andate a buon fine, e muoversi dopo un
> salvataggio che non aveva cambiato nulla. È metadata informativa.

## `design/screenshots/` — legacy

I 48 PNG in `design/screenshots/` sono i mockup del **vecchio export**, tenuti
come evidenza storica. **Non sono stati spostati né duplicati.**

```
NOT AUTHORITATIVE FOR TYPOGRAPHY OR TEXT LAYOUT
```

Furono renderizzati **senza Manrope e Archivo**: i font di ripiego sono più
larghi e il testo sfora i contenitori. Difetti verificati:

- `03c.png` — testo **sovrapposto**;
- `06.png` — testo **troncato** e andato a capo male.

Restano utili per colore, gerarchia e struttura, dove non contraddetti dalla
revision corrente. Per qualunque misura di testo fa fede `design/current/`.
