# Sépare un lot Meshy en objets : îlots de maillage regroupés quand leurs boîtes (XY) se touchent.
import bpy,sys,bmesh,json
from mathutils import Vector as V
f,out=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
o=[x for x in bpy.data.objects if x.type=='MESH'][0]
bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
me=o.data; bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
# îlots par union-find sur les arêtes
par=list(range(len(bm.verts)))
def fd(a):
    while par[a]!=a: par[a]=par[par[a]]; a=par[a]
    return a
for e in bm.edges:
    a,b=fd(e.verts[0].index),fd(e.verts[1].index)
    if a!=b: par[a]=b
isl={}
for v in bm.verts: isl.setdefault(fd(v.index),[]).append(v.co.copy())
box=[]
for k,p in isl.items():
    box.append([min(q.x for q in p),min(q.z for q in p),max(q.x for q in p),max(q.z for q in p),min(q.y for q in p),max(q.y for q in p),len(p)])
m=0.005
g=list(range(len(box)))
def fg(a):
    while g[a]!=a: g[a]=g[g[a]]; a=g[a]
    return a
for i in range(len(box)):
    for j in range(i+1,len(box)):
        a,b=box[i],box[j]
        if a[0]-m<=b[2] and b[0]-m<=a[2] and a[1]-m<=b[3] and b[1]-m<=a[3]:
            x,y=fg(i),fg(j)
            if x!=y: g[x]=y
cl={}
for i,b in enumerate(box):
    r=fg(i); c=cl.setdefault(r,[1e9,1e9,-1e9,-1e9,1e9,-1e9,0])
    c[0]=min(c[0],b[0]);c[1]=min(c[1],b[1]);c[2]=max(c[2],b[2]);c[3]=max(c[3],b[3]);c[4]=min(c[4],b[4]);c[5]=max(c[5],b[5]);c[6]+=b[6]
L=sorted(cl.values(),key=lambda c:(-round(c[3],1),c[0]))
L=[c for c in L if c[6]>200]
for i,c in enumerate(L): print(i,[round(x,3) for x in c[:6]],c[6])
json.dump(L,open(out,'w'))
