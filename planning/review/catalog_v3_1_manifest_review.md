# Delta review indipendente — manifest v3.1

## Verdetto

**GO per il manifest.** Il difetto CRLF/canonical blob della v3 è corretto.

## Catena dei commit

| Ruolo | Commit | Verifica |
| --- | --- | --- |
| Contenuti gestfyp | `26c5ed6f8a468d49c4c87c71890bba07ac5e7d94` | parent della v3.1 manifest container |
| Contenitore manifest | `32c6a87d95ef2e2839e2e15af7d3b03775b26463` | parent = commit contenuti |
| Checksum/finale | `7fd71d3a86b62226094da01144946f97e100bf27` | parent = commit contenitore |
| Contenuti fyp | `9d6ba32d5c63c9d1d685aaf7f71fb4a7fafaf3fd` | parent = baseline v3 |

La stringa fyp fornita nel brief è un prefisso univoco del commit canonico a 40 caratteri riportato sopra.

## Hash canonico

Comando eseguito in Git Bash:

```bash
git cat-file blob 32c6a87d95ef2e2839e2e15af7d3b03775b26463:planning/snapshot_manifest_v3_1.json | sha256sum
```

Risultato: `81e69e97b085fae83ddd04fda10ce62ebfe8a14664f5eebe0b1c3b10cffa58c0`, identico al valore dichiarato e al sidecar.

Blob manifest: `ab72308f1543048678a0038a64ec5c5eb0b31146` — coincide con `ab72308f1543048678a0038a64ec5c5eb0b31146`.

## Ricostruibilità

- File elencati: **28**; blob/hash non coincidenti: **0**.
- Path relativi e slash portabili: PASS.
- Repository gestfyp/fyp distinti: PASS.
- Hash calcolati con `git cat-file`, non dal working tree: PASS nel builder e nei test.
- Semantica content/container/checksum esplicita: PASS.
- Sidecar sul blob canonico committato: PASS.

Il manifest annota correttamente `working_tree_clean=false` per fyp perché il checkout contiene l'untracked preesistente `errori.txt`; ciò non altera i blob approvati.
