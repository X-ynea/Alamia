import bpy, sys, glob, os
a=sys.argv[sys.argv.index('--')+1:]
for f in a:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    for im in bpy.data.images:
        if im.size[0]>1024: im.scale(1024,int(1024*im.size[1]/im.size[0]))
    for mat in bpy.data.materials:  # drop any non-basecolor texture links
        if not mat.use_nodes: continue
        b=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        for inp in ('Normal','Metallic','Roughness','Alpha','Emission Color'):
            for l in list(b.inputs[inp].links):
                if l.from_node.type in ('TEX_IMAGE','NORMAL_MAP','SEPARATE_COLOR','SEPRGB'): mat.node_tree.links.remove(l)
    bpy.ops.export_scene.gltf(filepath=f,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('RZ',os.path.basename(f),os.path.getsize(f)//1024,'k',flush=True)
