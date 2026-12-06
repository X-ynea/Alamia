# Socle de glace simple au pied d'une statue : une dalle à facettes et quelques cristaux prismatiques,
# en aplat bleu glace. Remplace les éléments « glace_* » existants.
import bpy, bmesh, sys, os, math, random
from mathutils import Vector as V
files=sys.argv[sys.argv.index('--')+1:]
srgb=lambda c:tuple(x**2.2 for x in c)
def mat(name,col,rough):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=srgb(col)+(1,); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=0
    return m
def obj(name,bm,m):
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m)
    for p in me.polygons: p.use_smooth=False
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); return o
def slab(R,h,n=7):
    bm=bmesh.new(); top=[];bot=[]
    for i in range(n):
        a=2*math.pi*i/n+random.uniform(-0.2,0.2); r=R*random.uniform(0.85,1.1)
        top.append(bm.verts.new((r*math.cos(a),r*math.sin(a),h*random.uniform(0.8,1.0)))); bot.append(bm.verts.new((r*1.05*math.cos(a),r*1.05*math.sin(a),-0.02)))
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    for i in range(n): bm.faces.new((bot[i],bot[(i+1)%n],top[(i+1)%n],top[i]))
    return bm
def crystal(r,h,n=5):
    bm=bmesh.new(); ring=[bm.verts.new((r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),0)) for i in range(n)]
    mid=[bm.verts.new((r*0.9*math.cos(2*math.pi*i/n),r*0.9*math.sin(2*math.pi*i/n),h*0.7)) for i in range(n)]
    tip=bm.verts.new((0,0,h)); bm.faces.new(list(reversed(ring)))
    for i in range(n):
        bm.faces.new((ring[i],ring[(i+1)%n],mid[(i+1)%n],mid[i])); bm.faces.new((mid[i],mid[(i+1)%n],tip))
    return bm
for f in files:
    name=os.path.basename(f)[:-4]; random.seed(name)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    for o in list(bpy.context.scene.objects):
        if o.name.startswith('glace_') or o.name.startswith('cr'): bpy.data.objects.remove(o)
    st=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
    P=[st.matrix_world@v.co for v in st.data.vertices]; H=max(p.z for p in P)
    low=[p for p in P if p.z<0.12*H]; cx=sum(p.x for p in low)/len(low); cy=sum(p.y for p in low)/len(low)
    R=max(max(math.hypot(p.x-cx,p.y-cy) for p in low),0.15)+0.12
    k=H/1.75
    mS=mat('glace_dalle',(0.78,0.88,0.96),0.25); mC=mat('glace_cristal',(0.62,0.80,0.95),0.15)
    s=obj('glace_socle',slab(R,0.06*max(k,0.7)),mS); s.location=(cx,cy,0)
    n=random.choice([3,4,5]); base=random.uniform(0,6.28)
    for i in range(n):
        a=base+2*math.pi*i/n+random.uniform(-0.5,0.5); r=R*random.uniform(0.75,0.95)
        hc=random.uniform(0.18,0.38)*max(k,0.7)
        c=obj(f'glace_cristal_{i}',crystal(hc*0.22,hc),mC)
        c.location=(cx+r*math.cos(a),cy+r*math.sin(a),0.02)
        c.rotation_euler=(math.cos(a)*random.uniform(0.15,0.4)*-1*0+random.uniform(-0.1,0.1),0,0)
        # penche vers l'extérieur
        out=V((math.cos(a),math.sin(a),0)); ax=V((0,0,1)).cross(out).normalized(); c.rotation_mode='AXIS_ANGLE'; c.rotation_axis_angle=(random.uniform(0.15,0.4),ax.x,ax.y,ax.z)
    bpy.ops.export_scene.gltf(filepath=f,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('OK',name,n,os.path.getsize(f)//1024,'k',flush=True)
