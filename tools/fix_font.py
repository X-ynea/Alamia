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

# 1. Le a sans barre : on retire la barre et on rouvre le creux (minuscule et majuscule pointée)
def open_a(name):
    cons = contours(name)
    hole = [c for c in cons if len(c[0]) == 9][0][0]
    others = [c for c in cons if len(c[0]) != 9]
    outer = max(others, key=lambda c: len(c[0]))
    pts, fl = outer
    i0 = next(i for i, p in enumerate(pts) if p[0] == 115 and i > 3 and fl[i] & 1 and pts[i-1][0] == 115)
    i1 = next(i for i, p in enumerate(pts) if i > i0 and p[0] >= 270 and fl[i] & 1)
    bar_y = pts[i1][1]
    lower = hole[4:8]  # bord bas du creux : (115,ymin) … (208,…)
    hy = hole[7][1]
    new_pts = pts[:i0] + lower + [(240, hy + 32), (262, bar_y - 27)] + pts[i1+1:]
    new_fl = fl[:i0] + [1, 1, 0, 1] + [0, 1] + fl[i1+1:]
    rest = [c for c in others if c is not outer]
    glyf[name] = build(rest + [(new_pts, new_fl)])
    hm[name] = (hm[name][0], glyf[name].xMin)
open_a('a'); open_a('A')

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

f.setGlyphOrder(order)
for t in f['cmap'].tables:
    if t.isUnicode():
        t.cmap.update(cmap_new)
f['maxp'].numGlyphs = len(order)
if 'post' in f and f['post'].formatType == 2.0:
    f['post'].extraNames = []; f['post'].mapping = {}

# 4. Le o qui passe sous le i précédent (« io »)
i_g = glyf['i']; o_g = glyf['o']
i_center = (i_g.xMin + i_g.xMax) / 2
o_center = (o_g.xMin + o_g.xMax) / 2
kern_io = round(i_center - o_center - hm['i'][0])
kern = newTable('kern'); kern.version = 0
kt = KernTable_format_0(); kt.coverage = 1; kt.format = 0; kt.tupleIndex = None
kt.kernTable = {('i', 'o'): kern_io, ('i', 'ocircumflex'): kern_io, ('i', 'otilde'): kern_io, ('i', 'O'): kern_io}
kern.kernTables = [kt]
f['kern'] = kern
print('kern io', kern_io)
f.save(dst)
print('ok', len(order), 'glyphs')
