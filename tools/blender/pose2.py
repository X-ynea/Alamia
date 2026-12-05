# pose2.py -- <statue_dec.blend> <out.glb|none> <png> <posejson>
import bpy, sys, json, math, mathutils
from mathutils import Vector as V, Matrix, Euler
a=sys.argv[sys.argv.index('--')+1:]; src,outglb,png,posej=a; pose=json.loads(posej)
bpy.ops.wm.open_mainfile(filepath=src)
body=[o for o in bpy.data.objects if o.type=='MESH'][0]
arm=bpy.data.armatures.new('sq'); rig=bpy.data.objects.new('sq',arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig; bpy.ops.object.mode_set(mode='EDIT')
J={}
def b(n,h,t,p=None):
    e=arm.edit_bones.new(n); e.head=V(h); e.tail=V(t)
    if p: e.parent=arm.edit_bones[p]; e.use_connect=False
b('hips',(0,0,-0.02),(0,0,0.15)); b('spine',(0,0,0.15),(0,0,0.45),'hips'); b('chest',(0,0,0.45),(0,0,0.62),'spine')
b('neck',(0,0,0.62),(0,0,0.70),'chest'); b('head',(0,0,0.70),(0,0,0.95),'neck')
for s,sx in (('L',1),('R',-1)):
    sh=V((0.17*sx,0,0.55)); tip=V((0.53*sx,0,-0.07)); v=tip-sh
    b('upper_arm.'+s,sh,sh+0.45*v,'chest'); b('forearm.'+s,sh+0.45*v,sh+0.82*v,'upper_arm.'+s); b('hand.'+s,sh+0.82*v,tip,'forearm.'+s)
    b('thigh.'+s,(0.1*sx,0,0.0),(0.1*sx,0,-0.44),'hips'); b('shin.'+s,(0.1*sx,0,-0.44),(0.1*sx,0.01,-0.86),'thigh.'+s); b('foot.'+s,(0.1*sx,0.01,-0.86),(0.1*sx,-0.13,-0.93),'shin.'+s)
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active=rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print('GROUPS',len(body.vertex_groups))
# pose: rotations about world axes in rest frame
for bn,(x,y,z) in [(k,v) for k,v in pose.items() if not k.startswith('_')]:
    pb=rig.pose.bones[bn]; Mr=pb.bone.matrix_local.to_3x3()
    R=Euler((math.radians(x),math.radians(y),math.radians(z)),'XYZ').to_matrix()
    pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(Mr.inverted()@R@Mr).to_quaternion()
bpy.context.view_layer.update()
sc=bpy.context.scene; dg=bpy.context.evaluated_depsgraph_get()
me=bpy.data.meshes.new_from_object(body.evaluated_get(dg)); st=bpy.data.objects.new('statue',me); sc.collection.objects.link(st)
for o in list(bpy.data.objects):
    if o is not st: bpy.data.objects.remove(o)
bpy.context.view_layer.update()
pts=[st.matrix_world@V(c) for c in st.bound_box]; mnz=min(p.z for p in pts); H=max(p.z for p in pts)-mnz
k=pose.get('_height',1.75)/H if not pose.get('_keep_scale') else pose.get('_height',1.75)/1.9
st.data.transform(Matrix.Translation(V((0,0,-mnz)))); st.data.transform(Matrix.Scale(k,4))
ice=bpy.data.materials.new('glace_statue'); ice.use_nodes=True; bb=ice.node_tree.nodes['Principled BSDF']
bb.inputs['Base Color'].default_value=tuple(pose.get('_color',[0.62,0.78,0.92]))+(1,); bb.inputs['Roughness'].default_value=0.35
st.data.materials.clear(); st.data.materials.append(ice)
if outglb!='none': bpy.ops.export_scene.gltf(filepath=outglb,export_format='GLB',export_animations=False)
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
bpy.context.view_layer.update()
pts=[st.matrix_world@V(c) for c in st.bound_box]
mn=V([min(p[i] for p in pts) for i in range(3)]); mx=V([max(p[i] for p in pts) for i in range(3)]); ctr=(mn+mx)/2; r=(mx-mn).length
for rot,e in (((0.8,0,0.6),4),((1.2,0,3.6),1.5)):
    l=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); l.data.energy=e; l.rotation_euler=rot; sc.collection.objects.link(l)
w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.75,0.8,0.88,1); sc.world=w
sc.render.engine='CYCLES'; sc.cycles.samples=10; sc.cycles.use_denoising=False; sc.render.resolution_x=sc.render.resolution_y=300; sc.render.image_settings.file_format='PNG'
views=[tuple(pose.get('_view',[0.5,-1.2,0.35]))]+([(1.3,0,0.2)] if pose.get('_side',True) else [])
for i,(dx,dy,dz) in enumerate(views):
    cam.location=ctr+V((r*dx,r*dy,r*dz)); cam.rotation_euler=(ctr-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=png if i==0 else png.replace('.png','_cote.png'); bpy.ops.render.render(write_still=True)
print('H',round(max(p.z for p in pts),2))
