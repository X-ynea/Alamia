import sys
from PIL import Image, ImageDraw, ImageFont
font, out = sys.argv[1], sys.argv[2]
rows=[("1. Stèle","mau RÉa io idora"),("2. Cloche","tal"),("3. Cloche","aR"),("4. Cloche","mau"),
("5. Registre","oavO ilo. mu oranÉ"),("6. Socle du Nœud","ra uo votan do Lo in"),("7. Barque","ilo atu iévo"),
("A. Pied de la stèle","am RÉa No. am uVLo"),("B. Marge du registre","ra muM sa ô. ra sa ô, saNl"),
("C. Barque d'Ilo","oranÉ muTo ukaro, ra Loota"),("D. Fresque gelée","tav Na MRsé. am Ral."),
("E. Dos du socle","azra MRsé. il zamél azra"),
("8. Grange","idora uR imU munélNa"),("9. Forêt Muette","aroK, Na mu"),("10. Cité des Cloches","ra Na Loota. az sa Rn"),
("11. Hauteurs","Naazra natLé tav sa karan"),("12. Sanctuaire","tav iré alaMa"),("13. Archives d'Orm","alef")]
gf=ImageFont.truetype(font,90); lf=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',26)
im=Image.new('RGB',(1700,140*len(rows)+40),(250,248,242)); d=ImageDraw.Draw(im)
for i,(lab,t) in enumerate(rows):
    y=30+i*140
    d.text((30,y+10),lab,font=lf,fill=(90,90,90)); d.text((30,y+50),t,font=lf,fill=(140,140,140))
    d.text((420,y),t,font=gf,fill=(20,30,60),features=['kern','liga'])
im.save(out)
