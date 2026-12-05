import bpy, bmesh, sys, math, mathutils
from mathutils import Vector as V
src,out=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
o=[x for x in bpy.context.scene.objects if x.type=='MESH'][0]; o.name='ael_manteau'
me=o.data; zs=[v.co.z for v in me.vertices]; z0,z1=min(zs),max(zs); H=z1-z0
srgb=lambda c:[x**2.2 for x in c]
top=srgb((0.93,0.96,1.0)); bot=srgb((0.60,0.74,0.95))
ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT')
for v in me.vertices:
    t=min(1,max(0,(v.co.z-z0)/H)); t=t**0.6
    ca.data[v.index].color=[bot[i]+(top[i]-bot[i])*t for i in range(3)]+[1]
m=bpy.data.materials.new('ael_manteau'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name='Col'; nt.links.new(at.outputs['Color'],b.inputs['Base Color'])
b.inputs['Roughness'].default_value=0.7; b.inputs['Emission Color'].default_value=tuple(srgb((0.55,0.75,1.0)))+(1,); b.inputs['Emission Strength'].default_value=0.15
me.materials.clear(); me.materials.append(m)
# chest: front-most point around 62% height
zc=z0+0.60*H; band=[v.co for v in me.vertices if abs(v.co.z-zc)<0.03*H]
fy=min(p.y for p in band); cx=sum(p.x for p in band)/len(band)
def flame(name,h,w,col,emit):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=10,v_segments=8,radius=1)
    for vv in bm.verts:
        x,y,z=vv.co
        if z>0: s=(1-z)**1.4; vv.co=V((x*s,y*s,z*2.2))  # étire en pointe
        vv.co.x*=w; vv.co.y*=w*0.3; vv.co.z*=h/3.2
    mm=bpy.data.meshes.new(name); bm.to_mesh(mm); bm.free()
    ob=bpy.data.objects.new(name,mm); bpy.context.scene.collection.objects.link(ob)
    mt=bpy.data.materials.new(name); mt.use_nodes=True; bb=mt.node_tree.nodes['Principled BSDF']
    c=tuple(srgb(col))+(1,); bb.inputs['Base Color'].default_value=c; bb.inputs['Emission Color'].default_value=c; bb.inputs['Emission Strength'].default_value=emit
    mm.materials.append(mt)
    for p in mm.polygons: p.use_smooth=True
    return ob
hz=zc; f1=flame('coeur_flamme',0.13*H,0.04*H,(0.45,0.75,1.0),3.0); f1.location=V((cx,fy+0.004*H,hz))
f2=flame('coeur_noyau',0.065*H,0.02*H,(0.85,0.95,1.0),4.0); f2.location=V((cx,fy-0.008*H,hz-0.012*H))
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False)
print('OK chest',round(cx,3),round(fy,3),round(hz,3))
