"""Verify the signing, manifest and Flutter payload of a release bundle."""

import argparse
from pathlib import Path
import re
import struct
import subprocess
from zipfile import ZipFile


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def command(*arguments):
    return subprocess.check_output(arguments, text=True, stderr=subprocess.STDOUT)


def load_alignments(library):
    require(library.startswith(b"\x7fELF\x02\x01"), "Formato ELF64 inatteso")
    offset = struct.unpack_from("<Q", library, 32)[0]
    size, count = struct.unpack_from("<HH", library, 54)
    return [
        struct.unpack_from("<Q", library, entry + 48)[0]
        for entry in range(offset, offset + size * count, size)
        if struct.unpack_from("<I", library, entry)[0] == 1
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle")
    parser.add_argument("--bundletool", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument("--flavor", choices=["prod", "beta"], required=True)
    parser.add_argument("--pubspec", type=Path, default=Path("pubspec.yaml"))
    args = parser.parse_args()
    require(re.fullmatch(r"[0-9a-f]{7,40}", args.sha), "Targa Git non valida")
    version = re.search(r"^version:\s*(\S+)\+(\d+)\s*$", args.pubspec.read_text(encoding="utf-8"), re.M)
    require(version is not None, "Versione e build assenti da pubspec.yaml")

    bundletool = ("java", "-jar", args.bundletool)
    bundle = f"--bundle={args.bundle}"
    command(*bundletool, "validate", bundle)
    config = command(*bundletool, "dump", "config", bundle)
    require("PAGE_ALIGNMENT_16K" in config, "L'AAB non dichiara l'allineamento a 16 KiB")
    package = "com.mav.fyp" + (".beta" if args.flavor == "beta" else "")
    for xpath, expected in (
        ("/manifest/@package", package),
        ("/manifest/@android:versionName", version[1]),
        ("/manifest/@android:versionCode", version[2]),
    ):
        actual = command(*bundletool, "dump", "manifest", bundle, "--xpath", xpath).strip()
        require(actual == expected, f"{xpath}: atteso {expected}, trovato {actual}")
    target = command(*bundletool, "dump", "manifest", bundle, "--xpath", "/manifest/uses-sdk/@android:targetSdkVersion").strip()
    require(int(target) >= 36, f"Target SDK Android insufficiente: {target}")
    signing = command("jarsigner", "-J-Duser.language=en", "-J-Duser.country=US", "-verify", args.bundle)
    require("jar verified." in signing and "contains unsigned entries" not in signing.lower(), signing)

    with ZipFile(args.bundle) as archive:
        for abi in ("arm64-v8a", "x86_64"):
            prefix = f"base/lib/{abi}/"
            payload = archive.read(f"{prefix}libapp.so")
            require(args.sha.encode() in payload, f"Targa Git assente dal payload {abi}")
            for name in archive.namelist():
                if name.startswith(prefix) and name.endswith(".so"):
                    alignments = load_alignments(archive.read(name))
                    require(alignments and min(alignments) >= 16384, f"Allineamento ELF insufficiente: {name}")
    print(f"{package} {version[1]}+{version[2]} SDK {target}: firma, targa {args.sha} e allineamento verificati")


if __name__ == "__main__":
    main()
