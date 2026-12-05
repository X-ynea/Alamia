import bpy, sys, json, mathutils, math, os
args=sys.argv[sys.argv.index('--')+1:]; blend, outdir, spec = args
spec=json.loads(open(spec).read())
for out, cfg in spec.items():
    bpy.ops.wm.open_mainfile(filepath=blend)
    names=cfg['objets']
    def desc(o): return [o]+[d for c in o.children for d in desc(c)]
    keep=set()
    for n in names: keep|=set(x.name for x in desc(bpy.data.objects[n]))
    for o in list(bpy.data.objects):
        if o.name not in keep: bpy.data.objects.remove(o)
    tops=[bpy.data.objects[n] for n in names]
    bpy.context.view_layer.update()
    vis=[o for o in bpy.data.objects if o.type=='MESH' and 'colonly' not in o.name]
    pts=[o.matrix_world@mathutils.Vector(c) for o in vis for c in o.bound_box]
    mn=mathutils.Vector([min(p[i] for p in pts) for i in range(3)]); mx=mathutils.Vector([max(p[i] for p in pts) for i in range(3)])
    off=mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
    root=bpy.data.objects.new(out,None); bpy.context.scene.collection.objects.link(root)
    for t in tops:
        mw=t.matrix_world.copy(); t.parent=root; t.matrix_world=mathutils.Matrix.Translation(-off)@mw
    if cfg.get('retourne'):
        root.rotation_euler=(0,math.pi,0); bpy.context.view_layer.update()
        pts=[o.matrix_world@mathutils.Vector(c) for o in vis for c in o.bound_box]; root.location.z-=min(p.z for p in pts)
    bpy.ops.export_scene.gltf(filepath=os.path.join(outdir,out+'.glb'),export_format='GLB',export_animations=False,export_extras=False)
    print('OK',out,tuple(round(x,2) for x in (mx-mn)))
