# FantaYouPong loader — asset report

Generated as the definitive native Flutter package.

## Runtime inventory

| File | Size | Resolution | Real alpha | Non-zero alpha bounding box `(L,T,R,B)` |
|---|---:|---:|---|---|
| `fyp_ball.png` | 7.4 KiB | 96×96 | Yes | (15, 14, 81, 82) |
| `fyp_impact_lines.png` | 2.7 KiB | 128×96 | Yes | (8, 26, 111, 76) |
| `fyp_loader_fallback.png` | 113.3 KiB | 600×600 | No — opaque by design | n/a |
| `fyp_loader_geometry.json` | 2.0 KiB | n/a | n/a | n/a |
| `fyp_loader_timeline.json` | 6.8 KiB | n/a | n/a | n/a |
| `fyp_logo.png` | 352.5 KiB | 1024×1024 | Yes | (61, 34, 979, 959) |
| `fyp_paddle_back_black.png` | 79.4 KiB | 512×512 | Yes | (41, 158, 472, 355) |
| `fyp_paddle_edge.png` | 14.4 KiB | 512×512 | Yes | (54, 172, 461, 342) |
| `fyp_paddle_front_red.png` | 79.0 KiB | 512×512 | Yes | (41, 158, 472, 355) |

**Total runtime size:** 657.4 KiB (673,213 bytes).  
**Reference-only size:** 1259.7 KiB.  
**Original package supplied for analysis:** approximately 21.17 MiB.  
**Runtime reduction versus the original package:** approximately 97.0% by bytes.

## Geometry verification

- Front/back alpha difference: **0 pixels**.
- Front bounding box: **(41, 158, 472, 355)**.
- Back bounding box: **(41, 158, 472, 355)**.
- Shared canvas and pivot: **512×512**, pivot **(256, 256)** / normalized **(0.5, 0.5)**.
- Edge principal-axis check: **22.2°**; pivot-to-axis distance **0.131 px**.
- Front principal axis: **15.219°**.
- Back principal axis: **15.219°**.
- Blue-dominant anti-aliased fringe pixels after cleanup: **0 total** across paddle, ball and impact runtime assets.

## Transparency verification

All separable runtime layers contain true alpha transparency:

- front red: alpha 0–255;
- back black: alpha 0–255;
- edge: alpha 0–254;
- ball and impact lines: transparent background with anti-aliased edges;
- official logo: original RGBA source preserved pixel-identically.

`fyp_loader_fallback.png` is the only intentionally opaque image because it contains the official blue background for reduce-motion mode.

## Compression

PNG files are encoded losslessly with maximum DEFLATE compression and no embedded diagnostic metadata. The animated WebP is reference-only and uses lossy animation encoding at a visually conservative quality setting; it is not required by the app.

## Technical limits

- The edge view is a compact transition aid, not a physical 3D mesh.
- Perpendicular compression is optimized for the recommended 180–240 px paddle canvas range.
- The official logo remains 1024×1024 to preserve the supplied source exactly; it is the largest single runtime asset. An official SVG could reduce this further, but no vector source was supplied and the logo was not reconstructed.
