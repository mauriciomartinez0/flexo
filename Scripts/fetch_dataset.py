#!/usr/bin/env python3
"""Descarga los estiramientos de free-exercise-db (dominio público, Unlicense)
y los prepara para Flexo.

Uso:  python3 Scripts/fetch_dataset.py
Escribe:
  Packages/FlexoKit/Sources/FlexoKit/Resources/stretches.json
  App/Resources/Stretches/<id>/0.jpg, 1.jpg
"""
import json
import pathlib
import sys
import urllib.request

BASE = "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main"
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_JSON = ROOT / "Packages/FlexoKit/Sources/FlexoKit/Resources/stretches.json"
OUT_IMAGES = ROOT / "App/Resources/Stretches"
NAMES_ES = ROOT / "Data/nombres_es.json"
SIDES = ROOT / "Data/lados.json"


def get(url: str) -> bytes:
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read()


def main() -> int:
    exercises = json.loads(get(f"{BASE}/dist/exercises.json"))
    names_es = json.loads(NAMES_ES.read_text(encoding="utf-8"))
    sides = {k: v for k, v in json.loads(SIDES.read_text(encoding="utf-8")).items() if not k.startswith("_")}
    stretches = []
    for e in exercises:
        if e.get("category") != "stretching":
            continue
        stretches.append({
            "id": e["id"],
            "name": e["name"],
            "nameEs": names_es.get(e["id"]),
            "unilateral": sides.get(e["id"]),
            "level": e["level"],
            "equipment": e.get("equipment"),
            "primaryMuscles": e.get("primaryMuscles", []),
            "secondaryMuscles": e.get("secondaryMuscles", []),
            "instructions": e.get("instructions", []),
            "images": [f"{i}.jpg" for i in range(len(e.get("images", [])))],
        })
        folder = OUT_IMAGES / e["id"]
        folder.mkdir(parents=True, exist_ok=True)
        for i, path in enumerate(e.get("images", [])):
            target = folder / f"{i}.jpg"
            if not target.exists():
                target.write_bytes(get(f"{BASE}/exercises/{path}"))
    # Borra fotos de estiramientos que ya no están en el dataset.
    keep = {s["id"] for s in stretches}
    for folder in OUT_IMAGES.iterdir():
        if folder.is_dir() and folder.name not in keep:
            for f in folder.iterdir():
                f.unlink()
            folder.rmdir()
            print("Eliminado:", folder.name)
    stretches.sort(key=lambda s: s["id"])
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(stretches, ensure_ascii=False, indent=1), encoding="utf-8")
    missing = [s["id"] for s in stretches if not s["nameEs"]]
    print(f"{len(stretches)} estiramientos guardados.")
    unknown = sorted(set(sides) - keep)
    if unknown:
        print("Data/lados.json nombra estiramientos que no existen:", ", ".join(unknown))
    if missing:
        print("Sin traducción en Data/nombres_es.json:", ", ".join(missing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
