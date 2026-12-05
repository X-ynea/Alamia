import bpy, sys, os, mathutils
f,out,h,tgt=sys.argv[sys.argv.index('--')+1:]; h=float(h); tgt=int(tgt)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f)
for o in list(bpy.data.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
ms=list(bpy.data.objects)
for o in ms: o.select_set(True)
bpy.context.view_layer.objects.active=ms[0]
if len(ms)>1: bpy.ops.object.join()
o=bpy.context.view_layer.objects.active; o.name='noeud'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
tris=sum(len(p.vertices)-2 for p in o.data.polygons)
if tris>tgt*1.15:
    m=o.modifiers.new('dec','DECIMATE'); m.ratio=tgt/tris; m.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier='dec')
d=os.path.dirname(f)
for mat in [s.material for s in o.material_slots if s.material]:
    nt=mat.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha'):
        for l in list(b.inputs[inp].links): nt.links.remove(l)
    b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.7
    # emission map
    em=[p for p in os.listdir(d) if p.endswith('_emission.png')]
    if em and not b.inputs['Emission Color'].links:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(os.path.join(d,em[0]))
        nt.links.new(t.outputs['Color'],b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value=1.5
for im in bpy.data.images:
    if im.size[0]>1024: im.scale(1024,int(1024*im.size[1]/im.size[0]))
bpy.context.view_layer.update()
pts=[mathutils.Vector(c) for c in o.bound_box]
mn=mathutils.Vector([min(p[k] for p in pts) for k in range(3)]); mx=mathutils.Vector([max(p[k] for p in pts) for k in range(3)])
k=h/(mx.z-mn.z)
o.data.transform(mathutils.Matrix.Translation(-mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))))
o.scale=(k,k,k); bpy.ops.object.transform_apply(scale=True)
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
print('OK',tris,'->',sum(len(p.vertices)-2 for p in o.data.polygons),'dims',tuple(round(x*k,2) for x in (mx-mn)),os.path.getsize(out)//1024,'k')
