import sys,numpy as np
from PIL import Image
src,dst=sys.argv[1:3]
h,s,v=[np.asarray(c).astype(float)/255 for c in Image.open(src).convert('HSV').split()]
H=h*360
w=np.clip((s-0.45)/0.12,0,1)*(H<40)            # bois orange saturé (pas la corde pâle ni le fer)
H2=12.7+(H-29.6)*0.5; S2=s*0.32/0.62; V2=v*0.35/0.80*1.15
H=H*(1-w)+H2*w; s=s*(1-w)+S2*w; v=v*(1-w)+V2*w
Image.merge('HSV',[Image.fromarray(np.clip(x*255,0,255).astype(np.uint8)) for x in ((H%360)/360,s,v)]).convert('RGB').save(dst)
