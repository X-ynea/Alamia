# pose.py -- <blend> <out.glb|none> <png> <posejson>
import bpy, sys, json, math, mathutils
a=sys.argv[sys.argv.index('--')+1:]; src,outglb,png,posej=a
pose=json.loads(posej)
bpy.ops.wm.open_mainfile(filepath=src)
for o in list(bpy.data.objects):
    if o.name.startswith('WGT') or o.name.startswith('BackItem') or o.type in ('CAMERA','LIGHT'): bpy.data.objects.remove(o)
rig=bpy.data.objects['Hero']
keep=['hero_mesh']+(['hero_hair'] if pose.get('_hair',True) else [])
if 'hero_hair' not in keep: bpy.data.objects.remove(bpy.data.objects['hero_hair'])
_hm=bpy.data.objects['hero_mesh']
for _g in ('RigPorrete','Bone Bow'):
    vg=_hm.vertex_groups.get(_g)
    if vg: vg.remove([v.index for v in _hm.data.vertices if v.co.y<1.0])
for n in keep:
    o=bpy.data.objects[n]
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    m=o.modifiers.new('arm','ARMATURE'); m.object=rig
if 'hero_hair' in keep:
    body=bpy.data.objects['hero_mesh']; hair=bpy.data.objects['hero_hair']
    gi=body.vertex_groups['DEF-head'].index
    hv=[body.matrix_world@v.co for v in body.data.vertices if any(g.group==gi and g.weight>0.5 for g in v.groups)]
    hc=sum(hv,mathutils.Vector())/len(hv); htop=max(v.z for v in hv)
    hp=[hair.matrix_world@v.co for v in hair.data.vertices]; hcc=sum(hp,mathutils.Vector())/len(hp); hmax=max(v.z for v in hp)
    off=pose.get('_hair_off',[0,0.05,-0.12]); hair.location+=mathutils.Vector((hc.x-hcc.x+off[0], hc.y-hcc.y+off[1], htop+0.04-hmax+off[2]))
    print('HAIR', tuple(round(x,2) for x in hair.location))
for b in ('hand.ik.L','hand.ik.R','foot.ik.L','foot.ik.R'): rig.pose.bones[b]['ikfk_switch']=1.0
for bn,v in pose.items():
    if bn.startswith('_'): continue
    x,y,z=v
    pb=rig.pose.bones[bn]; pb.rotation_mode='XYZ'; pb.rotation_euler=(math.radians(x),math.radians(y),math.radians(z))
if '_hips_drop' in pose: rig.pose.bones['torso'].location=(0,0,0); rig.pose.bones['torso'].location[1]-=0; rig.pose.bones['torso'].location=(0,-pose['_hips_drop'],0) if False else (0,0,-pose['_hips_drop'])
bpy.context.view_layer.update()
sc=bpy.context.scene
# bake to static meshes
dg=bpy.context.evaluated_depsgraph_get(); statics=[]
for n in keep:
    o=bpy.data.objects[n]; me=bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    s=bpy.data.objects.new('statue_'+n.split('_')[1],me); s.matrix_world=o.matrix_world.copy(); sc.collection.objects.link(s); statics.append(s)
prop=pose.get('_prop')
if prop:
    hb=rig.pose.bones[prop.get('bone','DEF-hand.R')]
    hand=rig.matrix_world@((hb.head+hb.tail)/2)
    with bpy.data.libraries.load(prop['lib']) as (src_,dst_): dst_.objects=[prop['name']]
    po=dst_.objects[0]; sc.collection.objects.link(po)
    for c in list(po.children): bpy.data.objects.remove(c)
    po.parent=None; po.rotation_mode='XYZ'
    po.rotation_euler=[__import__('math').radians(a) for a in prop.get('rot',[0,-90,0])]
    po.scale=(1,1,1); bpy.context.view_layer.update()
    pts=[po.matrix_world@mathutils.Vector(c) for c in po.bound_box]
    cen=sum(pts,mathutils.Vector())/8; ln=max(p.z for p in pts)-min(p.z for p in pts)
    po.location+=hand-cen+mathutils.Vector((0,0,prop.get('shift',0)*ln))
    po.name='objet'; statics.append(po)
for o in list(bpy.data.objects):
    if o not in statics: bpy.data.objects.remove(o)
# ground at z=0
bpy.context.view_layer.update()
body=[s for s in statics if s.name!='objet']
mnz=min((s.matrix_world@mathutils.Vector(c)).z for s in body for c in s.bound_box)
for s in statics: s.location.z-=mnz
bpy.context.view_layer.update()
H=max((s.matrix_world@mathutils.Vector(c)).z for s in body for c in s.bound_box)
k=pose.get('_height',1.75)/H
for s in statics: s.scale=tuple(x*k for x in s.scale); s.location*=k
bpy.context.view_layer.update()
print('HEIGHT', round(max((s.matrix_world@mathutils.Vector(c)).z for s in body for c in s.bound_box),2))
ice=bpy.data.materials.new('glace'); ice.use_nodes=True; _b=ice.node_tree.nodes['Principled BSDF']; _b.inputs['Base Color'].default_value=(0.75,0.85,0.95,1); _b.inputs['Roughness'].default_value=0.4
for s in statics:
    if s.name!='objet': s.data.materials.clear(); s.data.materials.append(ice)
if outglb!='none':
    bpy.ops.export_scene.gltf(filepath=outglb,export_format='GLB',use_selection=False,export_animations=False)
# render
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
bpy.context.view_layer.update()
pts=[s.matrix_world@mathutils.Vector(c) for s in statics for c in s.bound_box]
mn=mathutils.Vector([min(p[i] for p in pts) for i in range(3)]); mx=mathutils.Vector([max(p[i] for p in pts) for i in range(3)])
ctr=(mn+mx)/2; r=(mx-mn).length
cam.location=ctr+mathutils.Vector((r*0.5,-r*1.2,r*0.35)); cam.rotation_euler=(ctr-cam.location).to_track_quat('-Z','Y').to_euler()
for rot,e in (((0.8,0,0.6),4),((1.2,0,3.6),1.5)):
    l=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); l.data.energy=e; l.rotation_euler=rot; sc.collection.objects.link(l)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.75,0.8,0.88,1); sc.world=w
ice=bpy.data.materials.new('glace'); ice.use_nodes=True; b=ice.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(0.75,0.85,0.95,1); b.inputs['Roughness'].default_value=0.4
for s in statics:
    if s.name!='objet': s.data.materials.clear(); s.data.materials.append(ice)
sc.render.engine='CYCLES'; sc.cycles.samples=12; sc.cycles.use_denoising=False; sc.render.resolution_x=sc.render.resolution_y=320
sc.render.image_settings.file_format='PNG'; sc.render.film_transparent=False; sc.render.resolution_percentage=100; sc.view_settings.view_transform='Standard'; sc.render.use_compositing=False; sc.render.use_sequencer=False; sc.render.filepath=png; bpy.ops.render.render(write_still=True)
if pose.get('_side',True):
    cam.location=ctr+mathutils.Vector((r*1.3,0,r*0.2)); cam.rotation_euler=(ctr-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=png.replace('.png','_cote.png'); bpy.ops.render.render(write_still=True)
print('DIMS',tuple(round(x,2) for x in (mx-mn)))
