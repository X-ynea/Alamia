"""Redessine le z de la police Originel (et le Z pointé), à la demande de l'autrice.

Avant : un trait en haut à gauche, un trait vertical, un trait en bas à droite (_ | _).
Après : un trait vertical en haut à gauche, un trait horizontal au milieu,
un trait vertical en bas à droite (| _ |).

On obtient la nouvelle forme en retournant l'ancienne sur la diagonale de sa boîte
(les traits horizontaux deviennent verticaux et inversement). Le point du Z ne bouge pas.

Usage : python3 tools/z_vertical.py assets/fonts/Originel.otf assets/fonts/Originel.otf
Ne le lancer qu'une fois sur une police (le relancer remettrait l'ancien z).
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
glyf = f['glyf']

z = glyf['z']
z.expand(glyf)
X0, X1, Y0, Y1 = z.xMin, z.xMax, z.yMin, z.yMax
sx = (X1 - X0) / (Y1 - Y0)
sy = (Y1 - Y0) / (X1 - X0)


def transpose(x, y):
    return (round(X0 + (Y1 - y) * sx), round(Y1 - (x - X0) * sy))


def redraw(name, keep_above=None):
    g = glyf[name]
    g.expand(glyf)
    coords = list(g.coordinates)
    flags = list(g.flags)
    new_c, new_f, ends = [], [], []
    s = 0
    for e in g.endPtsOfContours:
        pts = coords[s:e + 1]
        fl = flags[s:e + 1]
        s = e + 1
        if keep_above is not None and min(p[1] for p in pts) > keep_above:
            # le point du Z : inchangé
            new_c += pts
            new_f += fl
        else:
            # retourner sur la diagonale inverse le sens du contour : on le renverse
            pts = [transpose(x, y) for x, y in pts][::-1]
            fl = fl[::-1]
            new_c += pts
            new_f += fl
        ends.append(len(new_c) - 1)
    g.coordinates = GlyphCoordinates(new_c)
    g.flags = bytearray(new_f)
    g.endPtsOfContours = ends
    g.recalcBounds(glyf)


redraw('z')
if 'Z' in glyf:
    redraw('Z', keep_above=Y1)
f.save(dst)
print('z redessiné')
