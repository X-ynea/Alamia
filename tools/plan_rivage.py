"""Dessine le plan du Rivage (docs/plan-rivage.png) à partir de data/rivage.json."""
import json, sys
from PIL import Image, ImageDraw, ImageFont

data = json.load(open(sys.argv[1] if len(sys.argv) > 1 else "data/rivage.json"))
S = 9            # pixels par mètre
X0, Z0 = -66, -100
W, H = int((74 - X0) * S), int((100 - Z0) * S)
img = Image.new("RGB", (W, H), (120, 150, 190))
d = ImageDraw.Draw(img)
def font(size):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]:
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default()
f_big, f_small = font(22), font(16)
def px(x, z):
    return ((x - X0) * S, (z - Z0) * S)
zones = sorted(data["sous_zones"], key=lambda z: -(z["rect"][2] - z["rect"][0]) * (z["rect"][3] - z["rect"][1]))
for z in zones:
    r = z["rect"]
    c = tuple(int(v * 255) for v in z["sol"])
    for q in [r] + z.get("chemin", []):
        d.rectangle([px(q[0], q[1]), px(q[2], q[3])], fill=c, outline=(40, 50, 70), width=3)
for z in zones:
    r = z["rect"]
    cx, cy = px((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)
    label = f'{z["etape"]}. {z["nom"]}'
    tw = d.textlength(label, font=f_big)
    d.rectangle([cx - tw / 2 - 6, cy - 16, cx + tw / 2 + 6, cy + 16], fill=(20, 28, 42))
    d.text((cx - tw / 2, cy - 13), label, fill=(235, 242, 255), font=f_big)
    sx, sy = px(*z["depart"])
    d.ellipse([sx - 6, sy - 6, sx + 6, sy + 6], fill=(255, 220, 90), outline=(60, 40, 0))
for dg in data.get("dangers", []):
    r = dg["rect"]
    d.rectangle([px(r[0], r[1]), px(r[2], r[3])], fill=(40, 70, 120))
for p in data.get("passages", []):
    a, b = px(*p["a"]), px(*p["b"])
    d.line([a, b], fill=(140, 90, 50), width=5)
d.text((20, 16), "Plan du Rivage (maquette) — le nord est en haut", fill=(255, 255, 255), font=f_big)
d.text((20, 46), "Point jaune = départ de la sous-zone (retour après un échec)   Carré sombre = glace fine (test)", fill=(230, 238, 250), font=f_small)
d.text((20, 70), "Chemin : banquise (sud) → épaves → village → maison du Gardien → port → jetée", fill=(230, 238, 250), font=f_small)
d.text((20, 92), "→ flash (village d'autrefois) → porte de glace → grève et phare → baie et récif du Nœud (nord)", fill=(230, 238, 250), font=f_small)
img.save(sys.argv[2] if len(sys.argv) > 2 else "docs/plan-rivage.png")
