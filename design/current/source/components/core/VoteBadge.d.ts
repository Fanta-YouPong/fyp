/**
 * Pastiglia del voto con la scala colori ufficiale FYP.
 * `null` ⇒ **S.V.** (mai sceso in campo a voto), che non è uno zero: uno zero vero è rosso.
 *
 * Le varianti sono CONTESTI, non taglie: nel design approvato il corpo del numero
 * non cresce col riquadro (pagella 46/17, riga 48/16), quindi `sm | md | lg`
 * prometterebbe un ordine che non esiste. Geometrie in `tokens/components.css`.
 */
export type VoteBadgeVariant = 'pagella' | 'riga' | 'verdetto' | 'dettaglio';

export interface VoteBadgeProps {
  /** Voto. `null` ⇒ S.V. Le soglie sono regola di gioco: ≤4 rosso, <6 arancio, <8 ambra, <10 verde, ≥10 verde scuro. */
  value?: number | null;
  /**
   * Contesto d'uso, che determina insieme larghezza minima, altezza, raggio e corpo:
   * `pagella` 46×34 r8 c17 · `riga` 48×36 r9 c16 · `verdetto` 52×40 r9 c19 · `dettaglio` 62×42 r10 c22.
   * Sono misure ESTERNE, bordo compreso.
   */
  variant?: VoteBadgeVariant;
  /**
   * Voto politico di slot: nessun subentrante idoneo, il regolamento assegna un
   * valore d'ufficio a QUEL posto. Rende la pastiglia neutra a prescindere dal
   * numero. Arriva dal modello (`ScoreDetail.votoPolitico`), **mai** dedotto dal
   * valore: un confronto sul numero cablerebbe la regola di gioco nella UI.
   *
   * Da non confondere con il totale di GIORNATA d'ufficio, che non è un voto di
   * slot e non passa da questo componente.
   */
  votoPolitico?: boolean;
  style?: React.CSSProperties;
}
export declare function VoteBadge(props: VoteBadgeProps): JSX.Element;
/** Fascia della scala ufficiale per un valore. */
export declare function voteBand(value: number | null | undefined): string;
/** Voto formattato all'italiana (virgola decimale, `S.V.` per il valore assente). */
export declare function formatVote(value: number | null | undefined): string;
/** I quattro contesti ammessi. */
export declare const VOTE_BADGE_VARIANTS: readonly VoteBadgeVariant[];
