# Manifest v3.2 — verifica indipendente

## Verdetto

**PASS / GO sul manifest.** Un revisore può determinare esattamente i byte approvati e ricostruire gli artefatti senza usare il working tree.

## Catena verificata

| Ruolo | Valore dichiarato | Valore verificato | Esito |
| --- | --- | --- | --- |
| commit contenuti | `5c748b2c58add3b849da93a8afabb51bcc7a55ed` | identico | PASS |
| commit contenitore | `e00733043eed6cdc62993dc8cf0eeea176cf738d` | identico; parent=contenuti | PASS |
| commit checksum/HEAD | `22d18a08c2a8e27f19eda3c22f32d2b45b3eb700` | identico; parent=contenitore | PASS |
| blob manifest | `802e0522a742b1aa9e5a4d64d4b7a14362e178f7` | identico | PASS |
| SHA-256 canonico | `c781f22c8d3b74eb1d7bcaa67b5f2056a18867d6f2eb739b01f6ad6964a2b6d7` | identico | PASS |

Comando equivalente eseguito sui byte Git:

```text
git cat-file blob e00733043eed6cdc62993dc8cf0eeea176cf738d:planning/snapshot_manifest_v3_2.json | sha256sum
c781f22c8d3b74eb1d7bcaa67b5f2056a18867d6f2eb739b01f6ad6964a2b6d7
```

## Entry e portabilità

- Entry totali: 33, di cui 28 `gestfyp` e 5 `fyp`.
- Ogni path è relativo, usa separatori `/` ed è privo di drive, backslash o `..`.
- Ogni entry indica distintamente repository, commit, path, blob OID e SHA-256.
- Tutti i blob sono stati letti con `git cat-file`; OID e SHA-256 sono stati ricalcolati indipendentemente: zero mismatch.
- Il builder usa il working tree soltanto per segnalare una possibile divergenza; hash e blob canonici derivano da Git.
- Il sidecar dichiara commit contenitore, blob e SHA-256 ed è coerente.

## Compatibilità v3.1

`planning/snapshot_manifest_v3_1.json` e il relativo sidecar sono byte-identici fra la baseline v3.1 e HEAD v3.2. Il SHA-256 canonico v3.1 resta:

```text
81e69e97b085fae83ddd04fda10ce62ebfe8a14664f5eebe0b1c3b10cffa58c0
```

## Autoreferenzialità

La separazione contenuti→contenitore→checksum è documentata e riproducibile; il manifest non tenta di includere il proprio hash nello stesso commit dei contenuti. Non costituisce finding.

