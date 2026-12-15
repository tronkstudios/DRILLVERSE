# Simulación v3: gacha de robotillos (6 rarezas + mutaciones), nivel de jugador sin
# tope, niveles de robot sin tope, misiones que aceleran. Mide cuándo llega el taladro 13
# (abre los mechas) y qué pasa después (crecimiento sin fin).
import math, random, statistics, sys
P=[1,3,8,20,50,130,330,850,2200,5600,14500,37000]
DRILLS=[(1,0),(3,60),(8,500),(20,3000),(50,15000),(130,60000),(330,220000),(850,750000),(2200,2.4e6),(5600,7.5e6),(14500,22e6),(37000,70e6),(95000,200e6),(240000,600e6)]
HPM=[4,8,14,30,80]; W=[.42,.24,.18,.12,.04]
WALK=1.6; SELL=18

# --- gacha
ODDS=[('C',50.0),('PC',30.0),('R',14.0),('E',4.9),('L',1.0),('M',0.1)]
RMULT={'C':.04,'PC':.056,'R':.08,'E':.12,'L':.20,'M':.40}
MUT=[('arcoiris',1/500,5.0),('dorado',1/50,2.0)]
PITY_E=50     # épico o más garantizado cada 50 tiradas sin él
PITY_L=400    # legendario garantizado a las 400 sin él

def field_rate(z,dmg,hps,cap):
    t=c=0
    for m,w in zip(HPM,W):
        hp=P[z]*m; hits=math.ceil(hp/dmg-1e-9); t+=w*(hits/hps+WALK); c+=w*hp*(1.1 if m==80 else 1)
    t+=SELL/(cap/4)
    return c/t,1/t
def robot_field(z,R,I=1.0):
    t=c=0
    for m,w in zip(HPM,W):
        hp=P[z]*m; t+=w*(math.ceil(hp/R-1e-9)*I+2.5); c+=w*hp
    return c/t
def mine_rate(robots,L,z,resp):
    t=min(L//2+1,z+1)-1; N=min(5+L,14)
    hp=[P[t]*m*0.25 for m in HPM]; val=[P[t]*m*0.2*(1+0.1*L) for m in HPM]
    avgc=sum(w*v*4 for w,v in zip(W,val))
    demand=sum(1/sum(w*(math.ceil(h/R-1e-9)*1.0+3) for w,h in zip(W,hp)) for R in robots)
    return min(demand,N/(resp+2.5))*avgc

def run(seed=1, quests=True, payer=False, luck=1.0, hours=8, cfg=None):
    cfg=cfg or {}
    rnd=random.Random(seed)
    coins=0.0; drill=0; up={'P':0,'S':0,'B':0}; L=0; slots=3; respL=0; z=0; tm=0
    robots=[]   # [mult, level]
    tuercas=0; xp=0; plevel=1; album=0
    pity_e=pity_l=0
    drill13=None; zone_t=[0]; events=[]; rolls=0; best=[]
    gate=[(12,4),(20,8),(30,10),(40,12),(45,15),(50,15),(55,16),(60,18),(65,20),(70,20),(75,22),(80,24)]
    board_lvl=[0]*12; board_prog=[0.0]*12
    npc_q=[0]*12; npc_prog=[0.0]*12; chispa=0.0
    cap_cost=lambda: (DRILLS[z][1]*cfg.get('cap',0.12)+30)
    roll_luck=luck*(2 if payer else 1)
    def roll():
        nonlocal pity_e,pity_l,rolls
        rolls+=1; pity_e+=1; pity_l+=1
        r=rnd.random()*100
        # suerte: multiplica E, L, M y quita de C
        odds=[(k,(p*roll_luck if k in('E','L','M') else p)) for k,p in ODDS]
        extra=sum(p for k,p in odds)-100; odds[0]=('C',odds[0][1]-extra)
        acc=0; rar='C'
        for k,p in odds:
            acc+=p
            if r<acc: rar=k; break
        if pity_l>=PITY_L and rar not in('L','M'): rar='L'
        if pity_e>=PITY_E and rar not in('E','L','M'): rar='E'
        if rar in('E','L','M'): pity_e=0
        if rar in('L','M'): pity_l=0
        m=RMULT[rar]
        for name,p,k in MUT:
            if rnd.random()<p*roll_luck: m*=k; break
        return rar,m
    def give(m, tag):
        nonlocal tuercas
        robots.append([m,0]); robots.sort(key=lambda r:-r[0]*(1+0.1*r[1]))
        while len(robots)>slots:
            robots.pop(); tuercas+=10
        events.append((tm,tag))
    def addxp(n):
        nonlocal xp,plevel
        xp+=n
        while xp>=100*plevel:
            xp-=100*plevel; plevel+=1; events.append((tm,'nivel'))
    dt=5
    while tm<hours*3600:
        pbonus=1+0.02*(plevel-1)     # nivel de jugador: +2 % monedas y potencia por nivel
        dmg=DRILLS[drill][0]*(1+0.1*up['P'])*pbonus; hps=3+0.1*up['S']; cap=25+10*up['B']
        mult=(1+0.05*album)*pbonus*(2 if payer else 1)
        a,rps=field_rate(z,dmg,hps,cap)
        pw=[P[z]*m*(1+0.1*lv)*pbonus for m,lv in robots]
        esc=pw[:3]; mine=pw[3:]
        e=sum(robot_field(z,p) for p in esc)
        mi=mine_rate(mine,L,z,6-0.45*respL) if mine else 0
        coins+=(a+e+mi)*mult*dt
        rocks=rps*dt
        if quests:
            board_prog[z]+=rocks
            b,g=gate[z]; need=(max(b,g/0.12)+25)*1.5**board_lvl[z]
            if board_prog[z]>=need:
                board_prog[z]=0; board_lvl[z]+=1
                coins+=P[z]*120*1.3**(board_lvl[z]-1)*mult; tuercas+=5*board_lvl[z]; addxp(30+10*z)
                events.append((tm,'tablón'))
                if board_lvl[z]%3==0: give(roll()[1],'cápsula')
            for zz in ([z]+([z-2] if z>=2 else [])):
                if npc_q[zz]<5 and (npc_q[zz]<3 or z>=zz+2):
                    npc_prog[zz]+=rocks*(1 if zz==z else 0.35)
                    size=[0.6,1.0,1.4,2.2,3.0][npc_q[zz]]
                    if npc_prog[zz]>=size*(max(gate[zz][0],gate[zz][1]/0.12)+25):
                        npc_prog[zz]=0; npc_q[zz]+=1; tuercas+=10; addxp(60+20*zz)
                        rw=npc_q[zz]
                        if rw==2:
                            for _ in range(3): give(roll()[1],'cápsula')
                        elif rw==3: give(RMULT['R'],'robot misión'); slots+= 1 if zz in(2,5,8) else 0
                        elif rw==4:
                            for _ in range(5): give(roll()[1],'cápsula')
                        elif rw==5: give(RMULT['E'] if zz%4!=3 else RMULT['L'],'robot misión')
                        events.append((tm,'misión'))
            if z>=2:
                chispa+=rocks
                if chispa>=60+10*z:
                    chispa=0; tuercas+=15+5*z; addxp(40+10*z); events.append((tm,'chispa'))
        else:
            board_prog[z]+=rocks
            b,g=gate[z]
            if board_lvl[z]==0 and board_prog[z]>=max(b,g/0.12)+25: board_lvl[z]=1
        # niveles de robot sin tope: coste 20*n^1.6 tuercas
        for r in robots:
            c=20*(r[1]+1)**1.6
            if tuercas>=c: tuercas-=c; r[1]+=1
        if album<z+1 and board_prog[z]*0.04>1: album=z+1
        if z<11 and board_lvl[z]>=1 and drill>=z+1:
            z+=1; zone_t.append(tm)
        # compras
        bought=True
        while bought:
            bought=False
            nd=DRILLS[drill+1] if drill+1<len(DRILLS) else None
            limit_z=z+1 if drill<12 else 13
            if nd and drill+1<=limit_z and coins>=nd[1]:
                coins-=nd[1]; drill+=1; up={'P':0,'S':0,'B':0}; bought=True; events.append((tm,'taladro'))
                if drill==12 and drill13 is None: drill13=tm
                continue
            target=nd[1] if nd and drill+1<=limit_z else 1e30
            base=max(DRILLS[drill][1],20); opts=[]
            for k,pct in (('P',.10),('S',.08),('B',.05)):
                if up[k]<20: opts.append((base*pct*1.15**up[k],k))
            if L<23: opts.append((100*1.9**L,'L'))
            if slots<12 and len(robots)>=slots: opts.append((150*2.0**(slots-3)*(1+z),'slot'))
            if respL<10: opts.append((80*1.6**respL,'resp'))
            opts.append((cap_cost(),'cap'))
            opts.sort()
            for cost,k in opts:
                if cost<=coins and cost<=cfg.get('spend',0.35)*target:
                    if k=='cap' and len(robots)>=slots and robots and robots[-1][0]>=RMULT['E']: continue
                    coins-=cost; bought=True
                    if k in up: up[k]+=1
                    elif k=='L': L+=1
                    elif k=='slot': slots+=1
                    elif k=='resp': respL+=1
                    elif k=='cap': give(roll()[1],'cápsula')
                    break
        tm+=dt
    ts=sorted(set(t for t,e in events if t<= (drill13 or tm)))
    gaps=[(b-a)/60 for a,b in zip(ts,ts[1:])] or [0]
    return dict(drill13=drill13, zones=zone_t, rolls=rolls, plevel=plevel, maxgap=max(gaps),
                robots=robots, coins=coins)

if __name__=='__main__':
    def summary(label, **kw):
        res=[run(seed=s, **kw) for s in range(1,31)]
        d=[r['drill13']/60 if r['drill13'] else 999 for r in res]
        d.sort()
        print(f"{label:28s} mechas p10 {d[2]:.0f}  mediana {statistics.median(d):.0f}  p90 {d[27]:.0f} min | tiradas {statistics.median(r['rolls'] for r in res):.0f} | nivel {statistics.median(r['plevel'] for r in res):.0f} | hueco máx {max(r['maxgap'] for r in res):.1f}")
        return res
    cfg={}
    for a in sys.argv[1:]:
        k,v=a.split('='); cfg[k]=float(v)
    base=summary('con misiones', cfg=cfg)
    summary('sin misiones', quests=False, cfg=cfg)
    summary('pagando (x2 monedas, suerte)', payer=True, cfg=cfg)
    r=base[0]; print('zonas', [round(t/60) for t in r['zones']])
