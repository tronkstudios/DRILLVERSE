import json, sys, itertools
import numpy as np
from verify import load, faces, overlap, SAME
STEP=0.12
def pairs(objs):
    fs=[]
    for i,o in enumerate(objs):
        for k,f in enumerate(faces(o,i)):
            f['axis']=k//2; f['sign']=-1 if k%2==0 else 1; f['area']=f['hu']*f['hv']; fs.append(f)
    # agrupar por normal redondeada
    buckets={}
    for f in fs:
        key=tuple(np.round(f['n']+0.0001,2)); buckets.setdefault(key,[]).append(f)
    out=[]
    for lst in buckets.values():
        lst.sort(key=lambda f:f['d'])
        for x in range(len(lst)):
            a=lst[x]
            for y in range(x+1,len(lst)):
                b=lst[y]
                if b['d']-a['d']>=SAME: break
                if a['i']!=b['i'] and overlap(a,b): out.append((a,b))
    return out
def fix(parts, passes=14):
    objs=[load(p) for p in parts]
    idx=[k for k,o in enumerate(objs) if o['tr']<1]
    vis=[objs[k] for k in idx]
    for _ in range(passes):
        found=pairs(vis)
        if not found: break
        moved=set()
        for a,b in found:
            small = a if a['area']<b['area']-0.001 else b if b['area']<a['area']-0.001 else (a if a['i']>b['i'] else b)
            key=(small['i'],small['axis'],small['sign'])
            if key in moved: continue
            moved.add(key)
            o=vis[small['i']]
            o['h'][small['axis']]+=STEP/2
            o['p']=o['p']+small['n']*STEP/2
            o['reach']=np.abs(np.array(o['ax']).T)@o['h']
    left=len(pairs(vis))
    # volver a escribir
    for k,o in zip(idx,vis):
        parts[k][0:3]=list(o['h']*2); parts[k][3:6]=list(o['p'])
    return left
if __name__=='__main__':
    d=json.load(open('parts.json'))
    for k,v in d.items():
        before=len(pairs([o for o in map(load,v) if o['tr']<1]))
        left=fix(v)
        print(k,'antes',before,'quedan',left)
    json.dump(d,open('parts_fixed.json','w'))
