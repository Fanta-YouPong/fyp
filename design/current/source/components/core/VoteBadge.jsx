import React from 'react';

/** REGOLA DI GIOCO: soglie della scala voti. Un solo posto, qui. */
export function voteBand(value) {
  if (value === null || value === undefined) return 'sv';
  if (value <= 4) return 'red';
  if (value < 6) return 'orange';
  if (value < 8) return 'amber';
  if (value < 10) return 'green';
  return 'dark-green';
}

/** Voto formattato all'italiana: virgola decimale, S.V. per «mai sceso in campo a voto». */
export function formatVote(value) {
  if (value === null || value === undefined) return 'S.V.';
  return value.toFixed(1).replace('.', ',');
}

/** I quattro contesti in cui il design approvato usa la pastiglia. */
export const VOTE_BADGE_VARIANTS = ['pagella', 'riga', 'verdetto', 'dettaglio'];

/**
 * Pastiglia del voto: tinta al bordo, fondo tenue alla superficie, inchiostro
 * alla cifra.
 *
 * Le varianti sono CONTESTI, non taglie. Nel design approvato il corpo del
 * numero non cresce col riquadro — la pagella e' piu' stretta (46) con la cifra
 * piu' grande (17), la riga e' piu' larga (48) con la cifra piu' piccola (16) —
 * quindi una scala `sm/md/lg` prometterebbe un ordine che non esiste e farebbe
 * scegliere la misura sbagliata a chi crede di rimpicciolire.
 *
 * Geometrie e raggi vengono da `tokens/components.css`: sono metriche del
 * componente, non token globali. `--fyp-radius-xs` (6) resta il raggio dei chip
 * di etichetta e non e' quello della pastiglia.
 */
export function VoteBadge({ value = null, variant = 'riga', votoPolitico = false, style, ...rest }) {
  const v = VOTE_BADGE_VARIANTS.includes(variant) ? variant : 'riga';

  // Il voto politico e' neutro per SEMANTICA, non per valore: la banda non passa
  // dalle soglie perche' non e' un voto guadagnato. Non si deduce dal numero —
  // un `value === 4` qui sarebbe la regola di gioco cablata nella UI, che
  // smetterebbe di valere il giorno in cui il regolamento cambia il valore.
  const band = votoPolitico ? 'sv' : voteBand(value);

  // S.V. nella riga e' l'unica combinazione S.V. del design approvato: stessa
  // scatola, cifra 14 invece di 16, cifre tabulari tolte (su "S.V." non c'e'
  // nulla da allineare). Non si estende per analogia alle altre varianti.
  const svDiRiga = value === null || value === undefined ? v === 'riga' : false;

  return (
    <span
      style={{
        boxSizing: 'border-box',
        display: 'inline-flex',
        alignItems: 'center',
        justifyContent: 'center',
        minWidth: `var(--fyp-vote-pill-${v}-minw)`,
        height: `var(--fyp-vote-pill-${v}-h)`,
        borderRadius: `var(--fyp-vote-pill-${v}-radius)`,
        background: `var(--fyp-vote-${band}-soft)`,
        border: `var(--fyp-stroke-hairline) solid var(--fyp-vote-${band})`,
        color: `var(--fyp-vote-${band}-ink)`,
        fontFamily: 'var(--fyp-font-num)',
        fontWeight: 'var(--fyp-num-weight)',
        fontSize: svDiRiga
          ? 'var(--fyp-vote-pill-riga-sv-size)'
          : `var(--fyp-vote-pill-${v}-size)`,
        lineHeight: 1,
        fontFeatureSettings: svDiRiga ? 'normal' : 'var(--fyp-num-features)',
        ...style,
      }}
      {...rest}
    >
      {formatVote(value)}
    </span>
  );
}
