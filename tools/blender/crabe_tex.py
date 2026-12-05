import sys, numpy as np
from PIL import Image, ImageFilter
src,dst=sys.argv[1:3]
im=Image.open(src).convert('RGB').resize((1024,1024),Image.LANCZOS)
a=np.asarray(im).astype(float)/255
h0,s0,v0=[np.asarray(c).astype(float)/255 for c in im.convert('HSV').split()]
H0=h0*360; L=a@[0.299,0.587,0.114]
rng=np.random.default_rng(7)
n=Image.fromarray((rng.random((24,24))*255).astype(np.uint8)).resize((1024,1024),Image.BICUBIC).filter(ImageFilter.GaussianBlur(30))
n=(np.asarray(n).astype(float)/255-0.5)*2
# 1) carapace : teinte selon la nuance d'origine (rouge-brun -> indigo, gris-brun -> bleu acier)
warm=np.clip((25-np.abs(((H0-15+180)%360)-180))/25,0,1)*np.clip(s0/0.35,0,1)   # proche du rouge
hue=203+22*warm+8*n
r=L/np.median(L[L>0.05])
v=np.clip(0.62*r**1.15+0.05*n,0.06,0.97)
sat=np.clip(0.48-0.28*(v-0.6)+0.08*n,0.12,0.7)
# arêtes claires -> givre presque blanc
fr=np.clip((v-0.82)/0.15,0,1); sat=sat*(1-0.7*fr); hue=hue-6*fr
# 2) taches jaunes/vertes (lichen) -> cristaux turquoise vifs
lich=np.clip((s0-0.45)/0.2,0,1)*((H0>45)&(H0<110))
lich=np.asarray(Image.fromarray((lich*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(float)/255
hue=hue*(1-lich)+186*lich; sat=sat*(1-lich)+0.55*lich; v=v*(1-lich)+np.clip(0.9+0.08*n,0,1)*lich
# 3) fissures sombres -> bleu nuit
dk=np.clip((0.12-L)/0.1,0,1); hue=hue*(1-dk)+222*dk; sat=sat*(1-dk)+0.65*dk; v=np.maximum(v*(1-dk)+0.14*dk,0.06)
hsv=[Image.fromarray(np.clip(x,0,255).astype(np.uint8)) for x in ((hue%360)/360*255,sat*255,v*255)]
Image.merge('HSV',hsv).convert('RGB').save(dst)
