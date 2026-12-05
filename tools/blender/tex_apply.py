# <info.json> <recolor.json> <plan.json> <outroot>
import bpy, sys, os, json, mathutils
a=sys.argv[sys.argv.index('--')+1:]; info=json.load(open(a[0])); rc=json.load(open(a[1])); plan=json.load(open(a[2])); outroot=a[3]
for key,inf in info.items():
    cfg=plan['models'].get(key,{})
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=inf['glb'])
    if 'flat' in cfg:
        for o in [x for x in bpy.context.scene.objects if x.type=='MESH']:
            if not o.data.materials:
                m=bpy.data.materials.new(key); m.use_nodes=True; o.data.materials.append(m)
    i=0
    for mat in bpy.data.materials:
        if not mat.use_nodes: continue
        b=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        links=list(b.inputs['Base Color'].links)
        for l in links:
            n=l.from_node
            if n.type=='TEX_IMAGE' and n.image:
                src=inf['imgs'][i] if i<len(inf['imgs']) else None; i+=1
                if src and src in rc['map']:
                    n.image=bpy.data.images.load(rc['map'][src])
        if not links and 'flat' in cfg:
            c=cfg['flat']; col=rc['flat'][c] if isinstance(c,str) else c; col=[x**2.2 for x in col]
            b.inputs['Base Color'].default_value=tuple(col)+(1,)
            b.inputs['Roughness'].default_value=cfg.get('rough',0.5)
            if cfg.get('emit'): b.inputs['Emission Color'].default_value=tuple(col)+(1,); b.inputs['Emission Strength'].default_value=cfg['emit']
    if not bpy.data.materials and 'flat' in cfg:
        pass
    if 'L' in cfg:
        ms=[o for o in bpy.context.scene.objects if o.type=='MESH']
        pts=[o.matrix_world@mathutils.Vector(c) for o in ms for c in o.bound_box]
        d=max(max(p[k] for p in pts)-min(p[k] for p in pts) for k in range(3)); k=cfg['L']/d
        for o in bpy.context.scene.objects:
            if o.parent is None: o.scale=tuple(x*k for x in o.scale); o.location*=k
    sub=os.path.join(outroot,os.path.basename(os.path.dirname(inf['glb']))); os.makedirs(sub,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(sub,key+'.glb'),export_format='GLB',export_animations=False)
    print('AP',key,flush=True)
