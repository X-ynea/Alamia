import sys
from fontTools.ttLib import TTFont, newTable
from fontTools.ttLib.tables._g_l_y_f import Glyph
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib.tables._k_e_r_n import KernTable_format_0

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
glyf = f['glyf']; hm = f['hmtx']; gs = f.getGlyphSet()
order = f.getGlyphOrder()

def contours(name):
    g = glyf[name]; g.expand(glyf)
    s = 0; out = []
    for e in g.endPtsOfContours:
        out.append(([tuple(p) for p in g.coordinates[s:e+1]], list(g.flags[s:e+1]))); s = e + 1
    return out

def build(cons):
    pen = TTGlyphPen(None)
    g = Glyph(); 
    from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates
    coords = []; flags = []; ends = []
    for pts, fl in cons:
        coords += pts; flags += fl; ends.append(len(coords) - 1)
    g.numberOfContours = len(cons)
    g.coordinates = GlyphCoordinates(coords)
    g.flags = bytearray(flags)
    g.endPtsOfContours = ends
    g.program = __import__('fontTools.ttLib.tables.ttProgram', fromlist=['Program']).Program()
    g.program.fromBytecode(b'')
    g.recalcBounds(glyf)
    return g

def shift(con, dx, dy):
    pts, fl = con
    return ([(x + dx, y + dy) for x, y in pts], fl)

def add_glyph(name, g, adv):
    glyf[name] = g
    if name not in order:
        order.append(name)
    hm[name] = (adv, g.xMin if g.numberOfContours else 0)

# 1. Le a : le v retourné horizontalement (minuscule, et majuscule pointée avec le point du A)
def mirror(con, axis):
    pts, fl = con
    return ([(axis - x, y) for x, y in reversed(pts)], list(reversed(fl)))
v = glyf['v']; axis = v.xMin + v.xMax
va = [mirror(c, axis) for c in contours('v')]
dotA = [c for c in contours('A') if min(p[1] for p in c[0]) > 500]
glyf['a'] = build(va); hm['a'] = (hm['v'][0], glyf['a'].xMin)
glyf['A'] = build(va + dotA); hm['A'] = (hm['v'][0], glyf['A'].xMin)

# Le point du i : pris sur le E pointé
E = contours('E'); dot = [c for c in E if min(p[1] for p in c[0]) > 500][0]
dx0 = min(p[0] for p in dot[0]); dy0 = min(p[1] for p in dot[0])
dw = max(p[0] for p in dot[0]) - dx0

# 2. Variantes pointées des lettres accentuées (é, ê, ô, õ, î suivis d'un i)
cmap_new = {}
for base, cp in [('eacute', 0xC9), ('ecircumflex', 0xCA), ('ocircumflex', 0xD4), ('otilde', 0xD5), ('icircumflex', 0xCE)]:
    cons = contours(base); g0 = glyf[base]
    cx = (g0.xMin + g0.xMax) / 2
    top = g0.yMax
    d = shift(dot, round(cx - dw / 2 - dx0), round(top + 45 - dy0))
    name = base + '.i'
    add_glyph(name, build(cons + [d]), hm[base][0])
    cmap_new[cp] = name

# 3. Le point final
p = shift(dot, round(40 - dx0), round(105 - dy0))
add_glyph('period', build([p]), 150)
cmap_new[ord('.')] = 'period'

# 3b. La virgule : le point, prolongé d'une petite queue vers le bas à gauche
def area(pts):
    return sum(x0*y1 - x1*y0 for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]))
cdot = shift(dot, round(60 - dx0), round(105 - dy0))
cx0 = min(x for x, y in cdot[0]); cx1 = max(x for x, y in cdot[0])
cy0 = min(y for x, y in cdot[0]); cy1 = max(y for x, y in cdot[0])
w = (cx1 - cx0) * 0.55
tail = [(cx1, (cy0 + cy1) / 2), (cx1 - w, (cy0 + cy1) / 2), (cx0 - 40, cy0 - 170), (cx0 - 40 + w * 0.6, cy0 - 170)]
tail = [(round(x), round(y)) for x, y in tail]
if (area(tail) > 0) != (area(cdot[0]) > 0):
    tail.reverse()
add_glyph('comma', build([cdot, (tail, [1] * 4)]), 190)
cmap_new[ord(',')] = 'comma'

# 3c. Deux o à la suite (« Loota ») : superposés comme un =, au niveau d'un o normal
ob = contours('o')
oh = glyf['o'].yMax - glyf['o'].yMin
add_glyph('o_o', build(ob + [shift(c, 0, oh + 60) for c in ob]), hm['o'][0])

# Espaces un peu plus larges entre les mots
hm['space'] = (470, 0)

f.setGlyphOrder(order)
for t in f['cmap'].tables:
    if t.isUnicode():
        t.cmap.update(cmap_new)
f['maxp'].numGlyphs = len(order)
if 'post' in f and f['post'].formatType == 2.0:
    f['post'].extraNames = []; f['post'].mapping = {}

# 4. Le o (trait sous la ligne) se glisse en partie sous ses voisines
KERN = {
    ('i', 'o'): -176,   # « io » : le o un peu à droite du i, pour qu'on lise le i d'abord
    ('a', 'o'): -250,   # « idrao » : le o sous le a
    ('v', 'o'): -250,   # « votan », « iévo » : le o sous le v
    ('o', 'a'): -250,   # « oavoi » : le o sous le a qui suit
    ('o', 'r'): -250,   # « oranéi » : le o sous le r
    ('v', 'O'): -140,   # « oavoi » : le oi collé au v, pour ne pas lire un espace
    ('u', 'R'): -250,   # « uri » : le ri presque au-dessus du u
}
kern_io = KERN[('i', 'o')]
kern = newTable('kern'); kern.version = 0
kt = KernTable_format_0(); kt.coverage = 1; kt.format = 0; kt.tupleIndex = None
kt.kernTable = dict(KERN)
for alt in ('ocircumflex', 'otilde', 'O'):
    kt.kernTable[('i', alt)] = kern_io
kern.kernTables = [kt]
f['kern'] = kern
print('kern io', kern_io)
# Ligature : on tape « oo », la police affiche le =
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
addOpenTypeFeaturesFromString(f, 'languagesystem DFLT dflt; languagesystem latn dflt; feature liga { sub o o by o_o; } liga; feature rlig { sub o o by o_o; } rlig;')
f.save(dst)
print('ok', len(order), 'glyphs')
