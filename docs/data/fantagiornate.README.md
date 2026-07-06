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
