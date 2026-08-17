# Revisione indipendente — manifest catalogo v3

## Verdetto

**NO-GO fino alla correzione del checksum esterno.** Gli artefatti elencati sono ricostruibili e i loro hash sono corretti; fallisce pero' il controllo di integrita' del manifest stesso.

## Commit e semantica

| Repository | Commit contenitore analizzato | Commit contenuti dichiarato | Parent dichiarato | Entry |
| --- | --- | --- | --- | --- |
| gestfyp | 7e62030e28e7f33745b4b43368c7915ddf7765be | ba5930ef725ea5d9e623aa6a686d76fdd62f8c94 | 2dfac5e2edcfcd4d239d59701a8533777cc1c4f0 | 21 |
| fyp | 7f4aec11ce94592ee78935ebd76a29c3fc51faf3 | 7f4aec11ce94592ee78935ebd76a29c3fc51faf3 | da4d43804d97641ea641bb09f043ccfff71f4ee2 | 5 |

Il regresso di un commit per gestfyp e' dichiarato esplicitamente: il commit contenitore 7e62030 contiene il manifest; il manifest descrive ba5930e, che contiene tutti i 21 file gestfyp elencati. fyp usa direttamente 7f4aec1. Questa distinzione e' comprensibile e non e', da sola, un finding.

## Verifica blob canonici

- Path relativi: PASS.
- Repository distinti: PASS.
- Tree dichiarati: PASS.
- Blob SHA-1, SHA-256 canonici e dimensioni: **26/26 PASS**.
- File count: 26 dichiarati e 26 ricostruiti.
- Riproducibilita' Windows/Linux/macOS degli artefatti elencati: PASS, perche' i byte provengono da `git cat-file blob`.

## Fallimento auto-checksum

- Blob manifest al commit: `9a5c20e980603a8621b5fec32b63f8d9923f9701`.
- SHA-256 dichiarato in `snapshot_manifest_v3.sha256`: `F5C7EAB3D7957960B1B92C45A1A40A75016FA54D6C39C76A980153401349CBA0`.
- SHA-256 dei byte canonici Git del manifest: `530C2F7B82297734DEDDEA6DC9A7C8BDFBA96215D8EC51DAFF75141E24998B81`.
- Esito: **MISMATCH**.

Il valore dichiarato e' compatibile con un calcolo sui byte del working tree Windows/CRLF, non con il blob Git che la documentazione promette di verificare. Il comando documentato che legge `Path(...).read_bytes()` dipende quindi dal checkout e non verifica i byte canonici.

## Ricostruibilita' effettiva

Un revisore puo' comunque determinare esattamente i byte approvati usando i due commit richiesti e i blob Git: il difetto non rende ambigui task_catalog_v3.json/csv, generatori, fixture e Forms. Rende falsa la proprieta' di auto-integrita' del pacchetto manifest e impedisce un GO senza correzione.

## Correzione richiesta

Calcolare l'hash del manifest con `git cat-file blob <commit>:planning/snapshot_manifest_v3.json` e versionare il checksum in un commit successivo la cui semantica sia documentata. Aggiungere un test che confronti il valore contro il blob Git, non contro il working tree.
