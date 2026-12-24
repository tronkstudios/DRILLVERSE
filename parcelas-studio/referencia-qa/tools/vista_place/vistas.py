import sys,numpy as np,pathlib
R='C:/Users/josem/Desktop/DRILLVERSE/parcelas-studio/'
sys.path[:0]=[R+'tools/regiones',R+'tests/luau','C:/Users/josem/AppData/Local/Temp/claude/s/756302109105/scratchpad']
import rbxl_piezas as L, vista_region as V
d=L.leer(R+'Parcelas-Studio.rbxl'); tr=d[6]; ok=tr<0.6
d=[x[ok] for x in d[:6]]; print(len(d[0]),'piezas')
views={'plaza_alto':((0,150,190),(0,0,10)),'plaza_suelo':((0,16,100),(0,8,0)),'plaza_norte':((0,40,-60),(0,0,-250)),'p1_suelo':((-98,16,-338),(-200,6,-352)),'p1_puesto':((-150,20,-330),(-160,10,-405)),'hub_gacha':((2000,13,-38),(2000,9,-90)),'hub':((2000,20,26),(2000,12,-100)),'hub_alto':((2000,110,90),(2000,0,-90)),
'p1_llegada':((-84,24,-350),(-200,4,-350)),'p1_alto':((-70,95,-300),(-165,0,-355)),
'p2_alto':((70,95,-300),(165,0,-355)),'p3_alto':((-70,95,-560),(-165,0,-615)),
'p7_alto':((-70,60,-1220),(-165,-40,-1275)),'p11_alto':((-70,130,-1880),(-165,30,-1935)),'p10_alto':((70,130,-1640),(165,30,-1695)),'p1_robots':((-180,20,-332),(-222,8,-352))}
pick=sys.argv[2:] or views; out=pathlib.Path(sys.argv[1]); out.mkdir(exist_ok=True)
for n in pick:
    e,l=views[n]; e=np.array(e,float); l=np.array(l,float)
    m=np.linalg.norm(d[0]-(e+l)/2,axis=1)<420
    V.render(tuple(x[m] for x in d),e,l,1600,900).save(out/(n+'.png')); print(n,m.sum())
