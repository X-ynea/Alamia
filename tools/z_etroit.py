"""Rend le z (et le Z pointé) de la police Originel plus étroit, à la demande de l'autrice.

Les points de la moitié droite du z sont décalés vers la gauche, ce qui garde l'épaisseur
des traits ; le point du Z est recentré. L'avance de la lettre diminue d'autant.
Usage : python3 tools/z_etroit.py assets/fonts/Originel.otf assets/fonts/Originel.otf [décalage]
À lancer après tools/z_vertical.py, une seule fois.
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates

src, dst = sys.argv[1], sys.argv[2]
D = int(sys.argv[3]) if len(sys.argv) > 3 else 110
f = TTFont(src)
glyf, hmtx = f['glyf'], f['hmtx']
MID, TOP = 200, 477
for name in ('z', 'Z'):
    g = glyf[name]
    g.expand(glyf)
    c = list(g.coordinates)
    s = 0
    for e in g.endPtsOfContours:
        pts = c[s:e + 1]
        dot = min(p[1] for p in pts) > TOP
        for i in range(s, e + 1):
            x, y = c[i]
            if dot:
                c[i] = (x - D // 2, y)
            elif x > MID:
                c[i] = (x - D, y)
        s = e + 1
    g.coordinates = GlyphCoordinates(c)
    g.recalcBounds(glyf)
    adv, lsb = hmtx[name]
    hmtx[name] = (adv - D, g.xMin)
f.save(dst)
print('z rétréci de', D)
