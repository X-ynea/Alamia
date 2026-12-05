# recolor textures by category: <texdir> <outdir> <plan.json>
import sys, os, json, numpy as np
from PIL import Image
texdir,outdir,planf=sys.argv[1:4]; os.makedirs(outdir,exist_ok=True)
info=json.load(open(texdir+'/info.json')); plan=json.load(open(planf))
def rgb2hsv(a):
    r,g,b=a[...,0],a[...,1],a[...,2]; mx=a.max(-1); mn=a.min(-1); d=mx-mn
    h=np.zeros_like(mx); m=d>1e-6
    rc=np.where(m,(mx-r)/np.where(m,d,1),0); gc=np.where(m,(mx-g)/np.where(m,d,1),0); bc=np.where(m,(mx-b)/np.where(m,d,1),0)
    h=np.where(r==mx,bc-gc,np.where(g==mx,2+rc-bc,4+gc-rc)); h=(h/6)%1; h=np.where(m,h,0)
    s=np.where(mx>1e-6,d/np.where(mx>1e-6,mx,1),0); return np.stack([h,s,mx],-1)
def hsv2rgb(x):
    h,s,v=x[...,0],x[...,1],x[...,2]; i=np.floor(h*6).astype(int)%6; f=h*6-np.floor(h*6)
    p=v*(1-s); q=v*(1-s*f); t=v*(1-s*(1-f))
    out=np.zeros(x.shape)
    for k,(R,G,B) in enumerate([(v,t,p),(q,v,p),(p,v,t),(p,q,v),(t,p,v),(v,p,q)]):
        m=i==k; out[...,0]=np.where(m,R,out[...,0]); out[...,1]=np.where(m,G,out[...,1]); out[...,2]=np.where(m,B,out[...,2])
    return out
CLASSES={ # hue ranges in degrees, min sat
 'vert':((55,175),0.12), 'glace':((170,255),0.04), 'pierre':((0,360),0.0), 'bois':((5,50),0.12)}
def mask(hsv,cls,excl=()):
    (h0,h1),smin=CLASSES[cls]; h=hsv[...,0]*360; m=(h>=h0)&(h<=h1)&(hsv[...,1]>=smin)
    if cls=='pierre': m=np.ones(hsv.shape[:2],bool)
    if cls=='glace': m=((h>=h0)&(h<=h1)&(hsv[...,1]>=smin))|((hsv[...,1]<0.12)&(hsv[...,2]>0.6))
    for e in excl: m&=~mask(hsv,e)
    return m&(hsv[...,2]>0.03)
def stats(hsv,m):
    h=hsv[...,0][m]*2*np.pi; return (np.degrees(np.arctan2(np.sin(h).mean(),np.cos(h).mean()))%360, np.median(hsv[...,1][m]), np.median(hsv[...,2][m]))
loaded={}
for key,cfg in plan['models'].items():
    if not (cfg.get('classes') or cfg.get('stats')): continue
    for p in info[key]['imgs']:
        loaded[p]=rgb2hsv(np.asarray(Image.open(p).convert('RGB'),dtype=np.float64)/255)
# targets per class: computed over all models listing the class (unless given)
targets={}
for cls in ('vert','glace','pierre','bois'):
    hs=[];ss=[];vs=[]
    for key,cfg in plan['models'].items():
        if cls not in cfg.get('classes',[])+cfg.get('stats',[]): continue
        for p in info[key]['imgs']:
            m=mask(loaded[p],cls,cfg.get('excl',{}).get(cls,())); 
            if m.sum()>500: h,s,v=stats(loaded[p],m); hs.append(h); ss.append(s); vs.append(v)
    if hs:
        a=np.radians(hs); targets[cls]=[float(np.degrees(np.arctan2(np.sin(a).mean(),np.cos(a).mean()))%360), float(np.median(ss)), float(np.median(vs))]
targets.update(plan.get('targets',{}))
print('TARGETS',{k:[round(x,2) for x in v] for k,v in targets.items()})
out={}
for key,cfg in plan['models'].items():
    cfg.setdefault('classes',[])
    if not cfg['classes']: continue
    var=cfg.get('var',0)
    for p in info[key]['imgs']:
        hsv=loaded[p].copy(); res=hsv.copy()
        for cls in cfg['classes']:
            m=mask(hsv,cls,cfg.get('excl',{}).get(cls,()))
            if m.sum()<200: continue
            h,s,v=stats(hsv,m); th,ts,tv=targets[cls]
            dh=((th+var-h+180)%360-180)/360
            if cls=='pierre':
                res[...,0]=np.where(m,((th+var)/360)%1,res[...,0])
                res[...,1]=np.where(m,np.clip(ts+(hsv[...,1]-s)*0.25,0,1),res[...,1])
            else:
                res[...,0]=np.where(m,(hsv[...,0]+dh)%1,res[...,0])
                res[...,1]=np.where(m,np.clip(hsv[...,1]*(ts/max(s,1e-3)),0,1),res[...,1])
            vk=(tv/max(v,1e-3))**plan.get('v_strength',0.6)
            res[...,2]=np.where(m,np.clip(hsv[...,2]*vk,0,1),res[...,2])
        q=os.path.join(outdir,os.path.basename(p)); Image.fromarray((hsv2rgb(res)*255).round().astype(np.uint8)).save(q); out[p]=q
        print('RC',key,flush=True)
# flat colors for untextured
flat={}
for cls,t in targets.items():
    import colorsys; flat[cls]=list(colorsys.hsv_to_rgb(t[0]/360,t[1],t[2]))
json.dump({'map':out,'targets':targets,'flat':flat},open(os.path.join(outdir,'recolor.json'),'w'),indent=1)
