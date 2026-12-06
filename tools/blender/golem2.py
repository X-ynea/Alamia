# Le golem du Gardien (A4), modèle Meshy de l'autrice, riggé et animé (Zombie_Scream).
import bpy,sys,mathutils,os
f,out,H=sys.argv[sys.argv.index('--')+1:]; H=float(H)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; me=[o for o in bpy.data.objects if o.type=='MESH'][0]
arm.name='golem_gardien'; me.name='golem_corps'
d=os.path.dirname(f)
for mat in [s.material for s in me.material_slots if s.material]:
    nt=mat.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for inp in ('Normal','Metallic','Roughness','Alpha'):
        for l in list(b.inputs[inp].links): nt.links.remove(l)
    b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.35
for im in bpy.data.images:
    if im.size[0]>1024: im.scale(1024,1024)
bpy.context.scene.frame_set(1); bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); ev=me.evaluated_get(dg)
zs=[(me.matrix_world@v.co).z for v in me.data.vertices]
h=max(zs)-min(zs); k=H/h
print('rest height',round(h,3),'k',round(k,3))
# échelle portée par la racine (armature Mixamo à 0,01 : on la multiplie, sans l'appliquer, pour garder l'animation intacte)
arm.scale=arm.scale*k; bpy.context.view_layer.update(); print('arm scale',tuple(round(x,4) for x in arm.scale))
OBJ=('scale','location','rotation_euler','rotation_quaternion')
def bags(a):
    out=[]
    for ly in getattr(a,'layers',[]):
        for st in ly.strips:
            out+= [cb.fcurves for cb in st.channelbags]
    if hasattr(a,'fcurves'): out.append(a.fcurves)
    return out
for a in bpy.data.actions:
    a.name='cri'
    for fcs in bags(a):
        for fc in [f for f in fcs if f.data_path in OBJ]:
            print('retire', fc.data_path, fc.array_index, round(fc.keyframe_points[0].co.y,4)); fcs.remove(fc)
bpy.context.scene.frame_set(1); bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); ev=me.evaluated_get(dg); m2=ev.to_mesh()
zz=[(me.matrix_world@v.co) for v in m2.vertices]; print('frame1 z',round(min(p.z for p in zz),2),round(max(p.z for p in zz),2),'x',round(min(p.x for p in zz),2),round(max(p.x for p in zz),2))
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=True,export_image_format='JPEG',export_jpeg_quality=85)
print('OK',os.path.getsize(out)//1024,'k')
