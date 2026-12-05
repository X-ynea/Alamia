# extract base color textures from glbs: <glbroot> <outdir>
import bpy, sys, os, glob, json
a=sys.argv[sys.argv.index('--')+1:]; root,out=a; os.makedirs(out,exist_ok=True); info={}
for f in sorted(glob.glob(root+'/*/*.glb')):
    key=os.path.basename(f)[:-4]
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    imgs=[]
    for mat in bpy.data.materials:
        if not mat.use_nodes: continue
        b=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        for l in b.inputs['Base Color'].links:
            n=l.from_node
            if n.type=='TEX_IMAGE' and n.image:
                p=os.path.join(out,f'{key}__{len(imgs)}.png'); n.image.filepath_raw=p; n.image.file_format='PNG'; n.image.save(); imgs.append(p)
    col=None
    if not imgs:
        mats=[m for m in bpy.data.materials if m.use_nodes]
        if mats:
            b=next((n for n in mats[0].node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
            if b: col=list(b.inputs['Base Color'].default_value)[:3]
    info[key]={'glb':f,'imgs':imgs,'col':col}
    print('EX',key,len(imgs),flush=True)
json.dump(info,open(os.path.join(out,'info.json'),'w'),indent=1)
