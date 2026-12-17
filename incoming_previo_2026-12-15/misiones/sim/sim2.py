# Simulación de la propuesta: robots relativos a tu zona, tablón repetible con niveles,
# cadenas de NPC que dan robots y cajas. Todo el progreso de misiones en "rocas rotas".
import math, random, json
from sim import P, DRILLS, field_rate, robot_field, mine_rate
RAR={'C':.15,'R':.25,'E':.4,'L':.7,'M':1.2}
def run(seed=1, cfg=None, log=False):
    cfg=cfg or {}
    global SRC
    SRC={'activo':0,'escolta':0,'mina':0,'tablón':0}
    rnd=random.Random(seed)
    BOARD_GROW=cfg.get('board_grow',1.5)
    coins=0; drill=0; up={'P':0,'S':0,'B':0}; L=0; slots=3; respL=0; z=0; tm=0; escorts=3
    robots=[]  # [rarity, level]
    tuercas=0; album=0
    events=[]; zone_t=[0]
    gate_goals=[(12,4),(20,8),(30,10),(40,12),(45,15),(50,15),(55,16),(60,18),(65,20),(70,20),(75,22),(80,24)]
    # tablón: 3 tareas de la zona, nivel n -> meta*grow^(n-1); nivel 1 de las 3 = abre la zona siguiente
    board_lvl=[0]*12; board_prog=[0.0]*12
    def board_need(zz,lv):
        b,g=gate_goals[zz]; return (max(b,g/0.12)+25)*BOARD_GROW**lv  # 3 tareas en paralelo ~ esta cantidad de rocas
    # NPC de zona: 5 encargos; tamaño en rocas; Q4-5 de maestría (x2.5)
    npc_q=[0]*12; npc_prog=[0.0]*12
    NPC=[ (0.6,'coins'),(1.0,'caja'),(1.4,'robotR'),(2.2,'caja'),(3.0,'robotE')]
    # Tuerca (principal): un encargo cada vez, avanza con hitos (tamaño en minutos de juego)
    chispa_prog=0.0; chispa_n=0
    gate_open=[False]*12
    def add_robot(r):
        nonlocal tuercas
        if len(robots)<slots: robots.append([r,0]); return 'nuevo'
        worst=min(range(len(robots)),key=lambda i:RAR[robots[i][0]]*(1+.2*robots[i][1]))
        if RAR[r]>RAR[robots[worst][0]]: robots[worst]=[r,0]; tuercas+=20; return 'cambio'
        tuercas+=10*('CREML'.index(r)+1); return 'piezas'
    def caja(zz):
        roll=rnd.random()
        reg=zz//4
        tbl=[('C',.55),('R',.35),('E',.10)] if reg==0 else [('C',.35),('R',.45),('E',.17),('L',.03)] if reg==1 else [('R',.5),('E',.38),('L',.11),('M',.01)]
        acc=0
        for r,p in tbl:
            acc+=p
            if roll<acc: return r
        return tbl[-1][0]
    dt=5; base_rob=lambda: P[z]
    while tm<10*3600:
        dmg=DRILLS[drill][0]*(1+0.1*up['P']); hps=3+0.1*up['S']; cap=25+10*up['B']
        mult=1+0.05*album
        a,rps=field_rate(z,dmg,hps,cap)
        powers=sorted([(base_rob()*RAR[r]*(1+.2*lv)) for r,lv in robots],reverse=True)
        esc=powers[:escorts]; mine=[(p,1.0) for p in powers[escorts:]]
        e=sum(robot_field(z,p,1.0) for p in esc)
        m,_=mine_rate(mine,L,z,6-0.45*respL) if mine else (0,0)
        coins+=(a+e+m)*mult*dt; SRC['activo']+=a*mult*dt; SRC['escolta']+=e*mult*dt; SRC['mina']+=m*mult*dt
        rocks=rps*dt
        # tablón
        board_prog[z]+=rocks
        if board_prog[z]>=board_need(z,board_lvl[z]):
            board_prog[z]=0; board_lvl[z]+=1
            rew=P[z]*cfg.get('brew',180)*cfg.get('bgrow',1.6)**(board_lvl[z]-1)*mult; SRC['tablón']+=rew; coins+=rew; tuercas+=5*board_lvl[z]
            events.append((tm,'tablón z%d nv%d'%(z+1,board_lvl[z])))
            if board_lvl[z]%3==0: events.append((tm,'caja '+add_robot(caja(z))))
        # NPC de zona actual
        for zz in ([z] + ([z-2] if z>=2 else [])):  # maestría de zonas viejas se hace al visitar (aprox: mismo ritmo)
            if npc_q[zz]<5 and (npc_q[zz]<3 or z>=zz+2):
                npc_prog[zz]+= rocks*(1 if zz==z else 0.35)
                size,rw=NPC[npc_q[zz]]
                need=size*(max(gate_goals[zz][0],gate_goals[zz][1]/0.12)+25)
                if npc_prog[zz]>=need:
                    npc_prog[zz]=0; npc_q[zz]+=1; tuercas+=10
                    if rw=='coins': coins+=P[zz]*400*mult
                    elif rw=='caja': events.append((tm,'npc caja '+add_robot(caja(zz))))
                    elif rw=='robotR': events.append((tm,'npc R '+add_robot('R')))
                    elif rw=='robotE': events.append((tm,'npc E '+add_robot('E')))
                    events.append((tm,'npc z%d q%d'%(zz+1,npc_q[zz])))
                    if zz%4==3 and npc_q[zz]==5: events.append((tm,'L '+add_robot('L')))
                    if zz in (2,5,8) and npc_q[zz]==3: slots+=1; events.append((tm,'+1 hueco'))
        # Chispa (repetible), desde zona 3
        if z>=2:
            chispa_prog+=rocks
            if chispa_prog>=60+10*z:
                chispa_prog=0; chispa_n+=1; tuercas+=15
                events.append((tm,'chispa'))
                if chispa_n%4==0: events.append((tm,'chispa caja '+add_robot(caja(z))))
        # niveles de robot con tuercas
        for r in sorted(robots,key=lambda r:-RAR[r[0]]):
            cost=20*1.35**r[1]
            if r[1]<10 and tuercas>=cost: tuercas-=cost; r[1]+=1
        if album<z+1 and board_prog[z]*0.04>1: album=z+1
        # zona siguiente
        if z<11 and board_lvl[z]>=1 and drill>=z+1:
            z+=1; zone_t.append(tm); events.append((tm,'ZONA %d'%(z+1)))
        # compras
        bought=True
        while bought:
            bought=False
            nd=DRILLS[drill+1] if drill+1<len(DRILLS) else None
            if nd and drill+1<=z+1 and coins>=nd[1]:
                coins-=nd[1]; drill+=1; up={'P':0,'S':0,'B':0}; bought=True; events.append((tm,'taladro %d'%(drill+1))); continue
            target=nd[1] if nd and drill+1<=z+1 else 1e30
            base=max(DRILLS[drill][1],20); opts=[]
            for k,pct in (('P',.10),('S',.08),('B',.05)):
                if up[k]<20: opts.append((base*pct*1.15**up[k],k))
            if L<23: opts.append((100*1.9**L,'L'))
            if slots<12 and len(robots)>=slots: opts.append((150*2.0**(slots-3)*(1+z),'slot'))
            if respL<10: opts.append((80*1.6**respL,'resp'))
            if len(robots)<slots: opts.append((DRILLS[z][1]*0.4+40,'shop'))
            opts.sort()
            for cost,k in opts:
                if cost<=coins and cost<=0.35*target:
                    coins-=cost; bought=True
                    if k in up: up[k]+=1
                    elif k=='L': L+=1
                    elif k=='slot': slots+=1
                    elif k=='resp': respL+=1
                    elif k=='shop': robots.append(['C',0]); events.append((tm,'tienda C'))
                    break
        if z==11 and board_lvl[11]>=1 and npc_q[11]>=3: break
        tm+=dt
    return zone_t, events, robots, tm
if __name__=='__main__':
    zt,ev,rb,tm=run()
    print([round(t/60) for t in zt], round(tm/60))
    rew=[t for t,e in ev if not e.startswith('taladro') ]
    ts=sorted(set([t for t,e in ev]))
    gaps=[(b-a)/60 for a,b in zip(ts,ts[1:])]
    print('max hueco min', round(max(gaps),1), 'media', round(sum(gaps)/len(gaps),1), 'eventos', len(ts))
    from collections import Counter
    print(Counter(r[0] for r in rb), [r[1] for r in rb])
