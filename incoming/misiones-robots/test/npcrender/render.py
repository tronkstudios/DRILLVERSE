import json, math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
d=json.load(open('parts.json'))
order=list(d.keys())
W,H=360,520; SS=2
yaw=math.radians(float(sys.argv[1]) if len(sys.argv)>1 else 25); pitch=math.radians(12)
# cámara mirando desde -Z (delante del NPC), girada yaw
def view(v):
    x,y,z=v
    x,z = x*math.cos(yaw)-z*math.sin(yaw), x*math.sin(yaw)+z*math.cos(yaw)
    y,z = y*math.cos(pitch)-z*math.sin(pitch), y*math.sin(pitch)+z*math.cos(pitch)
    return np.array([x,y,z])
L=np.array([-0.4,0.8,-0.5]); L/=np.linalg.norm(L)
FACES=[((0,1,3,2),(-1,0,0)),((4,6,7,5),(1,0,0)),((0,4,5,1),(0,-1,0)),((2,3,7,6),(0,1,0)),((0,2,6,4),(0,0,-1)),((1,5,7,3),(0,0,1))]
def draw(id_):
    img=Image.new('RGB',(W*SS,H*SS),(150,200,140))
    dr=ImageDraw.Draw(img)
    # cielo/suelo
    dr.rectangle([0,0,W*SS,H*SS*0.62],fill=(170,215,245))
    polys=[]
    for p in d[id_]:
        sx,sy,sz,px,py,pz=p[:6]; R=np.array(p[6:15]).reshape(3,3); col=np.array(p[15:18]); neon=p[18]; tr=p[19]
        if tr>=1: continue
        corners=[]
        for i in range(8):
            o=np.array([(-1 if i&4==0 else 1)*sx/2,(-1 if i&2==0 else 1)*sy/2,(-1 if i&1==0 else 1)*sz/2])
            corners.append(view(R@o+np.array([px,py,pz])))
        for idx,n in FACES:
            nw=R@np.array(n,float); nv=view(nw)
            if nv[2]>=0: continue  # mira hacia atrás (cámara en -Z mirando +Z)
            pts=[corners[i] for i in idx]
            depth=sum(q[2] for q in pts)/4
            shade=1.0 if neon else 0.45+0.55*max(0,float(nw@L))
            c=tuple(int(min(255,v*255*shade)) for v in col)
            polys.append((depth,pts,c))
    polys.sort(key=lambda t:-t[0])
    sc=42*SS; cx=W*SS/2; cy=H*SS*0.86
    for _,pts,c in polys:
        dr.polygon([(cx+q[0]*sc,cy-q[1]*sc) for q in pts],fill=c,outline=tuple(max(0,v-25) for v in c))
    img=img.resize((W,H),Image.LANCZOS)
    ImageDraw.Draw(img).text((8,6),id_,fill=(20,20,30))
    return img
imgs=[draw(i) for i in order]
cols=7; rows=2
sheet=Image.new('RGB',(W*cols,H*rows))
for k,im in enumerate(imgs): sheet.paste(im,((k%cols)*W,(k//cols)*H))
sheet.save(sys.argv[2] if len(sys.argv)>2 else 'sheet.png')
