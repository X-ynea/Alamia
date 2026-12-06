# Import d'un personnage Meshy très dense, allègement, texture de couleur seule, export .blend pour la suite
import bpy,sys,os
f,out,tgt=sys.argv[sys.argv.index('--')+1:]; tgt=int(tgt)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
for o in list(bpy.data.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
o=bpy.data.objects[0]; bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
n=len(o.data.polygons)
for r in (0.1, None):
    cur=sum(len(p.vertices)-2 for p in o.data.polygons)
    ratio = r if r else tgt/cur
    if cur*ratio < tgt*0.9 and r: continue
    m=o.modifiers.new('d','DECIMATE'); m.ratio=ratio; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
d=os.path.dirname(f)
for mat in [s.material for s in o.material_slots if s.material]:
    nt=mat.node_tree; b=next(x for x in nt.nodes if x.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha'):
        for l in list(b.inputs[inp].links): nt.links.remove(l)
for im in bpy.data.images:
    if im.size[0]>1024: im.scale(1024,1024)
    im.pack()
print('OK',n,'->',len(o.data.polygons),tuple(round(x,2) for x in o.dimensions))
bpy.ops.wm.save_as_mainfile(filepath=out)
