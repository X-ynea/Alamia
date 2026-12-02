import sys
from PIL import Image, ImageDraw, ImageFont
font, out = sys.argv[1], sys.argv[2]
rows=[("1. Stèle","mau Éa io idrao"),("2. Cloche","tal"),("3. Cloche","aR"),("4. Cloche","mau"),
("5. Registre","oavO ilo. mu oranÉ"),("6. Socle du Nœud","imU sa votan do it in"),("7. Barque","ilo atu iévo")]
gf=ImageFont.truetype(font,90); lf=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',26)
im=Image.new('RGB',(1500,140*len(rows)+40),(250,248,242)); d=ImageDraw.Draw(im)
for i,(lab,t) in enumerate(rows):
    y=30+i*140
    d.text((30,y+10),lab,font=lf,fill=(90,90,90)); d.text((30,y+50),t,font=lf,fill=(140,140,140))
    d.text((420,y),t,font=gf,fill=(20,30,60),features=['kern'])
im.save(out)
