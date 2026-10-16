#!/usr/bin/env python3
"""Controlla i testi di scheda in docs/store-growth/listing/.

Uso: python3 tool/store_growth/check_listing.py

- limiti di lunghezza (caratteri; per le keyword Apple, byte UTF-8);
- lessico vietato dell'app (#56, test/lessico_vietato_test.dart) più le parole
  che negli store suonerebbero come invito a pagare o promessa falsa;
- keyword Apple: niente spazi dopo la virgola, niente doppioni, niente parole
  già nel nome o nel sottotitolo (Apple le indicizza già).
Esce con 1 al primo errore, così si può usare in CI o prima di incollare.
"""
import pathlib
import re
import sys

BASE = pathlib.Path(__file__).resolve().parents[2] / "docs/store-growth/listing"

# file -> (limite, unità). Fonti: App Store Connect Help, Play Console Help
# (limiti verificati il 16/10/2026 sulla documentazione nota; ricontrollare
# in console prima del caricamento).
LIMITI = {
    "app-store/name.txt": (30, "char"),
    "app-store/subtitle.txt": (30, "char"),
    "app-store/keywords.txt": (100, "byte"),
    "app-store/promotional_text.txt": (170, "char"),
    "app-store/description.txt": (4000, "char"),
    "google-play/title.txt": (30, "char"),
    "google-play/short_description.txt": (80, "char"),
    "google-play/full_description.txt": (4000, "char"),
    # Eventi in-app Apple: nome, descrizione breve, descrizione estesa.
    "app-store/event_name.txt": (30, "char"),
    "app-store/event_short.txt": (50, "char"),
    "app-store/event_long.txt": (120, "char"),
}
# Varianti (pagine personalizzate, schede personalizzate, esperimenti):
# stesso limite del file base con lo stesso nome finale.
VIETATO = re.compile(
    r"acquist|pagat|pagament|abbonament|donazion|stripe|€|youpong asd|"
    r"\bgratis\b|\bgratuit|\bsoldi\b|\bdenaro\b|\bvinci\b|\bscommess|"
    r"\bmigliore app\b|\bn\.? ?1\b|\bnumero uno\b",
    re.IGNORECASE,
)


def limite_per(path: pathlib.Path):
    rel = path.relative_to(BASE).as_posix()
    if rel in LIMITI:
        return LIMITI[rel]
    for chiave, valore in LIMITI.items():
        if rel.startswith(chiave.split("/")[0]) and path.name.endswith(
            pathlib.Path(chiave).name
        ):
            return valore
    return None


def main() -> int:
    errori = []
    for path in sorted(BASE.rglob("*.txt")):
        testo = path.read_text(encoding="utf-8").rstrip("\n")
        rel = path.relative_to(BASE).as_posix()
        lim = limite_per(path)
        if lim:
            massimo, unita = lim
            n = len(testo.encode("utf-8")) if unita == "byte" else len(testo)
            stato = "OK " if n <= massimo else "KO "
            print(f"{stato}{rel}: {n}/{massimo} {unita}")
            if n > massimo:
                errori.append(f"{rel}: {n} > {massimo}")
        m = VIETATO.search(testo)
        if m:
            errori.append(f"{rel}: lessico vietato «{m.group(0)}»")
        if path.name == "keywords.txt":
            parole = testo.split(",")
            if any(p != p.strip() or not p for p in parole):
                errori.append(f"{rel}: spazi o voci vuote nelle keyword")
            if len(set(parole)) != len(parole):
                errori.append(f"{rel}: keyword ripetute")
            cartella = path.parent
            gia = set()
            for nome in ("name.txt", "subtitle.txt"):
                f = cartella / nome
                if not f.exists():
                    f = BASE / "app-store" / nome
                gia |= set(re.findall(r"\w+", f.read_text(encoding="utf-8").lower()))
            doppie = [p for p in parole if p.lower() in gia]
            if doppie:
                errori.append(f"{rel}: già in nome/sottotitolo: {doppie}")
    for e in errori:
        print("ERRORE", e)
    return 1 if errori else 0


if __name__ == "__main__":
    sys.exit(main())
