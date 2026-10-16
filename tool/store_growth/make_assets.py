#!/usr/bin/env python3
"""Genera gli asset grafici statici degli store in docs/store-growth/assets/.

Nessuna schermata dell'app viene simulata: le grafiche usano solo logo, font e
colori del marchio, e testi già validati da check_listing.py. Gli screenshot
veri si incorniciano con frame_screenshots.py partendo da catture sul device.

Uso:  python3 tool/store_growth/make_assets.py
Esce con 1 se un file non ha le dimensioni attese.
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "docs/store-growth/assets"
LISTING = ROOT / "docs/store-growth/listing"
FONT = ROOT / "assets/fonts"
LOGO = ROOT / "assets/logo.png"

# Colori del marchio, da lib/core/theme/app_colors.dart.
NAVY = (0x04, 0x2E, 0x65)
BLU = (0x0F, 0x64, 0xA6)
ROSSO = (0xE1, 0x1D, 0x48)
BIANCO = (0xFF, 0xFF, 0xFF)
NEBBIA = (0xE8, 0xF1, 0xF8)


def font(nome, size):
    return ImageFont.truetype(str(FONT / nome), size)


def testo(path):
    return (LISTING / path).read_text(encoding="utf-8").strip()


def a_capo(draw, frase, f, larghezza):
    righe, riga = [], ""
    for parola in frase.split():
        prova = f"{riga} {parola}".strip()
        if draw.textlength(prova, font=f) <= larghezza:
            riga = prova
        else:
            righe.append(riga)
            riga = parola
    if riga:
        righe.append(riga)
    return righe


def fondo(w, h):
    """Navy con una diagonale blu: niente foto, niente elementi di gioco finti."""
    img = Image.new("RGB", (w, h), NAVY)
    d = ImageDraw.Draw(img)
    if h > w:  # verticale: la diagonale scende sotto i testi
        d.polygon([(0, int(h * 0.66)), (w, int(h * 0.54)), (w, h), (0, h)], fill=BLU)
    else:
        d.polygon([(int(w * 0.62), 0), (w, 0), (w, h), (int(w * 0.38), h)], fill=BLU)
    d.rectangle([0, h - max(8, h // 90), w, h], fill=ROSSO)
    return img


def logo(lato):
    return Image.open(LOGO).convert("RGBA").resize((lato, lato), Image.LANCZOS)


def blocco_testi(img, x, y, larghezza, titolo, sotto, t_size, s_size):
    d = ImageDraw.Draw(img)
    ft, fs = font("Archivo-ExtraBold.ttf", t_size), font("Manrope-SemiBold.ttf", s_size)
    for r in a_capo(d, titolo, ft, larghezza):
        d.text((x, y), r, font=ft, fill=BIANCO)
        y += int(t_size * 1.15)
    y += int(s_size * 0.6)
    for r in a_capo(d, sotto, fs, larghezza):
        d.text((x, y), r, font=fs, fill=NEBBIA)
        y += int(s_size * 1.35)
    return y


def feature_graphic():
    """Google Play: 1024x500, JPEG o PNG 24 bit senza alfa."""
    w, h = 1024, 500
    img = fondo(w, h)
    l = logo(300)
    img.paste(l, (w - 300 - 60, (h - 300) // 2), l)
    blocco_testi(img, 56, 120, 440, "Il fantasy del tennistavolo",
                 "Rosa, formazione, voti veri e leghe con gli amici", 58, 28)
    return {"google-play/feature-graphic.png": img}


def event_card(slug, cartella):
    """Apple In-App Event: card 1920x1080 (16:9) e dettaglio 1080x1920 (9:16).

    Apple chiede di non mettere testo vicino ai bordi (il sistema sovrappone
    nome e badge): i testi stanno nella metà alta, lontani dal fondo.
    """
    nome = testo(f"app-store/events/{cartella}/event_name.txt")
    breve = testo(f"app-store/events/{cartella}/event_short.txt")
    out = {}
    w, h = 1920, 1080
    card = fondo(w, h)
    l = logo(420)
    card.paste(l, (w - 420 - 160, 140), l)
    blocco_testi(card, 160, 180, 1000, nome, breve, 96, 44)
    out[f"app-store/events/{slug}-card-1920x1080.png"] = card
    w, h = 1080, 1920
    det = fondo(w, h)
    l = logo(360)
    det.paste(l, ((w - 360) // 2, 220), l)
    blocco_testi(det, 110, 680, 860, nome, breve, 88, 42)
    out[f"app-store/events/{slug}-detail-1080x1920.png"] = det
    return out


ATTESE = {
    "google-play/feature-graphic.png": (1024, 500),
}
EVENTI = {
    "e1": "e1-aggiornamento-2-1-2",
    "e2": "e2-torneo-categoria-g6",
    "e3": "e3-torneo-456-g9",
}


def main():
    asset = feature_graphic()
    for slug, cartella in EVENTI.items():
        asset.update(event_card(slug, cartella))
        ATTESE[f"app-store/events/{slug}-card-1920x1080.png"] = (1920, 1080)
        ATTESE[f"app-store/events/{slug}-detail-1080x1920.png"] = (1080, 1920)
    errori = 0
    for rel, img in asset.items():
        p = OUT / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        img.save(p, optimize=True)
        letto = Image.open(p)
        ok = letto.size == ATTESE[rel] and letto.mode == "RGB"
        errori += not ok
        kb = p.stat().st_size // 1024
        print(f"{'OK' if ok else 'KO'} {rel}: {letto.size[0]}x{letto.size[1]} {letto.mode} {kb} KB")
    sys.exit(1 if errori else 0)


if __name__ == "__main__":
    main()
