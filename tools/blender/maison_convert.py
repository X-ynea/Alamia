# Modèles Meshy de la maison du Gardien : un objet par entrée (les pièces du lot « misc » sont découpées par leur boîte XZ),
# décimation, texture de couleur seule un peu refroidie (désaturée, légèrement bleutée : maison figée dans le gel),
# origine au centre de la base, face avant vers −Y (= +Z dans Godot), mesures en mètres.
import bpy,bmesh,sys,os,json,glob,numpy as np
from mathutils import Vector as V
a=sys.argv[sys.argv.index('--')+1:]; spec=json.load(open(a[0])); src=a[1]; clusters=json.load(open(a[2])); outd=a[3]; only=a[4:]
os.makedirs(outd,exist_ok=True)
def cool(im,sat=0.6,veil=0.12,dark=1.0,gel_vert=False):
    p=np.array(im.pixels[:],dtype=np.float32).reshape(-1,4); c=p[:,:3].copy()
    g=(c@np.array([0.3,0.55,0.15],dtype=np.float32))[:,None]
    c=g+(c-g)*sat                       # désaturé
    c=(c*(1-veil)+np.array([0.80,0.88,0.97],dtype=np.float32)*veil)*dark   # voile de givre
    if gel_vert:   # mousse et lichen : le vert devient le bleu glace des statues
        o=p[:,:3]; mx=o.max(1); mn=o.min(1); d=mx-mn+1e-6
        h=np.where(mx==o[:,1],(2+(o[:,2]-o[:,0])/d)*60,np.where(mx==o[:,0],((o[:,1]-o[:,2])/d%6)*60,(4+(o[:,0]-o[:,1])/d)*60))
        sv=d/(mx+1e-6)
        m=(np.clip((sv-0.12)*6,0,1)*np.clip(1-np.abs(h-60)/24,0,1)*np.clip((o[:,1]/(o[:,0]+1e-6)-0.78)*6,0,1))[:,None]
        L=(o@np.array([0.3,0.55,0.15],dtype=np.float32))[:,None]
        ice=np.clip(0.55+L*0.8,0,1.1)*np.array([0.62,0.80,0.95],dtype=np.float32)
        c=c*(1-m)+ice*m
    p[:,:3]=np.clip(c,0,1); im.pixels[:]=p.ravel(); im.update()
for name,cfg in spec.items():
    if only and name not in only: continue
    f=glob.glob(f"{src}/{cfg['f']}/*/*.fbx")[0]
    outdir=outd+'/'+cfg['dir'] if 'dir' in cfg else outd; os.makedirs(outdir,exist_ok=True)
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
    if cfg.get('racines_glace'):   # racines (brunes, au pied, hors des murs) -> glace, avant décimation
        me=o.data; im0=next(n.image for n in me.materials[0].node_tree.nodes if n.type=='TEX_IMAGE'); W0,H0=im0.size
        px=np.array(im0.pixels[:],dtype=np.float32).reshape(H0,W0,4)
        zs=[v.co.z for v in me.vertices]; z0,z1=min(zs),max(zs); Hh=z1-z0
        body=np.array([(v.co.x,v.co.y) for v in me.vertices if z0+0.38*Hh<v.co.z<z0+0.52*Hh])   # murs, sous le débord du toit
        bx0,bx1=np.percentile(body[:,0],[4,96]); by0,by1=np.percentile(body[:,1],[4,96])
        print('murs',round(bx0,2),round(bx1,2),round(by0,2),round(by1,2),flush=True)
        ice=bpy.data.materials.new('glace_racines'); ice.use_nodes=True; ib=ice.node_tree.nodes['Principled BSDF']
        ib.inputs['Base Color'].default_value=(0.62**2.2,0.80**2.2,0.95**2.2,1); ib.inputs['Roughness'].default_value=0.2
        me.materials.append(ice); k=len(me.materials)-1; uv=me.uv_layers.active.data; nr=0
        mg=0.0
        for pg in me.polygons:
            c=pg.center
            if c.z>z0+0.42*Hh: continue
            if max(bx0-c.x,c.x-bx1,by0-c.y,c.y-by1)<mg: continue
            u=sum(uv[i].uv[0] for i in pg.loop_indices)/pg.loop_total; w=sum(uv[i].uv[1] for i in pg.loop_indices)/pg.loop_total
            r,g,b,_=px[int((w%1)*(H0-1)),int((u%1)*(W0-1))]
            if r>b+0.08 and g<r*0.85: pg.material_index=k; nr+=1
        print('racines',nr,len(me.polygons),flush=True)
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
                cool(im,cfg.get('sat',0.6),cfg.get('veil',0.12),cfg.get('dark',1.0),cfg.get('gel_vert',False))
    me=o.data; P=[v.co for v in me.vertices]
    mn=V([min(p[i] for p in P) for i in range(3)]); mx=V([max(p[i] for p in P) for i in range(3)]); dim=mx-mn
    k=cfg.get('k') or (cfg['h']/dim.z if 'h' in cfg else cfg['l']/max(dim.x,dim.y))
    off=V(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
    for v in me.vertices: v.co=(v.co-off)*k
    o.location=(0,0,0)
    fp=f"{outdir}/{name}.glb"
    bpy.ops.export_scene.gltf(filepath=fp,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
    print('OK',name,len(me.polygons),'tris',tuple(round(x*k,2) for x in dim),os.path.getsize(fp)//1024,'k',flush=True)
