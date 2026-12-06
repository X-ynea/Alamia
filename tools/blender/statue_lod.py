# Allège le maillage « statue » d'un fichier de statue (le socle de glace ne change pas).
import bpy,sys,os
a=sys.argv[sys.argv.index('--')+1:]; tgt=int(a[0])
for f in a[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    o=bpy.data.objects.get('statue'); n0=len(o.data.polygons)
    bpy.context.view_layer.objects.active=o
    m=o.modifiers.new('d','DECIMATE'); m.ratio=tgt/n0; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.export_scene.gltf(filepath=f,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('OK',os.path.basename(f),n0,'->',len(o.data.polygons),os.path.getsize(f)//1024,'k',flush=True)
