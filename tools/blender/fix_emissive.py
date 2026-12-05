import json,struct,sys
for f in sys.argv[1:]:
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); rest=b[20+n:]
    ch=False
    for m in j.get('materials',[]):
        if m.get('emissiveFactor')==[1,1,1] and 'emissiveTexture' not in m:
            del m['emissiveFactor']; m.get('extensions',{}).pop('KHR_materials_emissive_strength',None); ch=True
    if not ch: continue
    js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
    out=b'glTF'+struct.pack('<II',2,12+8+len(js)+len(rest))+struct.pack('<I',len(js))+b'JSON'+js+rest
    open(f,'wb').write(out); print('fixed',f.split('/')[-1])
