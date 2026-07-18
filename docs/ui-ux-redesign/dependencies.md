# Dipendenze — redesign UI/UX

## Package aggiunti

Nessuno.

## Valutazioni fatte

| Esigenza | Alternativa considerata | Decisione |
| --- | --- | --- |
| Design system | flutter Material 3 + ThemeData/ThemeExtension | standard Flutter sufficiente |
| Skeleton loading | package shimmer | skeleton statici custom (poche righe, nessun lock-in, niente animazione decorativa) |
| Tipografia | google_fonts (Inter) | font di sistema: zero peso, zero fetch runtime su web |
| Layout responsive | responsive_framework | breakpoint semantici propri (3 soglie, un file) |
| Avatar con fallback | cached_network_image | `Image.network` + errorBuilder custom; caching HTTP del browser su web, cache Flutter su mobile — sufficiente per avatar 40px |

Regola mantenuta: nessuna dipendenza senza vantaggio concreto e documentato.
