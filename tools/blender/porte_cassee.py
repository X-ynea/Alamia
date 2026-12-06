# Porte arrachée : le battant seul (sans chambranle), coin supérieur brisé en dents de scie, couché au sol avec une légère inclinaison.
import bpy,bmesh,sys,math
from mathutils import Matrix
src,out=sys.argv[sys.argv.index('--')+1:]
import numpy as np
from mathutils import Vector as V
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=src)
o=[x for x in bpy.data.objects if x.type=='MESH'][0]; o.name='porte_cassee'
bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
P=[v.co.copy() for v in o.data.vertices]; mn=V([min(p[i] for p in P) for i in range(3)]); mx=V([max(p[i] for p in P) for i in range(3)])
k=2.1/(mx.z-mn.z); off=V(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
for v in o.data.vertices: v.co=(v.co-off)*k
bm=bmesh.new(); bm.from_mesh(o.data)
def broken(v):
    x,y,z=v.co.x,-v.co.z,v.co.y   # glTF importé : Blender Z = haut ; ici on lit dans le repère Blender directement
    return False
# repère Blender après import glTF : Z haut, −Y avant
def keep(v):
    x,z=v.co.x,v.co.z
    if abs(x)>0.355 or z>1.97: return False          # chambranle et linteau
    # coin haut droit arraché, bord en dents de scie
    saw=0.09*abs(((x*11)%2)-1)
    if z > 1.25+(0.36-x)*1.6 + saw: return False
    return True
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not keep(v)],context='VERTS'); bm.to_mesh(o.data); bm.free()
me=o.data
d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,1500/len(me.polygons)); d.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
for s_ in o.material_slots:
    nt=s_.material.node_tree; bs=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha'):
        for l in list(bs.inputs[inp].links): nt.links.remove(l)
    bs.inputs['Roughness'].default_value=0.8; bs.inputs['Metallic'].default_value=0
    for n in list(nt.nodes):
        if n.type=='TEX_IMAGE' and not any(l.to_socket.name=='Base Color' for l in n.outputs[0].links): nt.nodes.remove(n)
    for n in nt.nodes:
        if n.type=='TEX_IMAGE' and n.image:
            im=n.image; im.scale(512,512); p=np.array(im.pixels[:],dtype=np.float32).reshape(-1,4); c=p[:,:3]
            g=(c@np.array([0.3,0.55,0.15],dtype=np.float32))[:,None]; c=g+(c-g)*0.6; c=c*0.88+np.array([0.80,0.88,0.97],dtype=np.float32)*0.12
            p[:,:3]=np.clip(c,0,1); im.pixels[:]=p.ravel(); im.update()
# couché sur le dos (face avant vers le haut), un peu de travers : un côté repose sur un débris
R=Matrix.Rotation(math.radians(4),4,'Y')@Matrix.Rotation(math.radians(-90),4,'X')
for v in me.vertices: v.co=R@v.co
P=[v.co for v in me.vertices]; mn=[min(p[i] for p in P) for i in range(3)]; mx=[max(p[i] for p in P) for i in range(3)]
for v in me.vertices: v.co.x-=(mn[0]+mx[0])/2; v.co.y-=(mn[1]+mx[1])/2; v.co.z-=mn[2]
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
print('OK',len(me.polygons),[round(mx[i]-mn[i],2) for i in range(3)],flush=True)
