import bpy,sys,mathutils
src,tex,out,H=sys.argv[sys.argv.index('--')+1:]; H=float(H)
bpy.ops.wm.open_mainfile(filepath=src)
o=[x for x in bpy.data.objects if x.type=='MESH'][0]; o.name='statue'
mat=o.material_slots[0].material; nt=mat.node_tree; b=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
t=b.inputs['Base Color'].links[0].from_node; t.image=bpy.data.images.load(tex)
b.inputs['Metallic'].default_value=0; b.inputs['Roughness'].default_value=0.3
b.inputs['Emission Strength'].default_value=0
pts=[mathutils.Vector(c) for c in o.bound_box]
mn=mathutils.Vector([min(p[k] for p in pts) for k in range(3)]); mx=mathutils.Vector([max(p[k] for p in pts) for k in range(3)])
k=H/(mx.z-mn.z)
o.data.transform(mathutils.Matrix.Translation(-mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))))
o.data.transform(mathutils.Matrix.Diagonal((k,k,k,1)))
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animations=False,export_image_format='JPEG',export_jpeg_quality=85)
