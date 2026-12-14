"""Ajoute à la police Originel la marque du pluriel : un petit arc sous la ligne,
à la hauteur du u et du o (dessin de l'autrice).

L'arc monte depuis le bas à gauche puis s'incurve vers la droite. Il se tape avec « + ».
Usage : python3 tools/ajoute_pluriel.py assets/fonts/Originel.otf assets/fonts/Originel.otf
"""
import math
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
W = 76            # épaisseur du trait, comme le l
R = 100           # rayon de l'arc (ligne médiane)
LEG = 95          # partie droite qui monte à gauche
CX, CY = 128, 33  # centre de l'arc : le bas tombe au niveau du bas du l, collé à la lettre d'avant
END = -55         # l'arc s'arrête en haut à droite, sans redescendre


def centre():
    pts = []
    x0 = CX - R
    for i in range(6):
        pts.append((x0, CY - LEG + LEG * i / 5))
    a0, a1 = 180, -END
    n = 24
    for i in range(1, n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((CX + R * math.cos(a), CY + R * math.sin(a)))
    return pts


def contour(pts, h):
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        xa, ya = pts[max(i - 1, 0)]
        xb, yb = pts[min(i + 1, len(pts) - 1)]
        dx, dy = xb - xa, yb - ya
        d = math.hypot(dx, dy)
        nx, ny = -dy / d, dx / d
        left.append((x + nx * h, y + ny * h))
        right.append((x - nx * h, y - ny * h))
    out = list(left)
    # bout arrondi à la fin
    xe, ye = pts[-1]
    xa, ya = pts[-2]
    ang = math.atan2(ye - ya, xe - xa)
    for k in range(1, 8):
        t = ang + math.pi / 2 - math.pi * k / 8
        out.append((xe + h * math.cos(t), ye + h * math.sin(t)))
    out += right[::-1]
    xs, ys = pts[0]
    xb, yb = pts[1]
    ang = math.atan2(ys - yb, xs - xb)
    for k in range(1, 8):
        t = ang + math.pi / 2 - math.pi * k / 8
        out.append((xs + h * math.cos(t), ys + h * math.sin(t)))
    return [(round(x), round(y)) for x, y in out]


pts = contour(centre(), W / 2)
# sens horaire pour TrueType
area = sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in zip(pts, pts[1:] + pts[:1]))
if area > 0:
    pts = pts[::-1]
pen = TTGlyphPen(None)
pen.moveTo(pts[0])
for p in pts[1:]:
    pen.lineTo(p)
pen.closePath()
glyph = pen.glyph()
name = 'pluriel'
f['glyf'][name] = glyph
if name not in f.getGlyphOrder():
    f.setGlyphOrder(f.getGlyphOrder() + [name])
glyph.recalcBounds(f['glyf'])
f['hmtx'][name] = (glyph.xMax + 40, glyph.xMin)
for t in f['cmap'].tables:
    if t.isUnicode():
        t.cmap[ord('+')] = name
f['maxp'].numGlyphs = len(f.getGlyphOrder())
f.save(dst)
print('pluriel ajouté', glyph.xMin, glyph.xMax, glyph.yMin, glyph.yMax)
