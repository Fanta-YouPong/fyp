Pastiglia del voto: ovunque compaia un voto o una media, è questo componente — mai un numero colorato a mano.

```jsx
<VoteBadge value={8.4} variant="riga" />
<VoteBadge value={null} variant="riga" />
<VoteBadge value={9.5} variant="verdetto" />
<VoteBadge value={4} variant="pagella" votoPolitico />
```

- **Le varianti sono contesti, non taglie.** `pagella` 46×34 r8 c17 · `riga` 48×36 r9 c16 · `verdetto` 52×40 r9 c19 · `dettaglio` 62×42 r10 c22. Non esiste `sm | md | lg`: nel design approvato il corpo del numero non cresce col riquadro (la pagella è più stretta ma con la cifra più grande), quindi una scala ordinata farebbe scegliere la misura sbagliata.
- Le misure sono **esterne, bordo compreso**, e vivono in `tokens/components.css`. Il raggio della pastiglia è 8/9/10 a seconda del contesto: **non** `--fyp-radius-xs`, che è il raggio dei chip di etichetta.
- Tre ruoli cromatici distinti per fascia: tinta (bordo), `-soft` (fondo), `-ink` (cifra). Non usare una tinta con opacità.
- Il separatore decimale è la **virgola**: `8,4`, mai `8.4`.
- `value={null}` scrive `S.V.` con i punti. Non scrivere `SV`, non scrivere `0`. Nella variante `riga` la cifra scende a 14 e perde le cifre tabulari: è l'unica combinazione S.V. che il design approvato contiene, e non va estesa alle altre varianti per analogia.
- `votoPolitico` rende la pastiglia neutra **per semantica**, non per valore. Arriva dal modello; non dedurlo da `value === 4`, o la regola di gioco finisce cablata nella UI.
- La larghezza è un minimo, non un valore fisso: `10,0` non deve allargare la riga rispetto a `7,5`.
- **Nessuna didascalia.** Le 26 pastiglie del design approvato non ne hanno nessuna: se serve dire che numero è, lo dice l'intestazione di colonna o l'etichetta accanto.
- Il **totale di giornata** (`78,5`, `67,0`, il `44` d'ufficio) **non è questo componente**: ha una semantica di colore diversa dalla scala del voto individuale. Vedi la scheda «Fonti e autorità».
- Il file esporta anche `voteBand(value)` e `formatVote(value)`, usabili **dagli altri componenti del sistema** via import relativo. Non sono raggiungibili da `window.<Namespace>` (solo i nomi con l'iniziale maiuscola lo sono): fuori dal sistema si usa il componente.
