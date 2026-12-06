# Golem A4 : l'âme du Gardien de la Vertu corrompue par Tav. Assemblé avec les blocs de glace de l'autrice,
# sa statue « poing levé » prise dans le torse, et des pics séparés (pic_1…) qui peuvent tomber et repousser.
import bpy, sys, math, os
from mathutils import Vector as V, Euler, Matrix
R,out=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
def load(path, keep=None, dec=None, uniform=False):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path)
    new=[o for o in bpy.data.objects if o not in before]
    keepo=None
    for o in new:
        if o.type=='MESH' and (keep is None or o.name.startswith(keep)): keepo=o
    for o in new:
        if o is not keepo: bpy.data.objects.remove(o)
    o=keepo; o.parent=None; o.matrix_world=Matrix.Identity(4)
    if dec:
        bpy.context.view_layer.objects.active=o
        m=o.modifiers.new('d','DECIMATE'); m.ratio=dec/ (len(o.data.polygons)); m.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier='d')
    # normalise : centre de la base à l'origine, taille 1×1×1
    pts=[V(c) for c in o.bound_box]; mn=V([min(p[i] for p in pts) for i in range(3)]); mx=V([max(p[i] for p in pts) for i in range(3)])
    o.data.transform(Matrix.Translation(-V(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))))
    d=mx-mn; o.data.transform(Matrix.Diagonal((1/d.z,1/d.z,1/d.z,1)) if uniform else Matrix.Diagonal((1/d.x,1/d.y,1/d.z,1)))
    return o
blocA=load(R+'/glace/glace_2.glb',dec=1500); blocB=load(R+'/glace/glace_1.glb',dec=1500)
pic=load(R+'/glace/stalagmite.glb',dec=300)
statue=load(R+'/statues/statue_poing_leve.glb',keep='statue',dec=4500,uniform=True)
col=bpy.context.scene.collection
def part(name,src,size,loc,rot=(0,0,0)):
    o=bpy.data.objects.new(name,src.data); col.objects.link(o)
    o.scale=size; o.location=loc; o.rotation_euler=Euler([math.radians(a) for a in rot]); return o
# corps (avant = −Y, soit +Z dans Godot)
part('jambe_g',blocB,(1.2,1.2,2.1),(-0.85,0,0),(0,0,8))
part('jambe_d',blocB,(1.2,1.2,2.1),(0.85,0,0),(0,0,-12))
part('bassin',blocA,(2.4,1.6,1.0),(0,0.05,1.8))
part('torse',blocA,(3.2,2.0,2.5),(0,0.35,2.45),(4,0,180))
part('torse_haut',blocB,(2.6,1.6,1.3),(0,0.65,3.95),(-6,0,25))
part('epaule_g',blocB,(1.4,1.4,1.2),(-1.9,0.2,3.9),(0,-10,0))
part('epaule_d',blocB,(1.4,1.4,1.2),(1.9,0.2,3.9),(0,10,0))
part('bras_g',blocA,(1.0,1.0,2.8),(-2.25,0.1,1.2),(0,6,0))
part('bras_d',blocA,(1.0,1.0,2.8),(2.25,0.1,1.2),(0,-6,0))
part('poing_g',blocB,(1.3,1.3,1.0),(-2.35,0,0.35))
part('poing_d',blocB,(1.3,1.3,1.0),(2.35,0,0.35))
part('tete',blocB,(1.1,1.0,0.95),(0,-0.05,4.85),(8,0,0))
# le Gardien pris dans la glace : il dépasse du torse, bras levé
g=bpy.data.objects.new('gardien_prisonnier',statue.data); col.objects.link(g)
g.scale=(2.6,2.6,2.6); g.location=(0,-0.78,1.75); g.rotation_euler=(math.radians(-6),0,0)
# pics : base à l'origine, pointe vers +Z locale → orientés vers l'extérieur
pics=[((-1.9,0.3,4.6),(-25,-35,0),1.4),((-1.5,0.7,4.5),(-45,-15,0),1.1),((1.9,0.3,4.6),(-25,35,0),1.4),((1.5,0.7,4.5),(-45,15,0),1.1),
      ((0,0.2,5.7),(-10,0,0),1.0),((-0.35,0.35,5.5),(-30,-25,0),0.8),((0.35,0.35,5.5),(-30,25,0),0.8),
      ((-0.6,1.2,3.6),(-75,-15,0),1.3),((0.6,1.2,3.6),(-75,15,0),1.3),((0,1.25,2.8),(-80,0,0),1.2),
      ((-2.7,0.3,1.9),(-10,-70,0),0.9),((2.7,0.3,1.9),(-10,70,0),0.9),((-2.75,0.2,0.6),(0,-80,0),0.7),((2.75,0.2,0.6),(0,80,0),0.7)]
for i,(loc,rot,h) in enumerate(pics,1):
    part(f'pic_{i}',pic,(0.28*h,0.28*h,1.6*h),loc,rot)
for o in (blocA,blocB,pic,statue): bpy.data.objects.remove(o)
# matériau du Gardien prisonnier : plus sombre et plus froid, pour qu'on devine une silhouette dans la glace
m=bpy.data.materials.new('gardien_ame'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
b.inputs['Base Color'].default_value=(0.03,0.07,0.17,1); b.inputs['Roughness'].default_value=0.3
b.inputs['Emission Color'].default_value=(0.15,0.35,0.9,1); b.inputs['Emission Strength'].default_value=0.12
g.data.materials.clear(); g.data.materials.append(m)
# hauteur finale : 6 m, pics compris (échelle appliquée aux parties, racine à 1)
bpy.context.view_layer.update()
top=max((o.matrix_world@V(c)).z for o in bpy.data.objects if o.type=='MESH' for c in o.bound_box); k=6.0/top
for o in [x for x in bpy.data.objects if x.type=='MESH']:
    o.location=o.location*k; o.scale=o.scale*k
root=bpy.data.objects.new('golem_gardien',None); col.objects.link(root)
for o in [x for x in bpy.data.objects if x.type=='MESH']: o.parent=root
bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
pts=[o.matrix_world@V(c) for o in bpy.data.objects if o.type=='MESH' for c in o.bound_box]
print('OK h',round(max(p.z for p in pts),2),'w',round(max(p.x for p in pts)-min(p.x for p in pts),2),os.path.getsize(out)//1024,'k')
