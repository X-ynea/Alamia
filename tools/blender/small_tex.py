# Textures en 512 px pour les petits objets (plus grande dimension < 1,6 m).
import bpy,sys,os
from mathutils import Vector as V
for f in sys.argv[sys.argv.index('--')+1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    ms=[o for o in bpy.context.scene.objects if o.type=='MESH']
    if not ms or not bpy.data.images: continue
    P=[o.matrix_world@V(c) for o in ms for c in o.bound_box]; d=max(max(p[i] for p in P)-min(p[i] for p in P) for i in range(3))
    big=[im for im in bpy.data.images if im.size[0]>512]
    if d>=1.6 or not big: continue
    for im in big: im.scale(512,int(512*im.size[1]/im.size[0]))
    s0=os.path.getsize(f)
    bpy.ops.export_scene.gltf(filepath=f,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('TEX',os.path.basename(f),round(d,2),'m',s0//1024,'->',os.path.getsize(f)//1024,'k',flush=True)
