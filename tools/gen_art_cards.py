"""Arte de cartas nuevas (oleada 4): una ilustración 560x424 webp por carta de gen/cartas_arte_w4.json.
Reutiliza el flujo Krea2 de gen_art_w3 (krea2_lib + run). Los LoRA de personaje de las oleadas 1-2 ya no existen
salvo el de Lia, así que las demás musas se describen por texto (pelo, ropa, rasgos) igual que en make_cards_w1.py.
La ruta destino es assets/cards/card_<id>.webp: card_view.gd usa d.img o "card_" + d.id.
Uso:  python3 tools/gen_art_cards.py gen   [filtro] [--attempt N] [--force]   # PNG en gen/art_cards_raw/
      python3 tools/gen_art_cards.py build [filtro] [--kb 50]                  # webp final en assets/cards/
      python3 tools/gen_art_cards.py sheet [filtro] salida.png                 # hoja de contacto"""
import sys, json, pathlib, argparse
from PIL import Image, ImageDraw
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.path.insert(0, "/mnt/Datos/M2/video/VideoMusical/shared/lib")  # el enlace /mnt/Datos/VideoMusical puede estar roto
import gen_art_w3 as w3
import krea2_lib as k2

ROOT = w3.ROOT
RAW = ROOT / "gen" / "art_cards_raw"; RAW.mkdir(parents=True, exist_ok=True)
w3.RAW = RAW
CARDS = json.load(open(ROOT / "gen" / "cartas_arte_w4.json", encoding="utf-8"))
W, H = 560, 424
STYLE = ("Painterly fantasy digital illustration, concept art for a card game, visible brush strokes, rich saturated colors, "
         "stylized painted environment and effects (not a photograph), dramatic lighting. ")
STYLE_NEUTRAL = ("Painterly dark fantasy digital illustration, concept art for a card game, visible brush strokes, rich saturated colors, "
                 "dramatic lighting, no people facing the camera, ")
END = " Adult character, fully clothed. No text, no letters, no frame, no watermark."
WHO = {
    "zafiro": dict(lora=None, who="The heroine: a single young woman with a realistic defined face, intense dark eyes, dark brown hair pulled back, wearing dark ornate plate armor with a long torn red cape and wielding a big greatsword."),
    "lia": dict(lora="staryuuki", who="The heroine: a single young woman, Staryuuki, 1woman, grey-green eyes, black hair with straight bangs, wearing a black hooded jacket with leather straps and carrying curved daggers."),
    "claudia": dict(lora=None, who="The heroine: a single pale gothic young woman with a realistic defined face, long straight black hair with bangs, wearing a black coat with a fur collar, gold trim and red lining, accompanied by a ghostly skeletal left hand."),
    "aurora": dict(lora=None, who="The heroine: a single young woman with a realistic defined face, symmetrical honey-amber eyes, bronze tan skin, wavy chestnut hair with golden combs, saffron and gold silk dancer outfit, gold jewelry, holding large gold filigree folding hand fans with mirror facets."),
    "irene": dict(lora=None, who="The heroine: a single young clockwork doll woman with a realistic defined face, light blue-grey eyes, long wavy blonde hair, dusty rose pink Victorian lace dress, white lace-up boots and a large brass winding key on her back."),
    "selene": dict(lora=None, who="The heroine: a single young woman with a realistic defined face, dark brown eyes, long wavy dark brown hair, a flowing deep teal-blue silk gown with white-silver trim and a necklace of large white pearls, barefoot."),
}


def prompt_of(c):
    scene = c["descripcion_visual"].replace("No text in the image.", "").strip()
    if c["cls"] == "neutral":
        return STYLE_NEUTRAL + scene + END
    scene = scene.replace("Heroine in frame, ", "")
    return STYLE + scene + " " + WHO[c["cls"]]["who"] + END


def sel(f):
    return [c for c in CARDS if not f or f in c["id"]]


def seed_of(i, attempt):
    return 41000 + i * 7 + attempt * 1000


def gen(f, attempt, force):
    for i, c in enumerate(CARDS):
        if f and f not in c["id"]:
            continue
        if (RAW / (c["id"] + ".png")).exists() and not force:
            continue
        lora = WHO.get(c["cls"], {}).get("lora")
        wf = k2.t2i_wf(prompt_of(c), seed_of(i, attempt), "VersoDeMusas/w4_" + c["id"], lora=lora, size=(512, 384), strength=0.9)
        w3.run(wf, c["id"])


def build(f, kb):
    tot = 0
    for c in sel(f):
        p = RAW / (c["id"] + ".png")
        if not p.exists():
            continue
        im = Image.open(p).convert("RGB").resize((W, H), Image.LANCZOS)
        dst = ROOT / c["archivo_destino"]
        for q in range(88, 50, -4):          # la mayor calidad que entra en ~kb KB
            im.save(dst, "WEBP", quality=q, method=6)
            if dst.stat().st_size <= kb * 1000:
                break
        tot += dst.stat().st_size
        print(dst.name, dst.stat().st_size, flush=True)
    print("total KB", tot // 1000)


def sheet(f, out, cols=5):
    cs = [c for c in sel(f) if (ROOT / c["archivo_destino"]).exists()]
    tw, th = 336, 254
    img = Image.new("RGB", (tw * cols, th * ((len(cs) + cols - 1) // cols)), (20, 20, 20))
    for k, c in enumerate(cs):
        t = Image.open(ROOT / c["archivo_destino"]).convert("RGB").resize((tw, th))
        ImageDraw.Draw(t).text((4, 4), c["id"], fill=(255, 255, 0))
        img.paste(t, ((k % cols) * tw, (k // cols) * th))
    img.save(out)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd"); ap.add_argument("filtro", nargs="?", default="")
    ap.add_argument("--attempt", type=int, default=0); ap.add_argument("--force", action="store_true"); ap.add_argument("--kb", type=int, default=50)
    a = ap.parse_args()
    if a.cmd == "gen": gen(a.filtro, a.attempt, a.force)
    elif a.cmd == "build": build(a.filtro, a.kb)
    else: sheet("", a.filtro or "sheet.png")
