import bpy,sys
src,png=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.open_mainfile(filepath=src)
o=[x for x in bpy.data.objects if x.type=='MESH'][0]
b=next(n for n in o.material_slots[0].material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
im=b.inputs['Base Color'].links[0].from_node.image; im.filepath_raw=png; im.file_format='PNG'; im.save()
