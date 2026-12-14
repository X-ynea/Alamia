"""Ajoute l'apostrophe à la police Originel (pour mu’ et uk’).

Usage : python3 tools/ajoute_apostrophe.py assets/fonts/Originel.otf assets/fonts/Originel.otf

L'apostrophe est la virgule de la police (un point avec une petite queue),
remontée en haut de la ligne, comme une apostrophe typographique.
Elle répond à ’ (U+2019) et à ' (U+0027).
"""
import sys
from fontTools.ttLib import TTFont

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
glyf = f['glyf']
hm = f['hmtx']
order = f.getGlyphOrder()

if 'comma' not in glyf:
    sys.exit('pas de virgule dans la police : lancer tools/fix_font.py d\'abord')

comma = glyf['comma']
comma.expand(glyf)
# Hauteur visée : le haut de la virgule au niveau du haut des lettres hautes (le l)
haut = glyf['l'].yMax if 'l' in glyf else glyf['comma'].yMax + 500
dy = haut - comma.yMax

import copy
apos = copy.deepcopy(comma)
apos.coordinates.translate((0, dy))
apos.recalcBounds(glyf)

if 'quoteright' not in order:
    order.append('quoteright')
glyf['quoteright'] = apos
hm['quoteright'] = hm['comma']
f.setGlyphOrder(order)
f['maxp'].numGlyphs = len(order)
if 'post' in f and f['post'].formatType == 2.0:
    f['post'].extraNames = []
    f['post'].mapping = {}
for t in f['cmap'].tables:
    if t.isUnicode():
        t.cmap[0x2019] = 'quoteright'
        t.cmap[0x27] = 'quoteright'
f.save(dst)
print('apostrophe ajoutée, décalage', dy)
