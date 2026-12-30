"""Cartes « avant / après le dégel » du Rivage, une par sous-zone (docs/degel/*.png).

Schémas pour discuter avec l'autrice, dessinés à partir de data/rivage.json et
data/habillage.json. La baie et le récif (zone 1.5) ne sont pas encore dans les
données : ils sont dessinés d'après le scénario validé.
Usage : python3 tools/plan_degel.py [dossier_de_sortie]
"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont

R = json.load(open("data/rivage.json"))
H = json.load(open("data/habillage.json"))
OUT = sys.argv[1] if len(sys.argv) > 1 else "docs/degel"
os.makedirs(OUT, exist_ok=True)
Z = {z["id"]: z for z in R["sous_zones"]}


def font(size, bold=True):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    try:
        return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)
    except OSError:
        return ImageFont.load_default()


F_T, F_L, F_S = font(26), font(15), font(14, False)

GLACE = (214, 232, 246)      # glace, neige
GLACE_FINE = (150, 190, 225)
MER = (40, 92, 150)
MER_FONCE = (28, 66, 112)
SABLE = (226, 204, 150)
COLLANT = (176, 168, 140)
BOUE = (128, 112, 88)
ROCHE = (120, 120, 128)
HERBE = (150, 160, 110)
BOIS = (140, 90, 50)
DANGER = (205, 50, 50)
TP = (255, 215, 70)
ECHO = (255, 180, 40)

# Ce que devient le sol de chaque sous-zone après le dégel.
SOL_APRES = {"banquise": MER, "baie": MER, "greve": SABLE, "phare": SABLE,
             "epaves": SABLE, "village": BOUE, "port": BOUE, "porte": BOUE,
             "recif": ROCHE, "sentier": HERBE, "filets": HERBE, "jetee": ROCHE}
# Points de voyage (entrées et foyers). La banquise disparaît après le dégel.
FOYERS = {"gardien": [-34.0, 23.2], "phare": R["greve"]["phare"]["tour"]}


# Propositions du 30 déc. (pas encore dans le jeu) :
BARQUE_ILO = [55.4, 24.4]                       # la barque d'Ilo, avant la brèche
POUTRE = [[28.6, 3.8], [33.4, 3.8]]             # la poutre, au bord sud de la rivière
CRABE = [[53.0, -42.5], [50.0, -40.2], [40.0, -40.2], [30.0, -39.6], [26.5, -39.0],
         [21.0, -39.7], [15.6, -43.0], [10.2, -46.5]]   # tracé corrigé par l'autrice


class Vue:
    def __init__(self, rect, marge, w):
        self.x0, self.z0 = rect[0] - marge, rect[1] - marge
        self.x1, self.z1 = rect[2] + marge, rect[3] + marge
        self.s = w / (self.x1 - self.x0)
        self.w, self.h = int(w), int((self.z1 - self.z0) * self.s)

    def p(self, x, z):
        return ((x - self.x0) * self.s, (z - self.z0) * self.s)

    def r(self, q):
        a, b = self.p(q[0], q[1]), self.p(q[2], q[3])
        return [a, b]


def rect_sol(d, v, rect, col):
    d.rectangle(v.r(rect), fill=col, outline=(40, 50, 70), width=2)


def losange(d, c, t=9, col=TP, barre=False):
    x, y = c
    d.polygon([(x, y - t), (x + t, y), (x, y + t), (x - t, y)], fill=col, outline=(70, 50, 0))
    if barre:
        d.line([(x - t, y - t), (x + t, y + t)], fill=(60, 60, 60), width=3)


def statue(d, v, pos, apres, echo=False, rot=0):
    x, y = v.p(*pos)
    if apres:  # cadavre allongé face au sol, gris
        a = math.radians(rot)
        dx, dy = math.cos(a) * 9, math.sin(a) * 9
        d.line([(x - dx, y - dy), (x + dx, y + dy)], fill=(95, 95, 95), width=7)
        d.ellipse([x + dx - 4, y + dy - 4, x + dx + 4, y + dy + 4], fill=(95, 95, 95))
    else:
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(240, 248, 255),
                  outline=ECHO if echo else (90, 120, 160), width=4 if echo else 2)


def barque(d, v, pos, ang=0, col=BOIS, poussee=True):
    x, y = v.p(*pos)
    a = math.radians(ang)
    ux, uy = math.cos(a), math.sin(a)
    L, l = 2.2 * v.s, 0.8 * v.s
    pts = [(x + ux * L, y + uy * L), (x - uy * l, y + ux * l), (x - ux * L, y - uy * L), (x + uy * l, y - ux * l)]
    d.polygon(pts, fill=col, outline=(60, 35, 15))
    if poussee:  # flèche : à pousser vers l'eau
        d.line([(x, y), (x + ux * L * 1.6, y + uy * L * 1.6)], fill=(255, 255, 255), width=2)


def flaque(d, v, pos, r=1.3):
    x, y = v.p(*pos)
    rr = r * v.s
    d.ellipse([x - rr, y - rr * 0.7, x + rr, y + rr * 0.7], fill=(80, 130, 180), outline=(50, 90, 140))


def chemin(d, v, pts, col, w=3):
    d.line([v.p(*q) for q in pts], fill=col, width=w, joint="curve")


def texte(d, v, pos, s, col=(20, 28, 42), fond=(255, 255, 255)):
    x, y = v.p(*pos)
    tw = d.textlength(s, font=F_S)
    d.rectangle([x - tw / 2 - 4, y - 10, x + tw / 2 + 4, y + 10], fill=fond)
    d.text((x - tw / 2, y - 8), s, fill=col, font=F_S)


def monde(d, v, apres):
    """Dessine tout le Rivage, gelé ou dégelé."""
    d.rectangle([0, 0, v.w, v.h], fill=(58, 62, 70))  # hors de la carte
    for z in sorted(R["sous_zones"], key=lambda z: -(z["rect"][2] - z["rect"][0]) * (z["rect"][3] - z["rect"][1])):
        if z["id"] == "flash":
            continue
        if apres:
            col = SOL_APRES.get(z["id"], tuple(int(c * 255) for c in z["sol"]))
        else:
            col = GLACE if z["id"] in ("banquise", "baie") else tuple(int(c * 255) for c in z["sol"])
        for q in [z["rect"]] + z.get("chemin", []):
            rect_sol(d, v, q, col)
    # Le récif : une hauteur au milieu de la baie (avant), une île (après).
    rect_sol(d, v, Z["recif"]["rect"], ROCHE if not apres else (110, 125, 100))
    # Eau gelée du port, rivière de la porte, mer de la jetée.
    eau = MER if apres else GLACE_FINE
    rect_sol(d, v, R["port"]["bassin"], eau)
    rect_sol(d, v, R["porte"]["riviere"], eau)
    j = R["jetee"]
    rect_sol(d, v, [j["breche"][0], 17.4, j["breche"][1], 22.6], MER if apres else GLACE_FINE)

    # --- Banquise ---
    if not apres:
        chemin(d, v, R["banquise"]["chemin"], (120, 120, 120), 4)
        losange(d, v.p(*Z["banquise"]["depart"]))
    # --- Épaves ---
    e = R["epaves"]
    d.line([v.p(-25, e["barriere_z"]), v.p(e["passage"][0], e["barriere_z"])], fill=BOIS, width=6)
    d.line([v.p(e["passage"][1], e["barriere_z"]), v.p(15, e["barriere_z"])], fill=BOIS, width=6)
    if apres:
        flaque(d, v, e["bloc"]["pos"])
        for b in e["boules"]:
            flaque(d, v, b["de"])
    else:
        x, y = v.p(*e["bloc"]["pos"])
        d.polygon([(x, y - 11), (x + 10, y + 8), (x - 10, y + 8)], fill=DANGER)
        for b in e["boules"]:
            chemin(d, v, [b["de"], b["a"]], DANGER, 2)
            x, y = v.p(*b["de"])
            d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(250, 250, 250), outline=DANGER, width=2)
    statue(d, v, e["echo"]["pos"], apres, echo=True)
    # --- Village ---
    for r_ in H["ruines"]:
        x, y = v.p(*r_["pos"])
        t = 2.2 * v.s
        d.rectangle([x - t, y - t, x + t, y + t], fill=(150, 140, 125) if apres else (225, 230, 236), outline=(70, 70, 70), width=2)
    for s in H["statues"]:
        statue(d, v, s["pos"], apres, echo="echo" in s, rot=s.get("rot", 0))
    g = R["gardien_corrompu"]
    if apres:
        zr = Z["village"]["rect"]
        d.rectangle(v.r(zr), outline=DANGER, width=5)
        x, y = v.p(-8, 22)
        d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(150, 60, 50), outline=DANGER, width=3)
    else:
        x, y = v.p(*g["pos"])
        rr = g["errance"] * v.s
        d.ellipse([x - rr, y - rr, x + rr, y + rr], outline=DANGER, width=3)
        d.ellipse([x - 12, y - 12, x + 12, y + 12], fill=(200, 225, 245), outline=DANGER, width=3)
    # --- Maison du Gardien : fresque, foyer ---
    fa, fb = v.p(-36.9, 16.2), v.p(-31.4, 16.2)
    d.rectangle([fa[0], fa[1] - 3, fb[0], fb[1] + 3], fill=(170, 120, 60) if apres else (200, 220, 240), outline=(70, 50, 30))
    # --- Port ---
    p = R["port"]
    x, y = v.p(*p["beffroi"])
    d.rectangle([x - 8, y - 8, x + 8, y + 8], fill=(150, 120, 70), outline=(50, 40, 20), width=2)
    for st in p["statues"]:
        statue(d, v, st["pos"], apres, rot=st.get("rot", 0))
    for b in p["barques_prises"]:
        barque(d, v, b[:2], b[2], poussee=False, col=BOIS if apres else (180, 170, 160))
    # --- Jetée ---
    if apres:  # le bout de la jetée, détaché, part vers le large avec Ilo
        rect_sol(d, v, [j["breche"][1], 17.4, 66, 22.6], MER)
        cx, cz, a = 66.5, 27.0, math.radians(22)
        pts = []
        for ox, oz in [(-3.3, -2.6), (3.3, -2.6), (3.3, 2.6), (-3.3, 2.6)]:
            pts.append(v.p(cx + ox * math.cos(a) - oz * math.sin(a), cz + ox * math.sin(a) + oz * math.cos(a)))
        d.polygon(pts, fill=(130, 130, 136), outline=(40, 50, 70))
        statue(d, v, [cx + 1.5, cz + 0.5], True, rot=112)
    else:
        statue(d, v, j["ilo"], apres, rot=90)
    barque(d, v, BARQUE_ILO, 80, poussee=False)
    x, y = v.p(*j["planche"]["repos"][:2])
    d.line([(x - 12, y), (x + 12, y)], fill=BOIS, width=5)
    # --- Porte de glace ---
    po = R["porte"]
    a, b = v.p(*POUTRE[0]), v.p(*POUTRE[1])
    d.rectangle([a[0], a[1] - 0.6 * v.s, b[0], b[1] + 0.6 * v.s], fill=BOIS,
                outline=(60, 35, 15) if apres else (150, 200, 240), width=1 if apres else 4)
    if apres:  # elle se pousse en travers de la rivière
        x, y = v.p(*po["plaque"])
        for k in range(0, 9, 2):  # contour pointillé de la poutre posée
            d.line([(x - 0.6 * v.s, y - k / 2 * v.s), (x - 0.6 * v.s, y - (k + 1) / 2 * v.s)], fill=(255, 255, 255), width=2)
            d.line([(x + 0.6 * v.s, y - k / 2 * v.s), (x + 0.6 * v.s, y - (k + 1) / 2 * v.s)], fill=(255, 255, 255), width=2)
        d.line([((a[0] + b[0]) / 2, a[1]), (x + 0.8 * v.s, y - 1.0 * v.s)], fill=(255, 255, 255), width=2)
    else:
        x, y = v.p(*po["plaque"])
        d.rectangle([x - 1.8 * v.s, y - 4.4 * v.s, x + 1.8 * v.s, y], fill=(235, 245, 255), outline=(90, 130, 170), width=2)
    # --- Sentier des filets, enfant caché ---
    for c in Z["filets"].get("clotures", []):
        pass
    en = R["echos"]["liste"][0]
    statue(d, v, en["pos"], apres, echo=True)
    # --- Grève ---
    gr = R["greve"]
    if not apres:
        for q in range(0, len(gr["chemin"])):
            pass
        chemin(d, v, gr["chemin"], (90, 80, 60), 3)
        for b in gr["boules"]:
            chemin(d, v, [b["de"], b["a"]], DANGER, 2)
            x, y = v.p(*b["de"])
            d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(250, 250, 250), outline=DANGER, width=2)
        chemin(d, v, CRABE, DANGER, 4)
        x, y = v.p(*CRABE[-1])
        d.text((x - 6, y - 26), "crabe", fill=DANGER, font=F_L)
    for st in gr["statues"]:
        statue(d, v, st["pos"], apres, rot=st.get("rot", 0))
    for c in gr["cachettes"]:
        if c["type"] == "barque":
            barque(d, v, c["pos"], c["rot"], poussee=False)
        else:
            x, y = v.p(*c["pos"])
            d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=BOIS)
    # --- Phare ---
    ph = gr["phare"]
    x, y = v.p(*ph["tour"])
    rr = ph["rayon"] * v.s
    d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(235, 235, 225), outline=(80, 80, 80), width=3)
    d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 200, 60) if apres else (120, 140, 160))
    statue(d, v, [ph["tour"][0], ph["tour"][1] - 1.25], apres, echo=True, rot=0)
    # --- Baie et récif (d'après le scénario) ---
    if not apres:
        # Veines claires (glace sûre) : un chemin court et un chemin long vers le récif.
        chemin(d, v, [[18, -10], [10, -26], [2, -46]], (120, 200, 255), 3)
        chemin(d, v, [[18, -10], [-6, -14], [-14, -32], [-4, -48]], (120, 200, 255), 3)
        for pk in [(4, -24), (-4, -36), (10, -38), (-10, -22), (2, -40)]:
            x, y = v.p(*pk)
            d.polygon([(x, y - 9), (x + 6, y + 5), (x - 6, y + 5)], fill=(200, 230, 255), outline=(80, 120, 170))
        nx, ny = v.p(1, -52)
        d.ellipse([nx - 10, ny - 10, nx + 10, ny + 10], fill=(90, 170, 255), outline=(20, 60, 120), width=3)
    else:
        nx, ny = v.p(1, -52)
        d.ellipse([nx - 8, ny - 8, nx + 8, ny + 8], fill=(130, 130, 130), outline=(60, 60, 60), width=2)
        barque(d, v, [20, -9], 120)    # début de la baie (choix baie / grève)
        barque(d, v, [31.5, -37.5], 180)   # sur la plage, près du passage du crabe
        barque(d, v, [4, -46.5], 90)   # bord du récif
    # Sortie vers les Champs, au nord du récif.
    texte(d, v, [1, -60], "vers les Champs ↑")
    # Points de voyage.
    for zid, z in Z.items():
        if zid in ("flash", "filets", "sentier", "banquise"):
            continue
        losange(d, v.p(*z["depart"]))
    for pos in FOYERS.values():
        losange(d, v.p(*pos), col=(255, 140, 40))
    if apres:
        losange(d, v.p(*Z["banquise"]["depart"]), barre=True, col=(170, 170, 170))
    # Étiquettes.
    noms = [([-22, 25.5], "golem" if not apres else "golem (tout le village)"),
            ([-34.0, 17.2], "fresque"), ([-34.0, 22.0], "foyer"),
            ([p["beffroi"][0], p["beffroi"][1] - 2.2], "cloches"),
            ([68, 23.4] if apres else [j["ilo"][0], j["ilo"][1] - 2.0], "Ilo, à la dérive" if apres else "Ilo"),
            ([sum(j["breche"]) / 2, 24.6], "brèche"),
            ([po["plaque"][0], po["plaque"][1] - 5.6], "pont de la poutre" if apres else "plaque de glace"),
            ([(POUTRE[0][0] + POUTRE[1][0]) / 2, POUTRE[0][1] + 1.6], "poutre à pousser" if apres else "poutre prise dans la glace"),
            ([j["planche"]["repos"][0], j["planche"]["repos"][1] + 1.6], "planche (énigme de la jetée)"),
            ([BARQUE_ILO[0], BARQUE_ILO[1] + 2.4], "barque d'Ilo"),
            ([1, -54.6], "Nœud brisé" if apres else "Nœud"),
            ([en["pos"][0], en["pos"][1] + 2.0], "enfant"),
            ([e["echo"]["pos"][0], e["echo"]["pos"][1] - 2.0], "pêcheuse"),
            ([ph["tour"][0], ph["tour"][1] + 5.0], "lampe allumée (si rallumée)" if apres else "lampe éteinte")]
    if not apres:
        noms += [([e["bloc"]["pos"][0], e["bloc"]["pos"][1] + 2.2], "bloc à griffes"),
                 ([4, -24 + 2.2], "pics"),
                 ([40, -12], "grains collants"), ([0, 70], "chemin du rongeur")]
    if v.s < 8:  # vue d'ensemble : pas d'étiquettes, trop serré
        noms = []
    for pos, s in noms:
        if v.x0 <= pos[0] <= v.x1 and v.z0 <= pos[1] <= v.z1:
            texte(d, v, pos, s)


VUES = [
    ("1-banquise", "1.", "La banquise", "L'océan (inaccessible)", "banquise", 4),
    ("1.1-epaves", "1.1.", "Le cimetière d'épaves", "La réserve de bateaux", "epaves", 4),
    ("2-village", "2.", "Le village figé", "Le village des morts (à confirmer)", "village", 4),
    ("2.1-maison", "2.1.", "La maison du Gardien", "La maison du Gardien", "gardien", 3),
    ("3-port", "3.", "Le port", "Le port", "port", 4),
    ("3.1-jetee", "3.1.", "La jetée", "La jetée", [36, 13, 72, 31], 2),
    ("3.3-porte", "3.3.", "La porte de glace", "Le passage de la rivière", "porte", 4),
    ("3.4-sentier", "3.4.", "Le sentier des filets", "Le sentier des filets", [4, -5, 19, 7], 2),
    ("4-greve", "4.", "La grève collante", "La plage", "greve", 4),
    ("4.1-phare", "4.1.", "Le phare", "Le phare", "phare", 4),
    ("5-baie", "5.", "La baie gelée", "La baie", "baie", 4),
    ("5.1-recif", "5.1.", "Le récif du Nœud", "L'île du Nœud", "recif", 5),
    ("0-rivage", "", "Le Rivage en entier", "Le Rivage en entier", [-40, -72, 68, 95], 2),
]

LEGENDE = [
    ("losange", "Point de voyage (entrée)"), ("foyer", "Point de voyage (foyer)"),
    ("statue", "Statue"), ("echo", "Statue avec écho"), ("cadavre", "Cadavre (après)"),
    ("danger", "Monstre / trajet"), ("barque", "Barque (flèche : à pousser)"), ("flaque", "Flaque (après)"),
]


def legende(d, x, y):
    for i, (k, s) in enumerate(LEGENDE):
        cx, cy = x + (i % 4) * 300, y + (i // 4) * 28
        c = (cx + 10, cy + 10)
        if k == "losange":
            losange(d, c)
        elif k == "foyer":
            losange(d, c, col=(255, 140, 40))
        elif k in ("statue", "echo"):
            d.ellipse([c[0] - 7, c[1] - 7, c[0] + 7, c[1] + 7], fill=(240, 248, 255), outline=ECHO if k == "echo" else (90, 120, 160), width=4 if k == "echo" else 2)
        elif k == "cadavre":
            d.line([(c[0] - 9, c[1]), (c[0] + 9, c[1])], fill=(95, 95, 95), width=7)
        elif k == "danger":
            d.line([(c[0] - 10, c[1]), (c[0] + 10, c[1])], fill=DANGER, width=4)
        elif k == "barque":
            d.polygon([(c[0] - 12, c[1]), (c[0], c[1] - 5), (c[0] + 12, c[1]), (c[0], c[1] + 5)], fill=BOIS)
        elif k == "flaque":
            d.ellipse([c[0] - 10, c[1] - 6, c[0] + 10, c[1] + 6], fill=(80, 130, 180))
        d.text((cx + 28, cy + 2), s, fill=(235, 240, 250), font=F_S)


for fichier, num, avant, apres_nom, cible, marge in VUES:
    titre = (num + " " + avant).strip()
    rect = Z[cible]["rect"] if isinstance(cible, str) else cible
    W = 620
    panneaux = []
    for apres in (False, True):
        v = Vue(rect, marge, W)
        im = Image.new("RGB", (v.w, v.h))
        monde(ImageDraw.Draw(im), v, apres)
        panneaux.append(im)
    w, h = panneaux[0].size
    if h > 900:  # vue très haute : on réduit
        k = 900 / h
        panneaux = [p.resize((int(w * k), 900)) for p in panneaux]
        w, h = panneaux[0].size
    tot_w = max(2 * w + 60, 1240)
    img = Image.new("RGB", (tot_w, h + 160), (22, 30, 44))
    d = ImageDraw.Draw(img)
    d.text((20, 14), titre + "  (le nord est en haut)", fill=(255, 255, 255), font=F_T)
    for i, (p, s) in enumerate(zip(panneaux, ["Avant le dégel : " + avant, "Après le dégel : " + apres_nom])):
        x = 20 + i * (w + 20)
        d.text((x, 52), s, fill=(200, 220, 255), font=F_L)
        img.paste(p, (x, 76))
    legende(d, 20, h + 92)
    img.save(os.path.join(OUT, fichier + ".png"))
    print("écrit", fichier)
