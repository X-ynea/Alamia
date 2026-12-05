import bpy, sys, os, mathutils
f,tex,out,L,tgt=sys.argv[sys.argv.index('--')+1:]; L=float(L); tgt=int(tgt)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
for o in list(bpy.data.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
o=[x for x in bpy.data.objects][0]; o.name='crabe_glace'; bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
tris=sum(len(p.vertices)-2 for p in o.data.polygons)
if tris>tgt*1.15:
    m=o.modifiers.new('dec','DECIMATE'); m.ratio=tgt/tris; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='dec')
img=bpy.data.images.load(tex)
for mat in [s.material for s in o.material_slots if s.material]:
    nt=mat.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha','Emission Color'):
        for l in list(b.inputs[inp].links): nt.links.remove(l)
    b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.35; b.inputs['Emission Strength'].default_value=0
    t=next((l.from_node for l in b.inputs['Base Color'].links if l.from_node.type=='TEX_IMAGE'),None)
    if t is None: t=nt.nodes.new('ShaderNodeTexImage'); nt.links.new(t.outputs['Color'],b.inputs['Base Color'])
    t.image=img
pts=[mathutils.Vector(c) for c in o.bound_box]
mn=mathutils.Vector([min(p[k] for p in pts) for k in range(3)]); mx=mathutils.Vector([max(p[k] for p in pts) for k in range(3)])
k=L/max(mx.x-mn.x,mx.y-mn.y)
o.data.transform(mathutils.Matrix.Translation(-mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))))
o.scale=(k,k,k); bpy.ops.object.transform_apply(scale=True)
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
print('OK',tris,'->',sum(len(p.vertices)-2 for p in o.data.polygons),'dims',tuple(round(x*k,2) for x in (mx-mn)),os.path.getsize(out)//1024,'k')
