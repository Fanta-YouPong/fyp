# Screenshot prima/dopo della 2.1.2

Ogni immagine affianca **prima** (main al 15/10/2026, `17da954`) e **dopo** (la
PR dell'intervento), a 390 px di larghezza, con testo al 100% (`_1.0x`) e al
200% (`_2.0x`).

Come sono fatte: widget test con i font dell'app (Manrope e Archivo, da
`assets/fonts/`) e dati di prova, renderizzati con `matchesGoldenFile` e
affiancati. Non sono golden del repo: non girano in CI.

**I rettangoli pieni al posto di alcune scritte non sono un difetto
dell'app.** Sono i testi senza famiglia di font esplicita (titolo della
barra in alto, etichette di alcuni pulsanti): nei test Flutter usano il
carattere segnaposto, sul telefono il font di sistema.

| File | Intervento | Schermata |
|---|---|---|
| `rosa_vuota_*` | 3 | Squadra · Rosa senza atleti |
| `oggi_rosa_*` | 4 | Oggi con la rosa incompleta |
| `mercato_chiuso_*` | 5 e 8 | Mercato chiuso, consultazione listino |
| `scheda_*` | 6 | Scheda atleta |
| `classifica_*` | 7 | Classifica generale, propria squadra all'11° posto |
| `riepilogo_*` | 8 e 10 | Squadra · riepilogo della formazione |
| `oggi_aperta_*` | 9 | Oggi a formazioni aperte, dopo la giornata 1 |
