# Define las formas de los minerales como uniones/restas de poliedros convexos (listas de planos n·x<=d).
import numpy as np, json, itertools, sys
from PIL import Image
R=np.random.RandomState
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def rot(ax,ay,az):
    a,b,c=np.radians([ax,ay,az]); X=np.array([[1,0,0],[0,np.cos(a),-np.sin(a)],[0,np.sin(a),np.cos(a)]]); Y=np.array([[np.cos(b),0,np.sin(b)],[0,1,0],[-np.sin(b),0,np.cos(b)]]); Z=np.array([[np.cos(c),-np.sin(c),0],[np.sin(c),np.cos(c),0],[0,0,1]])
    return Y@X@Z
def move(P,t=(0,0,0),r=(0,0,0)):
    M=rot(*r); t=np.array(t,float); return [(M@n,d+(M@n)@t) for n,d in P]
def box(x,y,z): return [(unit(v),d/2) for v,d in (((1,0,0),x),((-1,0,0),x),((0,1,0),y),((0,-1,0),y),((0,0,1),z),((0,0,-1),z))]
def ngon(n,r,y0,y1,off=0.): # prisma vertical
    P=[(np.array([np.cos(a),0,np.sin(a)]),r) for a in [2*np.pi*(i+off)/n for i in range(n)]]
    return P+[(np.array([0,1.,0]),y1),(np.array([0,-1.,0]),-y0)]
def cone(n,r,y,slope,off=0.,up=1): # planos que cierran hacia arriba (up=1) o abajo desde radio r en altura y
    out=[]
    for i in range(n):
        a=2*np.pi*(i+off)/n; v=np.array([np.cos(a)*slope,up*1.,np.sin(a)*slope]); p=np.array([np.cos(a)*r,y,np.sin(a)*r]); L=np.linalg.norm(v); out.append((v/L,(v/L)@p))
    return out
def crystal(r=.3,h=1.6,tip=.45,base=-.1): # hexagonal con punta
    return ngon(6,r,base,h)+cone(6,r,h-tip,tip/r)
def blob(seed,n,jit,sx=1,sy=1,sz=1,r=.5): # bulto con caras irregulares (elipsoide)
    g=R(seed); out=[]; S=np.array([sx,sy,sz])
    for i in range(n):
        y=1-2*(i+.5)/n; a=i*2.399963+g.uniform(-.25,.25); q=np.sqrt(max(0,1-y*y)); v=np.array([q*np.cos(a),y,q*np.sin(a)])
        m=v/S; k=1/np.linalg.norm(m); out.append((m*k,r*k*(1+g.uniform(-jit,jit))))
    return out
def octa(x,y,z,cut=1.): 
    P=[]
    for s in itertools.product((1,-1),repeat=3):
        v=np.array([s[0]/x,s[1]/y,s[2]/z]); L=np.linalg.norm(v); P.append((v/L,1/L))
    return P+box(2*x*cut,2*y*cut,2*z*cut)
def bevel(s,b=.8): # cubo con aristas matadas
    P=box(s,s,s)
    for v in itertools.product((-1,0,1),repeat=3):
        if sum(map(abs,v))==2: P.append((unit(v),s/2*np.sqrt(2)*b))
    return P
def brilliant(r=.6):
    y=.0
    return ngon(8,r,-1,.23)+cone(8,r,.06,.95*1,off=.5)+cone(8,r*.98,.03,.62)+cone(8,r,-.04,1.25,up=-1)+cone(8,r*.97,-.04,1.0,off=.5,up=-1)
def emerald():
    P=box(.95,3,1.3)+[(unit((a,0,b)),.66) for a in(1,-1) for b in(1,-1)]
    for hw,y,s,up in ((.0,.12,1.,1),(-.09,.26,2.2,1),(.0,-.06,.75,-1)):
        for v,d in (((1,0),.475),((-1,0),.475),((0,1),.65),((0,-1),.65),((.7071,.7071),.66),((.7071,-.7071),.66),((-.7071,.7071),.66),((-.7071,-.7071),.66)):
            n=np.array([v[0]*s,up,v[1]*s]); p=np.array([v[0]*(d+hw),y,v[1]*(d+hw)]); L=np.linalg.norm(n); P.append((n/L,(n/L)@p))
    return P+[(np.array([0,1.,0]),.34),(np.array([0,-1.,0]),.62)]
def ingot(l=1.5,w=.74,h=.4):
    P=[(np.array([0,1.,0]),h),(np.array([0,-1.,0]),0)]
    for v,d in (((1,0),l/2),((-1,0),l/2),((0,1),w/2),((0,-1),w/2)):
        n=np.array([v[0],.28,v[1]]); p=np.array([v[0]*d,0,v[1]*d]); L=np.linalg.norm(n); P.append((n/L,(n/L)@p))
    return P
def disc(n,r,t,bev=.06): # disco de pie (eje Z)
    P=ngon(n,r,-t/2,t/2,off=.5)+cone(n,r-bev,t/2,bev and .9,off=.5)+cone(n,r-bev,-t/2,.9,off=.5,up=-1)
    return move(P,r=(90,0,0))
K={}
K['tosco']=[('+',blob(3,11,.16,1.15,.8,1.0,.55)),('+',move(blob(8,9,.15,1,.9,1,.3),(.5,-.1,.25)))]
K['pepita']=[('+',blob(5,24,.05,1.15,.78,.95,.5)),('+',move(blob(9,18,.05,1,.85,1,.34),(.48,-.06,.2))),('+',move(blob(12,16,.05,1,.9,1,.26),(-.42,-.1,.3)))]
K['laminas']=[('+',ngon(7,.66,-.12,.02)),('+',move(ngon(6,.56,0,.14),(.07,.02,-.05),(5,25,-4))),('+',move(ngon(6,.44,0,.14),(-.06,.17,.06),(-5,50,6))),('+',move(ngon(5,.28,0,.14),(.04,.32,0),(6,10,5)))]
K['cristal']=[('+',crystal(.3,1.6,.5))]
K['drusa']=[('+',crystal(.25,1.55,.45)),('+',move(crystal(.2,1.15,.38),(.12,0,.06),(14,0,-30))),('+',move(crystal(.19,1.05,.36),(-.14,0,.05),(8,0,33))),('+',move(crystal(.17,.85,.3),(0,0,.14),(38,10,0))),('+',move(crystal(.17,.8,.3),(.03,0,-.14),(-36,0,8)))]
K['aguja']=[('+',move(octa(.24,1.0,.24,.95),(0,.55,0))),('+',move(octa(.18,.75,.18,.95),(.16,.36,.05),(12,0,-34))),('+',move(octa(.18,.7,.18,.95),(-.17,.3,.05),(10,0,36))),('+',move(octa(.16,.55,.16,.95),(0,.22,.16),(44,0,0)))]
K['cubos']=[('+',move(bevel(.72,.93),(0,.22,0),(0,18,0))),('+',move(bevel(.5,.93),(.42,.1,.2),(20,40,15))),('+',move(bevel(.42,.93),(-.36,.36,.16),(35,10,30)))]
K['octaedro']=[('+',octa(.55,.75,.55,.86))]
K['brillante']=[('+',brilliant())]
K['esmeralda']=[('+',emerald())]
K['lingotes']=[('+',move(ingot(),(0,0,-.42),(0,3,0))),('+',move(ingot(),(0.05,0,.42),(0,-4,0))),('+',move(ingot(),(0,.4,.02),(0,12,0)))]
K['perla']=[('+',blob(1,80,0,1,1,1,.55))]
K['anillos']=[('+',disc(12,.62,.34)),('-',move(ngon(12,.36,-1,1,off=.5),r=(90,0,0)))]
def branch(t,r,h,w): return ('+',move(ngon(6,w,-.06,h)+cone(6,w,h-w*.7,.8),t,r))
K['coral']=[branch((0,-.1,0),(0,0,0),.75,.15),branch((0,.3,0),(0,0,38),.75,.12),branch((0,.38,0),(8,0,-34),.8,.12),branch((-.28,.62,0),(0,0,-12),.5,.09),branch((.28,.7,.05),(0,0,20),.48,.09),branch((0,.2,.02),(42,20,0),.6,.1)]
K['estrella']=[('+',octa(.85,.2,.2,.98)),('+',octa(.2,.85,.2,.98)),('+',octa(.2,.2,.6,.98)),('+',octa(.4,.4,.34,.9))]
hb=.2
K['corazon']=[('+',move(box(.3,.4,.4),(0,.1,0))),('+',move(disc(14,.36,.42,.07),(-.27,.24,0))),('+',move(disc(14,.36,.42,.07),(.27,.24,0))),('+',[(unit((1,-1.08,0)),.385),(unit((-1,-1.08,0)),.385),(np.array([0,1.,0]),.06),(np.array([0,0,1.]),.21),(np.array([0,0,-1.]),.21),(unit((1,-1.08,1.1)),.40),(unit((-1,-1.08,1.1)),.40),(unit((1,-1.08,-1.1)),.40),(unit((-1,-1.08,-1.1)),.40)])]
K['concha']=[('+',move(octa(.26,.66,.17,.9),(0,.5,0),(0,0,0)))]+[('+',move(octa(.24,.62,.15,.9),(-np.sin(np.radians(a))*.5,np.cos(np.radians(a))*.5-.04,0),(0,0,a))) for a in(-62,-31,31,62)]+[('+',move(box(.6,.2,.26),(0,-.02,0)))]
K['placa']=[('+',ngon(4,.5,-.1,.1)),('+',box(.56,.36,.56))]+[('+',move(box(.12,.1,1.36),(x,0,0))) for x in(-.3,0,.3)]+[('+',move(box(1.36,.1,.12),(0,0,x))) for x in(-.3,0,.3)]
K['engranaje']=[('+',disc(12,.48,.3))]+[('+',move(box(.24,1.36,.24),r=(0,0,a))) for a in(0,45,90,135)]+[('-',move(ngon(10,.22,-1,1),r=(90,0,0)))]
K['gota']=[('+',blob(21,34,.02,.95,.72,.95,.6)),('+',move(ngon(10,.36,0,.62)+cone(10,.36,.12,1.1),(0,.16,0)))]
K['seta']=[('+',ngon(8,.17,-.2,.5)),('+',[p for p in blob(30,40,0,1.1,.85,1.1,.58)]+[(np.array([0,-1.,0]),-.02)])]
K['seta'][1]=('+',move(K['seta'][1][1],(0,.34,0)))
def para(x0,y0,x1,y1,w,t): # tramo inclinado del rayo con extremos horizontales
    d=unit((x1-x0,y1-y0,0)); n=np.array([d[1],-d[0],0]); c=np.array([(x0+x1)/2,(y0+y1)/2,0])
    return [(n,n@c+w),(-n,-n@c+w),(np.array([0,1.,0]),max(y0,y1)),(np.array([0,-1.,0]),-min(y0,y1)),(np.array([0,0,1.]),t),(np.array([0,0,-1.]),t)]
tipP=[(unit((1,-.28,0)),0),(unit((-1,-.52,0)),0)]
K['rayo']=[('+',para(.34,1.2,-.16,.36,.2,.17)),('+',[(np.array([0,1.,0]),.6),(np.array([0,-1.,0]),-.3),(unit((1,.25,0)),.5),(unit((-1,-.25,0)),.5),(np.array([0,0,1.]),.17),(np.array([0,0,-1.]),.17)]),('+',[(unit((1,-.62,0)),unit((1,-.62,0))@np.array([-.3,-.75,0])),(unit((-1,.36,0)),unit((-1,.36,0))@np.array([-.3,-.75,0])),(np.array([0,1.,0]),.5),(np.array([0,0,1.]),.17),(np.array([0,0,-1.]),.17)])]
K['pluma']=[('+',move(octa(.26,.95,.12,.96),(0,.55,0))),('+',move(octa(.2,.62,.1,.96),(.2,.42,0),(0,0,-26))),('+',move(octa(.2,.62,.1,.96),(-.2,.42,0),(0,0,26))),('+',move(octa(.16,.46,.09,.96),(.22,.12,0),(0,0,-42))),('+',move(octa(.16,.46,.09,.96),(-.22,.12,0),(0,0,42))),('+',move(box(.09,.7,.09),(0,-.42,0)))]
K['ojo']=[('+',[(unit((a,b*1.7,0)),.5) for a in(1,-1) for b in(1,-1)]+[(unit((a*.3,b,0)),.42) for a in(1,-1) for b in(1,-1)]+[(np.array([0,0,1.]),.2),(np.array([0,0,-1.]),.2)]+[(unit((a*.6,b*1.2,c*1.2)),.5) for a in(1,-1) for b in(1,-1) for c in(1,-1)]),('-',move(ngon(10,.27,-1,1),r=(90,0,0)))]
K['iris']=[('+',move(ngon(8,.3,-.2,.2)+cone(8,.2,.2,.8)+cone(8,.2,-.2,.8,up=-1),r=(90,0,0)))]
def rough(seed):
    g=R(seed); P=box(1,1,1)
    for v in itertools.product((-1,0,1),repeat=3):
        k=sum(map(abs,v))
        if k==2: P.append((unit(np.array(v)+g.uniform(-.16,.16,3)*(np.array(v)!=0)),g.uniform(.6,.665)))
        if k==3: P.append((unit(np.array(v)+g.uniform(-.25,.25,3)),g.uniform(.69,.76)))
    return P
K['roca']=[('+',rough(4))]
K['roca2']=[('+',rough(11))]
# centrar: cada pieza tendrá su caja; guardamos también la caja para saber el desfase
def inside(P,X): 
    m=np.ones(X.shape[:-1],bool)
    for n,d in P: m&=(X@n<=d+1e-9)
    return m
def verts(P):
    V=[]; N=np.array([n for n,_ in P]); d=np.array([x for _,x in P])
    I=np.array(list(itertools.combinations(range(len(P)),3))); A=N[I]; det=np.linalg.det(A); ok=abs(det)>1e-6
    X=np.linalg.solve(A[ok],d[I][ok][...,None])[...,0]
    return X[(X@N.T<=d+1e-6).all(1)]
def bbox(ops):
    V=np.vstack([verts(P) for o,P in ops if o=='+']); return V.min(0),V.max(0)
def trace(ops,O,D): # rayos contra la CSG (solo + y - convexos) -> t, normal
    best=np.full(len(O),np.inf); nor=np.zeros_like(O); subs=[P for o,P in ops if o=='-']
    def span(P):
        t0=np.full(len(O),-np.inf); t1=np.full(len(O),np.inf); n0=np.zeros_like(O); n1=np.zeros_like(O)
        for n,d in P:
            den=D@n; num=d-O@n
            with np.errstate(divide='ignore',invalid='ignore'): t=num/den
            a=(den<-1e-9)&(t>t0); t0=np.where(a,t,t0); n0[a]=n
            b=(den>1e-9)&(t<t1); t1=np.where(b,t,t1); n1[b]=n
            bad=(abs(den)<=1e-9)&(num<0); t1=np.where(bad,-np.inf,t1)
        return t0,t1,n0,n1
    S=[span(P) for P in subs]
    for o,P in ops:
        if o!='+': continue
        t0,t1,n0,_=span(P); t=t0.copy(); n=n0.copy(); alive=t0<t1
        for s0,s1,_,m1 in S:
            h=alive&(t>=s0-1e-9)&(t<s1); t=np.where(h,s1,t); n[h]=-m1[h]; alive&=t<t1
        u=alive&(t<best); best[u]=t[u]; nor[u]=n[u]
    return best,nor
def render(ops,color,px=230,refl=0.,yaw=25,pitch=18,bg=(38,50,70)):
    lo,hi=bbox(ops); c=(lo+hi)/2; r=np.linalg.norm(hi-lo)/2*1.0
    M=rot(0,yaw,0)@rot(-pitch,0,0); f=M@np.array([0,0,1.]); rt=M@np.array([1.,0,0]); up=M@np.array([0,1.,0]) # cámara en +Z mirando a -Z
    u=np.linspace(-r,r,px); X,Y=np.meshgrid(u,-u); O=(c+X[...,None]*rt+Y[...,None]*up+f*4*r).reshape(-1,3); D=np.tile(-f,(len(O),1))
    t,n=trace(ops,O,D); hit=np.isfinite(t); L=unit((-.5,.9,.7)); I=np.tile(np.array(bg,float),(len(O),1))
    nd=np.clip(n@L,0,1); ref=D-2*(D*n).sum(1,keepdims=True)*n; sky=np.clip(ref[:,1]*.5+.5,0,1); spec=np.clip(ref@L,0,1)**18
    base=np.array(color,float)*(0.42+.65*nd)[:,None]; col=base*(1-refl)+refl*(sky[:,None]*np.array([235,245,255]))+(spec*255*(.15+refl*2.5))[:,None]
    I[hit]=np.clip(col[hit],0,255); return I.reshape(px,px,3).astype(np.uint8)
if __name__=='__main__':
    cols=[(225,228,232),(255,190,140),(60,200,255),(176,72,255),(255,208,40),(255,40,80),(90,255,200)]
    names=list(K); W=7; H=-(-len(names)//W); img=np.zeros((H*230,W*230,3),np.uint8)
    for i,n in enumerate(names):
        y,x=divmod(i,W); img[y*230:y*230+230,x*230:x*230+230]=render(K[n],cols[i%7],refl=.12); print(n,[np.round(v,2).tolist() for v in bbox(K[n])],len(K[n]))
    Image.fromarray(img).save(sys.argv[1])
