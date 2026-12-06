import bpy,sys
src,tex,out,k,kz=sys.argv[sys.argv.index('--')+1:]; k=float(k); kz=float(kz)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
for o in [x for x in bpy.data.objects if x.type=='MESH']:
    o.data.transform(__import__('mathutils').Matrix.Diagonal((k,k,kz,1)))   # glTF importé en Z-up : X et Y = largeur
new=bpy.data.images.load(tex)
for m in bpy.data.materials:
    if m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type=='TEX_IMAGE': n.image=new
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
