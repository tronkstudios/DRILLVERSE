import json, sys, itertools
import numpy as np
GAP=0.2; SAME=0.05; MINOV=0.08
def load(p):
    sx,sy,sz,px,py,pz=p[:6]; R=np.array(p[6:15]).reshape(3,3)
    return dict(h=np.array([sx,sy,sz])/2, p=np.array([px,py,pz]), ax=[R[:,0],R[:,1],R[:,2]], tr=p[19], reach=np.abs(R)@(np.array([sx,sy,sz])/2))
def depth(a,b):
    diff=b['p']-a['p']
    best=min(a['reach']+b['reach']-np.abs(diff))
    if best<-GAP: return best
    axes=a['ax']+b['ax']+[np.cross(x,y) for x in a['ax'] for y in b['ax']]
    for ax in axes:
        n=np.linalg.norm(ax)
        if n<0.01: continue
        ax=ax/n
        reach=sum(abs(o['ax'][k]@ax)*o['h'][k] for o in (a,b) for k in range(3))
        best=min(best, reach-abs(diff@ax))
    return best
def faces(o,i):
    out=[]
    for a in range(3):
        u,v=(a+1)%3,(a+2)%3
        for s in (-1,1):
            n=o['ax'][a]*s; c=o['p']+n*o['h'][a]
            out.append(dict(i=i,n=n,d=n@c,c=c,u=o['ax'][u],v=o['ax'][v],hu=o['h'][u],hv=o['h'][v]))
    return out
def overlap(a,b):
    diff=b['c']-a['c']
    for ax in (a['u'],a['v'],b['u'],b['v']):
        reach=a['hu']*abs(a['u']@ax)+a['hv']*abs(a['v']@ax)+b['hu']*abs(b['u']@ax)+b['hv']*abs(b['v']@ax)
        if reach-abs(diff@ax)<MINOV: return False
    return True
def check(parts):
    objs=[load(p) for p in parts]; objs=[o for o in objs if o['tr']<1 and np.linalg.norm(o['h']*2)>0.2]
    n=len(objs); par=list(range(n))
    def find(i):
        while par[i]!=i: par[i]=par[par[i]]; i=par[i]
        return i
    for i in range(n):
        for j in range(i+1,n):
            if depth(objs[i],objs[j])>=-GAP: par[find(i)]=find(j)
    ground={find(i) for i,o in enumerate(objs) if o['p'][1]-o['reach'][1]<=GAP}
    floating=[i for i in range(n) if find(i) not in ground]
    fs=[f for i,o in enumerate(objs) for f in faces(o,i)]
    zf=[]
    for a,b in itertools.combinations(fs,2):
        if a['i']!=b['i'] and np.linalg.norm(a['n']-b['n'])<0.02 and abs(a['d']-b['d'])<SAME and overlap(a,b): zf.append((a['i'],b['i']))
    return objs,floating,zf
if __name__=='__main__':
    d=json.load(open(sys.argv[1] if len(sys.argv)>1 else 'parts.json'))
    tf=tz=0
    for k,v in d.items():
        objs,fl,zf=check(v); tf+=len(fl); tz+=len(zf)
        print(f"{k:12s} piezas {len(objs):3d}  flotantes {len(fl):2d}  caras que parpadean {len(zf):2d}")
        if '-v' in sys.argv:
            for i in fl[:8]: print('   flota', np.round(objs[i]['h']*2,2), np.round(objs[i]['p'],2))
            for a,b in zf[:10]: print('   parpadea', np.round(objs[a]['h']*2,2), np.round(objs[a]['p'],2),'|', np.round(objs[b]['h']*2,2), np.round(objs[b]['p'],2))
    print('TOTAL flotantes',tf,'parpadeos',tz)
