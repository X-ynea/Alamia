# Recolore une texture de personnage en tons de glace, en gardant ses zones lisibles :
# les tissus clairs deviennent du givre, les cuirs et bois un bleu plus profond, les verts un bleu-vert froid.
import sys, numpy as np
from PIL import Image, ImageFilter
src,dst=sys.argv[1:3]
im=Image.open(src).convert('RGB')
a=np.asarray(im).astype(float)/255
h0,s0,v0=[np.asarray(c).astype(float)/255 for c in im.convert('HSV').split()]
H0=h0*360; L=a@[0.299,0.587,0.114]
rng=np.random.default_rng(3)
n=Image.fromarray((rng.random((20,20))*255).astype(np.uint8)).resize(im.size,Image.BICUBIC).filter(ImageFilter.GaussianBlur(im.size[0]/30))
n=(np.asarray(n).astype(float)/255-0.5)*2
warm=np.clip(s0/0.3,0,1)*((H0<50)|(H0>330))          # cuir, bois, peau
green=np.clip(s0/0.25,0,1)*((H0>=50)&(H0<170))        # pantalons verts
hue=205+12*warm-14*green+5*n
Ln=np.clip((L-np.percentile(L,3))/(np.percentile(L,97)-np.percentile(L,3)+1e-6),0,1)
v=np.clip(0.48+0.5*Ln**0.85+0.03*n,0.25,0.98)
sat=np.clip(0.42-0.32*Ln+0.10*warm+0.04*n,0.08,0.6)
Image.merge('HSV',[Image.fromarray(np.clip(x*255,0,255).astype(np.uint8)) for x in ((hue%360)/360,sat,v)]).convert('RGB').save(dst)
