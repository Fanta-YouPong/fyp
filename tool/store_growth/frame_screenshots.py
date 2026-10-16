#!/usr/bin/env python3
"""Incornicia catture REALI dal device con una didascalia, nei formati store.

Le catture vanno fatte sul telefono (flavor beta, dati reali della stagione):
nell'harness dei test alcuni testi senza famiglia di font escono a blocchi, e
uno screenshot ricostruito non è ammesso dalle linee guida degli store.

Uso:
  python3 tool/store_growth/frame_screenshots.py <cartella-catture> <piano.tsv>

piano.tsv: una riga per screenshot, separata da TAB:
  file-cattura<TAB>didascalia
L'ordine delle righe è l'ordine sullo store. Escono tre formati per cattura
in docs/store-growth/assets/screenshots/<formato>/NN-nome.png:
  apple-6.9  1320x2868 (iPhone 6.9")
  apple-6.5  1284x2778 (iPhone 6.5", richiesto se manca il 6.9")
  play       1080x1920 (telefono, 9:16)
"""
import pathlib
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from make_assets import BIANCO, NAVY, ROSSO, a_capo, font  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "docs/store-growth/assets/screenshots"
FORMATI = {"apple-6.9": (1320, 2868), "apple-6.5": (1284, 2778), "play": (1080, 1920)}


def incornicia(cattura, didascalia, w, h):
    img = Image.new("RGB", (w, h), NAVY)
    d = ImageDraw.Draw(img)
    fascia = int(h * 0.20)
    f = font("Archivo-ExtraBold.ttf", int(w * 0.068))
    righe = a_capo(d, didascalia, f, int(w * 0.84))[:2]
    y = int(fascia * 0.30)
    for r in righe:
        d.text(((w - d.textlength(r, font=f)) / 2, y), r, font=f, fill=BIANCO)
        y += int(f.size * 1.15)
    d.rectangle([int(w * 0.42), fascia - 24, int(w * 0.58), fascia - 14], fill=ROSSO)
    # La cattura scala per stare nello spazio sotto la fascia, senza tagli.
    spazio_w, spazio_h = int(w * 0.86), h - fascia - int(h * 0.03)
    s = Image.open(cattura).convert("RGB")
    k = min(spazio_w / s.width, spazio_h / s.height)
    s = s.resize((int(s.width * k), int(s.height * k)), Image.LANCZOS)
    img.paste(s, ((w - s.width) // 2, fascia))
    return img


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    cartella, piano = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    righe = [r.split("\t") for r in piano.read_text(encoding="utf-8").splitlines() if r.strip()]
    for n, (file, didascalia) in enumerate(righe, 1):
        for nome, (w, h) in FORMATI.items():
            dest = OUT / nome / f"{n:02d}-{pathlib.Path(file).stem}.png"
            dest.parent.mkdir(parents=True, exist_ok=True)
            incornicia(cartella / file, didascalia, w, h).save(dest, optimize=True)
            assert Image.open(dest).size == (w, h)
            print(f"OK {dest.relative_to(ROOT)} {w}x{h}")


if __name__ == "__main__":
    main()
