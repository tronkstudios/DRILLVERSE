"""Construcción local sobre la exportación del 17 dic. Solo reemplaza fuentes y añade módulos.
Python 3.14. Rechaza binarios desconocidos. No modifica la exportación ni un destino existente.
"""
from compression import zstd
from pathlib import Path
from construir import ROOT, SRC, NUEVOS, place_path
import hashlib, struct, sys, uuid
from itertools import accumulate

def u(b, pos=0):
    return struct.unpack_from("<I",b,pos)[0]

def pack(n):
    return struct.pack("<I",n)

def columns(b,w):
    n=len(b)//w
    assert n*w==len(b)
    return list(map(bytes,zip(*(b[i*n:(i+1)*n] for i in range(w)))))

def weave(rows):
    return b"".join(map(bytes,zip(*rows)))

def refs(data):
    ints=[int.from_bytes(x,"big") for x in columns(data,4)]
    return list(accumulate((x>>1)^-(x&1) for x in ints))

def encode(values):
    out=[]
    prev=0
    for v in values:
        diff=v-prev
        out.append(((diff<<1)^(diff>>31)).to_bytes(4,"big"))
        prev=v
    return weave(out)

def strings(data):
    items=[]
    i=0
    while i<len(data):
        n=u(data,i)
        i+=4
        items.append(data[i:i+n])
        i+=n
    assert i==len(data)
    return items

def join(items):
    return b"".join(pack(len(x))+x for x in items)

def build(source, dest):
    raw=source.read_bytes()
    assert hashlib.sha256(raw).hexdigest()=="0255c617f709d9ff24ea3de14f427c0d8404f6ddae696d8a67229d42b3d8a048"
    chunks=[]
    ids={}
    names={}
    props={}
    i=32
    while i<len(raw):
        kind,c,n,_=struct.unpack_from("<4sIII",raw,i)
        end=i+16+(c or n)
        chunk=raw[i:end]
        chunks.append(chunk)
        i=end
        if kind not in (b"PRNT",b"INST",b"PROP"):
            continue
        b=zstd.decompress(chunk[16:]) if c else chunk[16:]
        assert len(b)==n
        ix=len(chunks)-1
        if kind==b"PRNT":
            count=u(b,1)
            children=refs(b[5:5+4*count])
            parents=refs(b[5+4*count:])
            parent=dict(zip(children,parents))
            prnt=ix
            continue
        cl=u(b)
        off=8+u(b,4)
        key=b[8:off].decode()
        if kind==b"INST":
            size=u(b,off+1)
            ids[cl]=refs(b[off+5:off+5+4*size])
            if key=="ModuleScript":
                mc=cl
                inst=ix,b[:off+1]
            continue
        blob=b[off+1:]
        if key=="Name":
            names.update(zip(ids[cl],(x.decode() for x in strings(blob))))
        if cl in (38,44,58):
            props[cl,key]=(ix,b[:off+1],blob)
    def path(v):
        parts=[]
        while v!=-1:
            parts.append(names[v])
            v=parent[v]
        return "/".join(reversed(parts))
    paths={path(v):v for v in children if v in names}
    assert len(parent)==count==u(raw,20)
    added=[]
    sources={}
    for f in sorted(SRC.rglob("*.lua")):
        target,_=place_path(f.relative_to(SRC))
        if not target: continue
        if target not in paths:
            if target not in NUEVOS: continue
            folder,name=target.rsplit("/",1)
            ident=max(children)+1+len(added)
            paths[target]=ident
            added.append((ident,paths[folder],name))
        sources[paths[target]]=f.read_bytes()
    assert len(added)==len(NUEVOS) and len(sources)>=145,(len(added),len(sources))
    def write(index,body):
        compressed=zstd.compress(body)
        chunks[index]=chunks[index][:4]+pack(len(compressed))+pack(len(body))+pack(0)+compressed
    newids=[a[0] for a in added]
    old=ids[mc]
    write(inst[0],inst[1]+pack(len(old)+len(added))+encode(old+newids))
    write(prnt,b"\0"+pack(count+len(added))+encode(children+newids)+encode(parents+[a[1] for a in added]))
    seen=set()
    for (cl,key),(index,head,data) in props.items():
        if key=="Source":
            rows=strings(data)
            assert len(rows)==len(ids[cl])
            for j,v in enumerate(ids[cl]):
                if v in sources:
                    rows[j]=sources[v]
                    seen.add(v)
            if cl==mc: rows.extend(sources[v] for v in newids)
            body=join(rows)
        elif cl!=mc: continue
        elif key=="Name": body=data+join([a[2].encode() for a in added])
        elif key=="ScriptGuid": body=data+join([("{"+str(uuid.uuid4()).upper()+"}").encode() for _ in added])
        elif key in ("UniqueId","HistoryId","SourceAssetId","Capabilities","Tags"):
            w=len(data)//len(old)
            rows=columns(data,w)
            for _ in added:
                rows.append(uuid.uuid4().bytes if key=="UniqueId" else bytes(w) if key=="HistoryId" else rows[0])
            body=weave(rows)
        else:
            assert not any(data) and len(data)%len(old)==0,key
            body=data+bytes(len(data)//len(old)*len(added))
        write(index,head+body)
    assert seen|set(newids)==set(sources)
    with dest.open("xb") as out:
        out.write(raw[:20]+pack(count+len(added))+raw[24:32]+b"".join(chunks))
    print(dest, len(sources),"scripts",len(added),"nuevos",dest.stat().st_size,"bytes")

if __name__=="__main__":
    build(ROOT.parent/"drillverse.rbxl",Path(sys.argv[1]))
