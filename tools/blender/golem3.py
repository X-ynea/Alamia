# Le golem du Gardien (A4) avec ses quatre animations Meshy (squelette Mixamo « mixamorig: »).
# Les os sont renommés comme dans la première version du golem (Spine02 en bas, Spine en haut, neck…)
# pour que le code du jeu qui les pilote reste valable.
# Animations gardées : cri (Zombie_Scream), marche (walking_2_inplace), course (run_fast_10_inplace),
# marche_regard (Walk_Slowly_and_Look_Around), attaque (Charged_Upward_Slash, livrée dans un FBX à part).
# Les versions qui avancent (Walking, Running) sont retirées.
# Usage : golem3.py -- principal.fbx sortie.glb 6 [autre_anim.fbx …]
import bpy,sys,os
args=sys.argv[sys.argv.index('--')+1:]; f,out,H=args[:3]; H=float(H); extra=args[3:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
# animations livrées à part : on importe le FBX, on garde son action, on jette son modèle
main=set(bpy.data.objects)
for x in extra:
    bpy.ops.import_scene.fbx(filepath=x)
    for o in [o for o in bpy.data.objects if o not in main]:
        d=o.data; bpy.data.objects.remove(o)
        if d is not None and d.users==0:
            (bpy.data.meshes if isinstance(d,bpy.types.Mesh) else bpy.data.armatures).remove(d)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; me=[o for o in bpy.data.objects if o.type=='MESH'][0]
for o in list(bpy.data.objects):
    if o not in (arm,me): bpy.data.objects.remove(o)
arm.name='golem_gardien'; me.name='golem_corps'
for mat in [s.material for s in me.material_slots if s.material]:
    nt=mat.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha'):
        for l in list(b.inputs[inp].links): nt.links.remove(l)
    b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.35
for im in bpy.data.images:
    if im.size[0]>1024: im.scale(1024,1024)
# noms des os
REN={'Spine':'Spine02','Spine1':'Spine01','Spine2':'Spine','Neck':'neck','HeadTop_End':'head_end'}
def nn(n):
    s=n.replace('mixamorig:','')
    return REN.get(s,s)
old=[b.name for b in arm.data.bones]
# deux passes pour éviter les collisions (Spine2 → Spine alors que Spine existe encore)
for b in arm.data.bones: b.name='tmp__'+b.name
def bags(a):
    r=[]
    for ly in getattr(a,'layers',[]):
        for st in ly.strips: r+=list(st.channelbags)
    return r
for b in arm.data.bones: b.name=nn(b.name[5:])
for vg in me.vertex_groups:
    if vg.name.startswith('mixamorig:') or vg.name.startswith('tmp__'): vg.name=nn(vg.name.replace('tmp__',''))
KEEP={'Zombie_Scream':'cri','walking_2_inplace':'marche','run_fast_10_inplace':'course','Walk_Slowly_and_Look_Around':'marche_regard','Charged_Upward_Slash':'attaque'}
OBJ=('scale','location','rotation_euler','rotation_quaternion')
for a in list(bpy.data.actions):
    key=next((k for k in KEEP if '|'+k+'|' in a.name),None)
    if key is None: bpy.data.actions.remove(a); continue
    a.name=KEEP[key]; a.use_fake_user=True
    for cb in bags(a):
        for fc in list(cb.fcurves):
            if fc.data_path in OBJ: cb.fcurves.remove(fc); continue
            p=fc.data_path
            if p.startswith('pose.bones["'):
                bn=p.split('"')[1]; nb=nn(bn.replace('tmp__',''))
                if nb!=bn: fc.data_path=p.replace('"'+bn+'"','"'+nb+'"')
        for g in cb.groups: g.name=nn(g.name.replace('tmp__',''))
print('bones',[b.name for b in arm.data.bones])
print('actions',[(a.name,tuple(a.frame_range)) for a in bpy.data.actions])
bad=[fc.data_path for a in bpy.data.actions for cb in bags(a) for fc in cb.fcurves if 'mixamorig' in fc.data_path or 'tmp__' in fc.data_path]
print('chemins non renommés',len(bad))
# échelle portée par la racine, comme golem2.py (armature à 0,01 : on la multiplie sans l'appliquer)
zs=[(me.matrix_world@v.co).z for v in me.data.vertices]
k=H/(max(zs)-min(zs)); arm.scale=arm.scale*k; bpy.context.view_layer.update()
print('arm scale',tuple(round(x,4) for x in arm.scale))
if arm.animation_data is None: arm.animation_data_create()
arm.animation_data.action=bpy.data.actions['cri']
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',
    export_image_format='JPEG',export_jpeg_quality=85)
print('OK',os.path.getsize(out)//1024,'k')
