# Statue du Gardien au torse vide : son âme en est sortie (c'est le golem). Cavité ouverte dans la poitrine,
# bords déchiquetés, intérieur bleu nuit, fissures sombres qui rayonnent autour (couleurs de sommets).
import bpy,bmesh,sys,math,random
from mathutils import Vector as V, noise
src,out=sys.argv[sys.argv.index('--')+1:]
random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
o=bpy.data.objects['statue']; me=o.data
P=[o.matrix_world@v.co for v in me.vertices]; zs=[p.z for p in P]; z0,z1=min(zs),max(zs); H=z1-z0
zc=z0+0.70*H
band=[p for p in P if abs(p.z-zc)<0.03*H and abs(p.x)<0.15]
fy=min(p.y for p in band); by=max(p.y for p in band); cx=sum(p.x for p in band)/len(band)
depth=by-fy
print('chest',round(cx,3),round(fy,3),round(by,3),round(zc,3),flush=True)
# découpe : ellipsoïde bosselé, à cheval sur la face avant
bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1)
for v in bm.verts:
    n=noise.noise(v.co*2.3); v.co*=1+0.45*n
    v.co.x*=0.12; v.co.z*=0.16; v.co.y*=max(0.10,depth*0.5)
cm=bpy.data.meshes.new('cut'); bm.to_mesh(cm); bm.free()
cut=bpy.data.objects.new('cut',cm); bpy.context.scene.collection.objects.link(cut)
cut.location=o.matrix_world.inverted()@V((cx,fy+depth*0.28,zc))
cut.matrix_world=o.matrix_world@__import__('mathutils').Matrix.Translation(cut.location)
inner=bpy.data.materials.new('cavite'); inner.use_nodes=True; b=inner.node_tree.nodes['Principled BSDF']
b.inputs['Base Color'].default_value=(0.004,0.008,0.02,1); b.inputs['Roughness'].default_value=0.9
cm.materials.append(inner)
md=o.modifiers.new('b','BOOLEAN'); md.operation='DIFFERENCE'; md.object=cut; md.solver='EXACT'; md.material_mode='TRANSFER'
bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier='b')
bpy.data.objects.remove(cut)
# fissures : stries sombres qui rayonnent depuis la cavité
ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT')
C=o.matrix_world.inverted()@V((cx,fy,zc))
rays=[i*2*math.pi/9+random.uniform(-0.25,0.25) for i in range(9)]; lens=[random.uniform(0.25,0.45) for _ in rays]
for v in me.vertices:
    d=v.co-C; r=math.hypot(d.x,d.z)
    k=1.0
    if r<0.45 and v.co.y<C.y+depth*0.7:
        a=math.atan2(d.z,d.x)
        for t,L in zip(rays,lens):
            dl=abs((a-t+math.pi)%(2*math.pi)-math.pi)*r
            if r<L and dl<0.03*(1-r/L)+0.008: k=min(k,0.30+0.7*(r/L))
        if r<0.17: k=min(k,0.45+r*3)
    ca.data[v.index].color=(k,k,k,1)
for m in me.materials:
    if m and m.use_nodes and m.name!='cavite':
        nt=m.node_tree; bb=nt.nodes['Principled BSDF']; tex=next((l.from_node for l in bb.inputs['Base Color'].links),None)
        vc=nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name='Col'
        mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'; mix.blend_type='MULTIPLY'; mix.inputs[0].default_value=1
        if tex: nt.links.new(tex.outputs['Color'],mix.inputs[6])
        nt.links.new(vc.outputs['Color'],mix.inputs[7]); nt.links.new(mix.outputs[2],bb.inputs['Base Color'])
o.name='statue'
im=bpy.data.materials.new('glace_eclat'); im.use_nodes=True; ib=im.node_tree.nodes['Principled BSDF']
ib.inputs['Base Color'].default_value=(0.50,0.68,0.90,1); ib.inputs['Roughness'].default_value=0.15
W=o.matrix_world; Cw=V((cx,fy,zc))
for i in range(8):
    t=i*2*math.pi/8+random.uniform(-0.3,0.3)
    rx,rz=0.10*math.cos(t),0.14*math.sin(t)
    base=Cw+V((rx*1.1,depth*0.05,rz*1.1))
    dirv=V((math.cos(t)*0.6,-1.0,math.sin(t)*0.6)).normalized()
    L=random.uniform(0.10,0.18); w=random.uniform(0.022,0.035)
    bm2=bmesh.new(); bmesh.ops.create_cone(bm2,cap_ends=True,segments=4,radius1=w,radius2=0,depth=L)
    for v in bm2.verts: v.co.z+=L/2
    mm=bpy.data.meshes.new('eclat'); bm2.to_mesh(mm); bm2.free(); mm.materials.append(im)
    ob=bpy.data.objects.new('glace_eclat_%d'%i,mm); bpy.context.scene.collection.objects.link(ob)
    ob.location=base; ob.rotation_euler=V((0,0,1)).rotation_difference(dirv).to_euler()
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
print('OK',len(me.polygons),flush=True)
