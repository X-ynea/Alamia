import bpy, sys, os, json, mathutils, math
args=sys.argv[sys.argv.index('--')+1:]; survey, specf, outdir, texdir = args
items={x['i']:x for x in json.load(open(survey))}
spec=json.load(open(specf))
os.makedirs(outdir,exist_ok=True); os.makedirs(texdir,exist_ok=True)
for key,cfg in spec.items():
    i=cfg['i']; f=items[i]['f']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=f)
    for o in list(bpy.data.objects):
        if o.type!='MESH': bpy.data.objects.remove(o)
    ms=list(bpy.data.objects)
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active=ms[0]
    if len(ms)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; o.name=key
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    tris=sum(len(p.vertices)-2 for p in o.data.polygons)
    tgt=cfg.get('tris',5000)
    if tris>tgt*1.15:
        m=o.modifiers.new('dec','DECIMATE'); m.ratio=tgt/tris; m.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier='dec')
    # textures: base color only, downscaled
    res=cfg.get('tex',1024)
    for mat in [s.material for s in o.material_slots if s.material]:
        nt=mat.node_tree; b=next((n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        for inp in ('Normal','Metallic','Roughness','Alpha'):
            for l in list(b.inputs[inp].links): nt.links.remove(l)
        b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=cfg.get('rough',0.8)
        for l in b.inputs['Base Color'].links:
            n=l.from_node
            if n.type=='TEX_IMAGE' and n.image and n.image.size[0]>res:
                im=n.image; im.scale(res,res); p=os.path.join(texdir,key+'.png'); im.filepath_raw=p; im.file_format='PNG'; im.save(); 
    # scale: largest of target height / length
    bpy.context.view_layer.update()
    pts=[o.matrix_world@mathutils.Vector(c) for c in o.bound_box]
    mn=mathutils.Vector([min(p[k] for p in pts) for k in range(3)]); mx=mathutils.Vector([max(p[k] for p in pts) for k in range(3)])
    dims=mx-mn
    if 'h' in cfg: k=cfg['h']/dims.z
    elif 'l' in cfg: k=cfg['l']/max(dims.x,dims.y)
    else: k=1
    # origin bottom center
    o.data.transform(mathutils.Matrix.Translation(-mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))))
    o.location=(0,0,0); o.scale=(k,k,k)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    after=sum(len(p.vertices)-2 for p in o.data.polygons)
    sub=os.path.join(outdir,cfg['dir']); os.makedirs(sub,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(sub,key+'.glb'),export_format='GLB',export_animations=False,export_image_format='AUTO')
    print('OK',key,tris,'->',after,'dims',tuple(round(x*k,2) for x in dims),flush=True)
