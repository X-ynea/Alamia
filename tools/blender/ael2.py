# Aël (modèle Meshy de l'autrice) : mise à 1 m, origine au pied, et ajout du cœur (flamme bleue, comme le HUD).
import bpy, bmesh, sys, mathutils
from mathutils import Vector as V
src,out,Hm=sys.argv[sys.argv.index('--')+1:]; Hm=float(Hm)
bpy.ops.wm.open_mainfile(filepath=src)
o=[x for x in bpy.data.objects if x.type=='MESH'][0]; o.name='ael_manteau'
for m in [s.material for s in o.material_slots if s.material]:
    b=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'); b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.6
pts=[V(c) for c in o.bound_box]; mn=V([min(p[i] for p in pts) for i in range(3)]); mx=V([max(p[i] for p in pts) for i in range(3)])
k=Hm/(mx.z-mn.z)
o.data.transform(mathutils.Matrix.Translation(-V(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z)))); o.data.transform(mathutils.Matrix.Diagonal((k,k,k,1)))
me=o.data; zs=[v.co.z for v in me.vertices]; z0,z1=min(zs),max(zs); H=z1-z0
srgb=lambda c:[x**2.2 for x in c]
zc=z0+float(sys.argv[-1] if False else 0.62)*H
band=[v.co for v in me.vertices if abs(v.co.z-zc)<0.03*H and abs(v.co.x)<0.12*H]
fy=min(p.y for p in band); front=[p for p in band if p.y<fy+0.03*H]; cx=sum(p.x for p in front)/len(front)
def flame(name,h,w,col,emit):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=10,v_segments=8,radius=1)
    for vv in bm.verts:
        x,y,z=vv.co
        if z>0: s=(1-z)**1.4; vv.co=V((x*s,y*s,z*2.2))
        vv.co.x*=w; vv.co.y*=w*0.3; vv.co.z*=h/3.2
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free()
    ob=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(ob)
    mt=bpy.data.materials.new(name); mt.use_nodes=True; bb=mt.node_tree.nodes['Principled BSDF']
    c=tuple(srgb(col))+(1,); bb.inputs['Base Color'].default_value=c; bb.inputs['Emission Color'].default_value=c; bb.inputs['Emission Strength'].default_value=emit
    mm.materials.append(mt)
    for p in mm.polygons: p.use_smooth=True
    return ob
f1=flame('coeur_flamme',0.13*H,0.04*H,(0.45,0.75,1.0),3.0); f1.location=V((cx,fy-0.004*H,zc))
f2=flame('coeur_noyau',0.065*H,0.02*H,(0.85,0.95,1.0),4.0); f2.location=V((cx,fy-0.012*H,zc-0.012*H))
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
print('OK chest y',round(fy,3),'z',round(zc,3))
