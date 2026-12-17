import math, json, sys
P=[1,3,8,20,50,130,330,850,2200,5600,14500,37000]
DRILLS=[(1,0),(3,60),(8,500),(20,3000),(50,15000),(130,60000),(330,220000),(850,750000),(2200,2.4e6),(5600,7.5e6),(14500,22e6),(37000,70e6),(95000,200e6),(240000,600e6)]
HPM=[4,8,14,30,80]; W=[.42,.24,.18,.12,.04]
WALK=1.6; SELL=18
def field_rate(z,dmg,hps,cap):
    t=c=0
    for m,w in zip(HPM,W):
        hp=P[z]*m; hits=math.ceil(hp/dmg-1e-9); t+=w*(hits/hps+WALK); c+=w*hp*(1.1 if m==80 else 1)
    t+= SELL/(cap/4)
    return c/t, 1/t  # coins/s, rocks/s
def robot_field(z,R,I):
    t=c=0
    for m,w in zip(HPM,W):
        hp=P[z]*m; t+=w*(math.ceil(hp/R-1e-9)*I+2.5); c+=w*hp
    return c/t
def mine_rate(robots,L,z,resp):
    t=min(L//2+1,z+1)-1; N=min(5+L,14)
    hp=[P[t]*m*0.6**t for m in HPM]; val=[P[t]*m*(1.1 if m==80 else 1)*0.8**t*(1+0.1*L) for m in HPM]
    avgc=sum(w*v for w,v in zip(W,val)); demand=0
    for R,I in robots:
        tt=sum(w*(math.ceil(h/R-1e-9)*I+3) for w,h in zip(W,hp)); demand+=1/tt
    cap=N/(resp+2.5)
    return min(demand,cap)*avgc, demand>cap
def run(mode, quest_scale=1.0, verbose=False):
    # mode: 'actual' or 'propuesta'
    coins=0; drill=0; up={'P':0,'S':0,'B':0}; L=0; slots=3; respL=0; z=0; tm=0
    robots=[] # (power,interval,escort)
    zone_t=[0]; rewards=[]; album=0; tuercas=0
    # quests needed per zone (rocks broken by player) actual: from Fields
    actual_q=[(12,4,.12),(20,8,.12),(30,10,.12),(40,12,.12),(45,15,.12),(50,15,.12),(55,16,.12),(60,18,.12),(65,20,.12),(70,20,.12),(75,22,.12),(80,24,.12)]
    qprog=0; qdone=False
    lvl_mult=lambda l:1+0.25*l
    rob_lv=[]
    src={'activo':0,'escolta':0,'mina':0,'misiones':0}
    shop_actual=[(1,1.2,40),(4,1.0,300),(15,.8,2500),(50,1.0,20000)]
    dt=5
    nextq_reward_t=0
    while tm<12*3600 and z<11 or (z==11 and tm<12*3600 and len(zone_t)<13):
        dmg=DRILLS[drill][0]*(1+0.1*up['P']); hps=3+0.1*up['S']; cap=25+10*up['B']
        mult=1+0.05*album
        best=max(range(z+1),key=lambda k:field_rate(k,dmg,hps,cap)[0])
        a,rps=field_rate(z,dmg,hps,cap)  # stays in top zone for quests
        esc=[r for r in robots if r[2]]; atmine=[(r[0],r[1]) for r in robots if not r[2]]
        e=sum(robot_field(z,r[0],r[1]) for r in esc)
        m,_=mine_rate(atmine,L,z,6-0.45*respL) if atmine else (0,0)
        inc=(a+e+m)*mult
        coins+=inc*dt; src['activo']+=a*mult*dt; src['escolta']+=e*mult*dt; src['mina']+=m*mult*dt
        # quests (player rocks only)
        qprog+=rps*dt
        b,g,w=actual_q[z]; need=max(b,g/w)*quest_scale + (120*quest_scale)/ (1/ (1/rps)) *0  # mechanic ~ 2 min
        qtime_extra=120*quest_scale
        if not qdone and qprog>=need+qtime_extra*rps:
            qdone=True; rc=P[z]*60*3*mult; coins+=rc; src['misiones']+=rc; rewards.append((tm,'encargos z%d'%(z+1)))
            if mode=='propuesta':
                # zone NPC robot: Raro of this zone guaranteed
                robots.append([P[z]*0.5,1.0,False]); rewards.append((tm,'robot raro z%d'%(z+1)))
        if mode=='propuesta' and qdone is False and qprog>=need*0.5 and not getattr(run,'half%d'%z,False):
            pass
        # album: rare after ~ 1/(0.04*rps) seconds in zone
        if qprog*0.04>=1 and album<z+1: album=z+1
        # unlock next zone
        if z<11 and qdone and drill>=z+1:
            z+=1; zone_t.append(tm); qprog=0; qdone=False; rewards.append((tm,'zona %d'%(z+1)))
            if mode=='propuesta':
                pass
        # purchases (greedy)
        bought=True
        while bought:
            bought=False
            nd=DRILLS[drill+1] if drill+1<len(DRILLS) else None
            if nd and drill+1<=z+1 and coins>=nd[1]:
                coins-=nd[1]; drill+=1; up={'P':0,'S':0,'B':0}; bought=True; rewards.append((tm,'taladro %d'%(drill+1))); continue
            target=nd[1] if nd else 1e30
            opts=[]
            base=max(DRILLS[drill][1],20)
            for k,pct in (('P',.10),('S',.08),('B',.05)):
                if up[k]<20: opts.append((base*pct*1.15**up[k],'up',k))
            if L<23: opts.append((100*1.9**L,'L',None))
            if slots<8: opts.append((150*2.0**(slots-3),'slot',None))
            if respL<10: opts.append((80*1.6**respL,'resp',None))
            if len(robots)<slots:
                if mode=='actual':
                    for i,(pw,iv,pr) in enumerate(shop_actual):
                        opts.append((pr,'rob',(pw,iv)))
                else:
                    # tienda: robot comun de la zona mas alta
                    opts.append((DRILLS[z][1]*0.5+40,'rob',(P[z]*0.3,1.0)))
            # robot upgrades
            for i,r in enumerate(robots):
                if r[3 if len(r)>3 else 0] is not None and len(r)>3 and r[3]<10:
                    pass
            opts.sort(key=lambda o:o[0])
            for cost,kind,k in opts:
                limit = 0.35*target if nd and drill+1<=z+1 else 1e30
                if cost<=coins and cost<=limit:
                    coins-=cost; bought=True
                    if kind=='up': up[k]+=1
                    elif kind=='L': L+=1
                    elif kind=='slot': slots+=1
                    elif kind=='resp': respL+=1
                    elif kind=='rob':
                        if mode=='actual':
                            # buy best affordable shop robot instead of cheapest
                            cands=[s for s in shop_actual if s[2]<=coins+cost]
                            pw,iv,pr=cands[-1]; coins+=cost-pr
                            robots.append([pw,iv,len([r for r in robots if r[2]])<3])
                        else:
                            robots.append([k[0],k[1],len([r for r in robots if r[2]])<3])
                        # replace weakest if full handled by slots
                    break
            # replace weakest robot if better available (propuesta: shop comun)
        # replace robots: keep strongest 'slots'
        robots.sort(key=lambda r:-r[0]/r[1]); 
        for i,r in enumerate(robots): r[2]= i<3
        robots=robots[:slots]
        tm+=dt
    return zone_t, src, rewards, robots, (L,slots,drill)
if __name__=='__main__':
    for mode in ('actual','propuesta'):
        zt,src,rw,rb,st=run(mode)
        print(mode,[round(t/60) for t in zt],{k:'%.1e'%v for k,v in src.items()},st, [round(r[0]) for r in rb])
