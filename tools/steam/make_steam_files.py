#!/usr/bin/env python3
"""Genera los archivos de Steamworks a partir de los datos del juego.

  tools/steam/achievements.csv     logros para dar de alta en Steamworks (nombre de API, ES, EN, descripción)
  tools/steam/rich_presence/*.vdf  tokens de presencia (#Menu, #InRun) en español e inglés
  export/steam_achievement_icons/  iconos 256x256 JPG de cada logro (<API>.jpg conseguido, <API>_locked.jpg gris)

Uso: python3 tools/steam/make_steam_files.py
El nombre de API de cada logro es ACH_ + id en mayúsculas (scripts/core/steam_bridge.gd usa el mismo).
"""
import csv
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.join(ROOT, "tools", "steam")


def load_po(path):
    out, mid = {}, None
    cur = None
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("msgid "):
            mid = json.loads(line[6:]); cur = "id"
        elif line.startswith("msgstr "):
            out[mid] = json.loads(line[7:]); cur = "str"
        elif line.startswith('"') and cur == "id":
            mid += json.loads(line)
        elif line.startswith('"') and cur == "str":
            out[mid] += json.loads(line)
    return out


ART = {"lore": "assets/lore/%s.webp", "bg": "assets/bg/%s.webp", "enemy": "assets/enemies/%s.webp", "muse": "assets/ui/%s_icon.png"}


def make_icons(rows):
    try:
        from PIL import Image, ImageEnhance, ImageOps
    except ImportError:
        print("AVISO: sin Pillow no se generan los iconos de logro (pip install pillow)")
        return
    out = os.path.join(ROOT, "export", "steam_achievement_icons")
    os.makedirs(out, exist_ok=True)
    for r in rows:
        kind, _, key = r["icon_art"].partition(":")
        src = os.path.join(ROOT, ART.get(kind, "%s") % key)
        if not os.path.isfile(src):
            print("AVISO: falta el arte de", r["api_name"], src)
            continue
        im = ImageOps.fit(Image.open(src).convert("RGB"), (256, 256), Image.LANCZOS)
        im.save(os.path.join(out, r["api_name"] + ".jpg"), quality=92)
        g = ImageEnhance.Brightness(ImageOps.grayscale(im).convert("RGB")).enhance(0.55)
        g.save(os.path.join(out, r["api_name"] + "_locked.jpg"), quality=92)
    print("iconos ->", os.path.relpath(out, ROOT))


def main():
    prog = json.load(open(os.path.join(ROOT, "data", "progress.json"), encoding="utf-8"))
    en = load_po(os.path.join(ROOT, "translations", "content_en.po"))
    rows = []
    for a in prog["achievements"]:
        rows.append({
            "api_name": "ACH_" + a["id"].upper(),
            "name_es": a["n"], "desc_es": a["d"],
            "name_en": en.get(a["n"], "") or a["n"], "desc_en": en.get(a["d"], "") or a["d"],
            "icon_art": a.get("art", ""),
        })
    with open(os.path.join(HERE, "achievements.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)
    missing = [r["api_name"] for r in rows if r["name_en"] == r["name_es"] and re.search(r"[áéíóúñ¡¿]", r["name_es"])]
    os.makedirs(os.path.join(HERE, "rich_presence"), exist_ok=True)
    rp = {
        "spanish": {"#Menu": "En el menú", "#InRun": "Jugando con {%muse%} · Acto {%act%}"},
        "english": {"#Menu": "In the menu", "#InRun": "Playing as {%muse%} · Act {%act%}"},
    }
    for lang, toks in rp.items():
        body = '"lang"\n{\n\t"Language"\t"%s"\n\t"Tokens"\n\t{\n' % lang
        for k, v in toks.items():
            body += '\t\t"%s"\t"%s"\n' % (k, v)
        body += "\t}\n}\n"
        open(os.path.join(HERE, "rich_presence", lang + ".vdf"), "w", encoding="utf-8").write(body)
    make_icons(rows)
    print("%d logros -> achievements.csv" % len(rows))
    if missing:
        print("AVISO, sin traducción EN:", ", ".join(missing))


if __name__ == "__main__":
    main()
