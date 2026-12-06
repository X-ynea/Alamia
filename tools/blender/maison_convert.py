# Modèles Meshy de la maison du Gardien : un objet par entrée (les pièces du lot « misc » sont découpées par leur boîte XZ),
# décimation, texture de couleur seule un peu refroidie (désaturée, légèrement bleutée : maison figée dans le gel),
# origine au centre de la base, face avant vers −Y (= +Z dans Godot), mesures en mètres.
import bpy,bmesh,sys,os,json,glob,numpy as np
from mathutils import Vector as V
a=sys.argv[sys.argv.index('--')+1:]; spec=json.load(open(a[0])); src=a[1]; clusters=json.load(open(a[2])); outd=a[3]; only=a[4:]
os.makedirs(outd,exist_ok=True)
def cool(im,sat=0.6,veil=0.12,dark=1.0):
    p=np.array(im.pixels[:],dtype=np.float32).reshape(-1,4); c=p[:,:3]
    g=(c@np.array([0.3,0.55,0.15],dtype=np.float32))[:,None]
    c=g+(c-g)*sat                       # désaturé
    c=(c*(1-veil)+np.array([0.80,0.88,0.97],dtype=np.float32)*veil)*dark   # voile de givre
    p[:,:3]=np.clip(c,0,1); im.pixels[:]=p.ravel(); im.update()
for name,cfg in spec.items():
    if only and name not in only: continue
    f=glob.glob(f"{src}/{cfg['f']}/*/*.fbx")[0]
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
    for o in list(bpy.data.objects):
        if o.type!='MESH': bpy.data.objects.remove(o)
    ms=list(bpy.data.objects); bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active=ms[0]
    if len(ms)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; o.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if 'c' in cfg:
        b=clusters[cfg['c']]; m=0.004
        bm=bmesh.new(); bm.from_mesh(o.data)
        out=[v for v in bm.verts if not (b[0]-m<=v.co.x<=b[2]+m and b[1]-m<=v.co.z<=b[3]+m)]
        bmesh.ops.delete(bm,geom=out,context='VERTS'); bm.to_mesh(o.data); bm.free()
    n0=len(o.data.polygons); tgt=cfg['tris']
    if n0>tgt*1.15:
        d=o.modifiers.new('d','DECIMATE'); d.ratio=tgt/n0; d.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    for s in o.material_slots:
        mt=s.material; nt=mt.node_tree; bs=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
        for inp in ('Normal','Metallic','Roughness','Alpha','Emission Color'):
            if inp in bs.inputs:
                for l in list(bs.inputs[inp].links): nt.links.remove(l)
        bs.inputs['Roughness'].default_value=0.8; bs.inputs['Metallic'].default_value=0
        if 'Emission Strength' in bs.inputs: bs.inputs['Emission Strength'].default_value=0
        for n in list(nt.nodes):
            if n.type=='TEX_IMAGE' and not any(l.to_node==bs and l.to_socket.name=='Base Color' for l in n.outputs[0].links): nt.nodes.remove(n)
        for n in nt.nodes:
            if n.type=='TEX_IMAGE' and n.image:
                im=n.image; r=cfg.get('tex',1024)
                if im.size[0]>r: im.scale(r,int(r*im.size[1]/im.size[0]))
                cool(im,cfg.get('sat',0.6),cfg.get('veil',0.12),cfg.get('dark',1.0))
    me=o.data; P=[v.co for v in me.vertices]
    mn=V([min(p[i] for p in P) for i in range(3)]); mx=V([max(p[i] for p in P) for i in range(3)]); dim=mx-mn
    k=cfg.get('k') or (cfg['h']/dim.z if 'h' in cfg else cfg['l']/max(dim.x,dim.y))
    off=V(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
    for v in me.vertices: v.co=(v.co-off)*k
    o.location=(0,0,0)
    fp=f"{outd}/{name}.glb"
    bpy.ops.export_scene.gltf(filepath=fp,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('OK',name,len(me.polygons),'tris',tuple(round(x*k,2) for x in dim),os.path.getsize(fp)//1024,'k',flush=True)
