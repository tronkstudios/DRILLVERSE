"""Lee las piezas (posición, giro, tamaño, color) de un .rbxl guardado. Solo lectura."""
import struct, numpy as np
try:
    from compression import zstd
except ImportError:
    zstd=None
def lz4(b,n):
    o=bytearray(); i=0
    while i<len(b):
        t=b[i]; i+=1; l=t>>4
        if l==15:
            while True:
                x=b[i]; i+=1; l+=x
                if x!=255: break
        o+=b[i:i+l]; i+=l
        if i>=len(b): break
        off=b[i]|b[i+1]<<8; i+=2; m=t&15
        if m==15:
            while True:
                x=b[i]; i+=1; m+=x
                if x!=255: break
        m+=4; s=len(o)-off
        if off>=m: o+=o[s:s+m]
        else:
            for k in range(m): o.append(o[s+k])
    assert len(o)==n; return bytes(o)
def chunks(p):
    d=open(p,'rb').read(); i=32
    while i<len(d):
        name=d[i:i+4].rstrip(b'\0').decode(); c,u=struct.unpack('<II',d[i+4:i+12]); i+=16
        b=d[i:i+(c or u)]; i+=c or u
        if c: b=zstd.decompress(b) if b[:4]==b'\x28\xb5\x2f\xfd' else lz4(b,u)
        yield name,b
        if name=='END': break
def ints(b,n):
    a=np.frombuffer(b[:4*n],np.uint8).reshape(4,n).T.copy(); return a.view('>u4')[:,0].astype(np.uint32)
def floats(b,n):
    v=ints(b,n); v=(v>>1)|((v&1)<<31); return v.astype(np.uint32).view(np.float32)
N=np.array([[1,0,0],[0,1,0],[0,0,1],[-1,0,0],[0,-1,0],[0,0,-1]],float)
def leer(p):
    T={}; 
    for name,b in chunks(p):
        if name=='INST':
            c,l=struct.unpack('<II',b[:8]); cls=b[8:8+l].decode(); n=struct.unpack('<I',b[9+l:13+l])[0]; T[c]={'cls':cls,'n':n}
        elif name=='PROP':
            c,l=struct.unpack('<II',b[:8]); pr=b[8:8+l].decode(); ty=b[8+l]; q=b[9+l:]; t=T[c]; n=t['n']
            if t['cls'] not in ('Part','MeshPart','WedgePart','SpawnLocation','UnionOperation','CornerWedgePart','Seat','TrussPart'): continue
            if pr=='size' and ty==0x0e or pr=='Size' and ty==0x0e: t['size']=np.stack([floats(q[k*4*n:],n) for k in range(3)],1)
            elif pr=='Transparency': t['tr']=floats(q,n)
            elif pr=='Material': t['mat']=ints(q,n)
            elif pr=='Color3uint8': t['col']=np.stack([np.frombuffer(q[k*n:(k+1)*n],np.uint8) for k in range(3)],1)/255
            elif pr=='CFrame':
                R=np.zeros((n,3,3)); i=0
                for k in range(n):
                    r=q[i]; i+=1
                    if r==0: R[k]=np.frombuffer(q[i:i+36],'<f4').reshape(3,3); i+=36
                    else: x,y=N[(r-1)//6],N[(r-1)%6]; R[k]=np.stack([x,y,np.cross(x,y)],1)
                t['rot']=R; t['pos']=np.stack([floats(q[i+k*4*n:],n) for k in range(3)],1)
            elif pr=='Name':
                o=[];i=0
                for k in range(n):
                    L=struct.unpack('<I',q[i:i+4])[0]; o.append(q[i+4:i+4+L].decode('utf8','replace')); i+=4+L
                t['name']=np.array(o,object)
    A=[t for t in T.values() if 'pos' in t and 'size' in t]
    cat=lambda k:np.concatenate([t[k] for t in A])
    return cat('pos').astype(float),cat('rot'),cat('size').astype(float),cat('col'),cat('mat')==288,cat('name'),cat('tr')
