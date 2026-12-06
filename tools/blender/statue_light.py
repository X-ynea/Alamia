# Éclaircit les statues de glace : la texture du nœud « statue » est remontée vers le givre
# (les sombres remontent plus que les clairs, les nuances restent lisibles), et les éléments de glace du pied aussi.
import bpy,sys,os,numpy as np
a=sys.argv[sys.argv.index('--')+1:]; k=float(a[0])
for f in a[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    done=set()
    for o in bpy.context.scene.objects:
        if o.type!='MESH': continue
        for m in o.data.materials:
            if not m or not m.use_nodes: continue
            for n in m.node_tree.nodes:
                if n.type=='TEX_IMAGE' and n.image and n.image.name not in done:
                    im=n.image; w,h=im.size; p=np.array(im.pixels[:],dtype=np.float32).reshape(-1,4)
                    p[:,:3]=1-(1-p[:,:3])*k; im.pixels[:]=p.ravel(); im.update(); done.add(im.name)
            b=m.node_tree.nodes.get('Principled BSDF')
            if b and o.name.startswith('glace_'):
                c=b.inputs['Base Color'].default_value; b.inputs['Base Color'].default_value=[1-(1-c[i])*k for i in range(3)]+[1]
    bpy.ops.export_scene.gltf(filepath=f,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('OK',os.path.basename(f),len(done),flush=True)
