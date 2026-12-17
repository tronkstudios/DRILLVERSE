# Convierte los iconos de caramelo (256 px) en sprites de 32x32 para Shared/IconSprites.lua.
from PIL import Image
import string, sys
import glob, os
PACK='../drillverse iconos/Pack/PNG/'
# Iconos del pack de josemi (drillverse iconos/Pack/PNG) y, de los antiguos, los que el pack no trae.
files=[(os.path.basename(f)[:-4], f) for f in sorted(glob.glob(PACK+'*.png'))]
files+=[('nut','nut.png'),('check','check.png')]
names=[n for n,_ in files]
paths=dict(files)
letters=string.ascii_letters
out=['-- GENERADO por iconos/sprites.py a partir del pack de iconos (drillverse iconos/Pack/PNG): no editar a mano.',
     '-- Iconos de 32x32. Cada letra es un color de la paleta del icono; "." es transparente.',
     '-- Se usan mientras las imágenes en alta (Icons.IMAGES) no cargan en el juego.','return {']
total=0
N=int(sys.argv[1]) if len(sys.argv)>1 else 32
for n in names:
    im=Image.open(paths[n]).convert('RGBA').resize((N,N),Image.LANCZOS)
    alpha=im.split()[3]
    rgb=Image.new('RGB',im.size,(0,0,0)); rgb.paste(im,mask=alpha)
    q=rgb.quantize(colors=16,method=Image.Quantize.MEDIANCUT)
    pal=q.getpalette()
    px=q.load(); a=alpha.load()
    used={}
    rows=[]
    for y in range(N):
        r=''
        for x in range(N):
            if a[x,y]<110: r+='.'; continue
            i=px[x,y]
            if i not in used: used[i]=letters[len(used)]
            r+=used[i]
        rows.append(r)
    # contar tramos
    for r in rows:
        prev=None
        for ch in r:
            if ch!='.' and ch!=prev: total+=1
            prev=ch
    palette=', '.join(f'{used[i]} = Color3.fromRGB({pal[3*i]}, {pal[3*i+1]}, {pal[3*i+2]})' for i in used)
    out.append(f'\t{n} = {{\n\t\tpalette = {{ {palette} }},\n\t\trows = {{')
    out+= [f'\t\t\t"{r}",' for r in rows]
    out.append('\t\t},\n\t},')
out.append('}')
open('IconSprites.lua','w',encoding='utf8',newline='\n').write('\n'.join(out)+'\n')
print('frames aprox', total, 'media', total//len(names))
