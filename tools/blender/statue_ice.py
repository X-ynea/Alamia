import bpy, sys, os, math, random, mathutils, json, glob
from mathutils import Vector as V
a=sys.argv[sys.argv.index('--')+1:]; sdir, crystal, slab, outdir, col = a; col=json.loads(col)
os.makedirs(outdir,exist_ok=True)
for f in sorted(glob.glob(sdir+'/*.glb')):
    name=os.path.basename(f)[:-4]; random.seed(name)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
    st=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
    for m in st.data.materials:
        b=m.node_tree.nodes.get('Principled BSDF'); b.inputs['Roughness'].default_value=0.3
        if col: b.inputs['Base Color'].default_value=tuple(x**2.2 for x in col)+(1,)
    pts=[st.matrix_world@V(c) for c in st.bound_box]; H=max(p.z for p in pts)
    # footprint: vertices below 15% height
    low=[st.matrix_world@v.co for v in st.data.vertices if (st.matrix_world@v.co).z<0.15*H]
    cx=sum(p.x for p in low)/len(low); cy=sum(p.y for p in low)/len(low)
    rx=max(abs(p.x-cx) for p in low); ry=max(abs(p.y-cy) for p in low); R=max(rx,ry,0.12)
    k=H/1.75
    # slab
    bpy.ops.import_scene.gltf(filepath=slab); sl=bpy.context.selected_objects[0]
    for o in bpy.context.selected_objects:
        if o.type=='MESH': sl=o
    sp=[sl.matrix_world@V(c) for c in sl.bound_box]; w=max(max(p.x for p in sp)-min(p.x for p in sp),max(p.y for p in sp)-min(p.y for p in sp)); h=max(p.z for p in sp)-min(p.z for p in sp)
    s=(2*R+0.35*k)/w; sl.scale=(s,s,0.07*k/h); sl.location=(cx,cy,-0.03*k); sl.rotation_euler=(0,0,random.uniform(0,6.28)); sl.name='glace_socle'
    n=random.choice([4,5,6]); first=None
    for i in range(n):
        if first is None:
            bpy.ops.import_scene.gltf(filepath=crystal); c=[o for o in bpy.context.selected_objects if o.type=='MESH'][0]; first=c
            for o in list(bpy.context.selected_objects):
                if o is not c: c.parent=None
        else:
            c=bpy.data.objects.new('cr',first.data); bpy.context.scene.collection.objects.link(c)
        ang=2*math.pi*i/n+random.uniform(-0.4,0.4); r=R*random.uniform(0.7,1.15)
        sc=k*random.uniform(0.14,0.26)
        c.scale=(sc,sc,sc*random.uniform(0.9,1.4)); c.rotation_euler=(random.uniform(-0.35,0.35),random.uniform(-0.35,0.35),random.uniform(0,6.28))
        c.location=(cx+math.cos(ang)*r, cy+math.sin(ang)*r, -0.02*k); c.name=f'glace_cristal_{i}'
    bpy.ops.export_scene.gltf(filepath=os.path.join(outdir,name+'.glb'),export_format='GLB',export_animations=False)
    print('OK',name,round(R,2),n,flush=True)
