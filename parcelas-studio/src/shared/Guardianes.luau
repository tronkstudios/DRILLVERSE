-- Ocho familias de enemigos. Las medidas del taladro y los nombres de las
-- articulaciones siguen el contrato de CombatService y EnemyView.
local Guardians={}
local C,A,V,RGB=CFrame.new,CFrame.Angles,Vector3.new,Color3.fromRGB
local Neon,Metal,Soft=Enum.Material.Neon,Enum.Material.Metal,Enum.Material.SmoothPlastic
local ink,coal,iron,silver,cream=RGB(17,17,36),RGB(43,39,68),RGB(85,89,131),RGB(191,203,231),RGB(255,230,195)
local gold,amber,ice,ruby,orchid=RGB(255,172,26),RGB(255,198,36),RGB(40,232,255),RGB(206,37,43),RGB(240,60,249)
-- Eje X, Y, alcance, ancho de broca, torso ancho/alto/fondo, cadera y paleta.
local types={
 Grunt={.70,.89,1.46,.414,1.01,.935,.97,.366,RGB(63,66,110),RGB(157,65,231),amber},
 Swarm={.71,.52,1.24,.311,1.116,.758,1,.231,RGB(13,163,174),RGB(245,125,18),amber},
 Charger={.675,.575,1.61,.39,1.022,.88,1.29,.34,RGB(181,42,46),gold,amber},
 Shooter={.50,.95,1.14,.28,.727,.65,.64,.543,RGB(54,143,69),RGB(167,236,48),RGB(155,255,36)},
 Brute={1,1.09,1.6,.56,1.397,1.12,1,.327,RGB(53,42,76),RGB(255,101,28),RGB(255,150,15)},
 Burrower={.70,.55,1.58,.44,1.03,.86,1.06,.231,RGB(122,70,53),gold,ice},
 Shield={.65,.72,1.36,.42,.905,.80,.819,.325,RGB(47,113,196),silver,ice},
 Boss={.84,.64,1.7,.484,1.26,.981,1.01,.377,RGB(101,39,150),gold,orchid},
}
local function mix(c,x) return c:Lerp(ink,x or .4) end
function Guardians.build(look,elite,P)
 local kind=if types[look.kind] then look.kind else "Grunt"
 local t=types[kind]
 local sx,sy,reach,bw,w,h,d,hip=table.unpack(t,1,8)
 local body=t[9]:Lerp(look.body or t[9],.19)
 local trim=t[10]:Lerp(look.accent or t[10],.11)
 local eye=t[11]
 local gemColor=if elite then gold elseif kind=="Grunt" then trim elseif kind=="Charger" then ruby elseif kind=="Brute" then eye elseif kind=="Swarm" then ice else eye
 local dark=mix(body,.5)
 local s=look.size*(if elite then 1.35 else 1)
 local model=Instance.new("Model") model.Name=look.name
 local root=P(model,{Name="Root",Size=V(s,1.6*s,s),CFrame=C(0,.8*s,0),Transparency=1,CanCollide=false,CanTouch=false,CastShadow=false})
 root.PivotOffset=C(0,-.8*s,0)
 model.PrimaryPart=root
 local top=0
 local groups={}
 local function part(parent,name,style,pos,size,color,material)
  local p=P(parent,{Name=name,Talla=style,Size=size*s,CFrame=pos,Color=color,Material=material or Soft,CanCollide=false,CanTouch=false})
  p.Anchored=false p.Massless=true
  local cf=p.ExtentsCFrame
  local half=p.ExtentsSize*.5
  top=math.max(top,cf.Y+math.abs(cf.RightVector.Y)*half.X+math.abs(cf.UpVector.Y)*half.Y+math.abs(cf.LookVector.Y)*half.Z)
  return p
 end
 local function motor(from,to,name,cf)
  local j=Instance.new("Motor6D")
  j.Name=name j.Part0=from j.Part1=to j.C0=from.CFrame:ToObjectSpace(cf) j.C1=to.CFrame:ToObjectSpace(cf) j.Parent=from
 end
 local function bind(from,to)
  local j=Instance.new("WeldConstraint")
  j.Part0=from j.Part1=to j.Parent=to
 end
 local function add(group,name,style,x,y,z,a,b,c,color,rot,mat)
  local p=part(model,if groups[group] then name else group,style,C(x*s,y*s,z*s)*(rot or C()),V(a,b,c),color,mat)
  if groups[group] then bind(groups[group],p) else groups[group]=p end
  return p
 end
 local function bodyPart(name,...)
  -- Un solo eje de movimiento secundario por silueta. No altera los puntos de impacto.
  local extra=(name=="Capa" or name=="Penacho" or name=="Antena" or name=="Señal")
  return add(if extra then "Adorno" else "Body",name,...)
 end
 local function jaw(...) return add("Jaw",...) end
 local function fist(...) return add("Fist",...) end
 local function disc(group,name,x,y,z,r,depth,color,mat)
  return add(group,name,"Rueda",x,y,z,depth,r,r,color,A(0,math.pi/2,0),mat)
 end
 local function jewel(x,y,z,a,b,shade,tilt,roll)
  bodyPart("Cristal","Cristal",x,y,z,a,b,a,shade,A(tilt or 0,0,roll or -x*.65))
 end
 local function sides(fn) fn(-1) fn(1) end
 local function scowl(x,y,z,wide,color)
  bodyPart("Sombra","Visor",x,y,z,wide,wide*.482,.112,ink)
  sides(function(j)
   bodyPart("Ojo","Visor",x+j*wide*.226,y-.004,z-.061,wide*.259,wide*.132,.047,color,A(0,0,j*.43),Neon)
   bodyPart("Ceja","Bisel",x+j*wide*.249,y+wide*.122,z-.068,wide*.536,wide*.117,.097,body,A(0,0,j*.315))
  end)
 end
 local function tusk(group,x,y,z,size,tilt,mat)
  add(group,"Colmillo","Broca",x,y,z,size*.49,size,size*.50,mat or cream,A(-.32,0,tilt))
 end
 local function crown(y,z,width)
  bodyPart("Corona","Rueda",0,y,z,.135,width,width,gold,A(0,0,math.pi/2),Metal)
  for j=-1,1 do
   bodyPart("Almena","Cono",j*width*.35,y+.124,z-width*.25,.154,.232,.137,gold,A(0,0,-.43*j))
   jewel(j*width*.35,y+.242,z-width*.25,.084,.144,orchid,0,-.43*j)
  end
  bodyPart("Joya","Diamante",0,y+.045,z-width*.477,.18,.237,.148,orchid,nil,Neon)
 end
 local function lamp(y,z)
  bodyPart("Foco","Bisel",0,y,z,.292,.222,.187,coal)
  bodyPart("Bisel","Visor",0,y,z-.084,.247,.179,.079,gold)
  bodyPart("Faro","Visor",0,y,z-.124,.175,.131,.045,RGB(255,246,159),nil,Neon)
 end
 local torso=bodyPart("Peto",if kind=="Swarm" or kind=="Burrower" then "Suave" else "Roca",0,hip+h*.5,0,w,h,d,body)
 local topY=hip+h
 local function boot(j)
  local group=if j<0 then "LegL" else "LegR"
  local x=j*w*.271
  if kind=="Swarm" then
   for i=-1,1 do
    add(group,"Pata","Ala",x*1.24,.181,.252*i,.145,.382,.15,coal,A(math.pi+.22*i,0,j*.462))
    add(group,"Rótula","Roca",x*1.127,.314,.252*i,.18,.185,.18,dark)
   end
  else
   local foot=math.clamp(w*.428,.323,.535)
   add(group,"Rodilla","Roca",x,hip*.617,-.012,foot*.857,hip*1.01,foot*.97,dark)
   add(group,"Greba","Suave",x,.118,-.068,foot,.218,foot*1.286,body)
   add(group,"Suela","Bisel",x,.051,-.087,foot*1.03,.096,foot*1.307,ink)
   add(group,"Refuerzo","Bisel",x,.18,-.147,foot*.95,.128,foot*.87,if kind=="Grunt" then iron else trim)
   for i=-1,1,2 do
    add(group,"Garra","Bisel",x+i*foot*.206,.085,-.114-foot*.548,foot*.375,.141,.155,if kind=="Brute" then iron else cream,A(.2,0,0))
   end
  end
  motor(root,groups[group],group.."Joint",C(x*s,hip*s,.02*s))
 end
 sides(boot)
 local jawY,jawZ=hip+.4,-d*.458
 local function mandible(x,y,z,a,b,c,color)
  jaw("Mandíbula","Suave",x,y,z,a,b,c,color)
  jawY,jawZ=y+b*.245,z+c*.386
 end

 if kind=="Grunt" then
  bodyPart("Casco","Roca",0,1.023,-.236,.96,.855,.79,body)
  scowl(0,1.027,-.616,.769,eye)
  mandible(0,.795,-.53,.825,.245,.37,mix(iron,.2))
  for j=-1,1 do jaw("Diente","Bisel",j*.151,.901,-.711,.134,.139,.11,silver,A(.149,0,0)) end
  sides(function(j)
   tusk("Jaw",j*.297,.948,-.646,.236,-j*.418)
   bodyPart("Hombrera","Roca",j*.569,1.014,.016,.562,.607,.715,body)
   bodyPart("Ribete","Bisel",j*.547,1.24,-.111,.433,.121,.428,gold,A(.28,0,-j*.471))
   jewel(j*.49,1.273,.164,.254,.563,trim,.563)
   jewel(j*.263,1.496,.148,.306,.577,trim,.376)
  end)
  jewel(0,1.544,.22,.38,.701,gemColor,.28)
  bodyPart("Insignia","Sello",0,.556,-.456,.41,.299,.12,dark)
  bodyPart("Gema","Diamante",0,.577,-.564,.225,.213,.171,gemColor,nil,Neon)
 elseif kind=="Swarm" then
  bodyPart("Caparazón","Domo",0,.788,.056,1.069,.506,1.041,body)
  disc("Body","Máscara",0,.654,-.417,.638,.223,iron)
  disc("Body","Órbita",0,.641,-.512,.514,.116,ink)
  disc("Body","Iris",0,.638,-.572,.304,.043,amber,Neon)
  disc("Body","Pupila",0,.671,-.601,.173,.035,ink)
  bodyPart("Visera","Bisel",0,.831,-.589,.445,.11,.14,body,A(.22,0,0))
  mandible(0,.411,-.361,.628,.163,.327,dark)
  sides(function(j)
   bodyPart("Antena","Bisel",j*.242,1.063,-.116,.057,.379,.058,coal,A(-.1,0,-j*.447))
   bodyPart("Señal","Bola",j*.326,1.237,-.13,.14,.14,.14,amber,nil,Neon)
   bodyPart("Oreja","Rueda",j*.51,.715,-.12,.107,.253,.251,gold)
   jewel(j*.322,.992,.304,.214,.45,gemColor,.71)
  end)
 elseif kind=="Charger" then
  bodyPart("Testuz","Roca",0,.862,-.548,.897,.797,.635,body)
  bodyPart("Frente","Bisel",0,1.141,-.531,.878,.244,.747,body,A(.181,0,0))
  scowl(0,.903,-.839,.68,eye)
  mandible(0,.632,-.808,.539,.312,.418,mix(ruby,.17))
  sides(function(j)
   jaw("Fosa","Visor",j*.103,.697,-1.023,.095,.073,.04,ink)
   tusk("Jaw",j*.272,.667,-.936,.277,-j*.525)
   bodyPart("Raíz","Rueda",j*.439,1.038,-.625,.197,.278,.303,gold)
   bodyPart("Cuerno","Cono",j*.545,1.149,-.654,.221,.374,.228,cream,A(-.199,0,-j*.662))
   tusk("Body",j*.616,1.401,-.707,.325,j*.321)
   bodyPart("Coraza","Roca",j*.446,.887,.186,.529,.661,.81,body)
  end)
  jaw("Argolla","Aro",0,.591,-1.062,.236,.228,.076,gold,nil,Metal)
  for i=-1,1 do jewel(i*.214,1.203,.35,.302,.524,gemColor,.648) end
 elseif kind=="Shooter" then
  bodyPart("Yelmo","Roca",0,1.353,-.084,.72,.624,.672,body)
  scowl(0,1.376,-.393,.543,amber)
  mandible(0,1.195,-.397,.326,.185,.22,iron)
  disc("Body","Telescopio",.172,1.406,-.479,.38,.219,coal)
  disc("Body","Mira",.172,1.406,-.606,.302,.091,trim)
  disc("Body","Lente",.172,1.406,-.657,.223,.044,mix(body,.19))
  for _,a in {0,math.pi*.5} do
   bodyPart("Retícula","Bisel",.172,1.406,-.685,.033,.192,.023,eye,A(0,0,a),Neon)
  end
  for i=-1,1 do jewel(i*.186,1.693,.096,.20,.529,trim,.261) end
  sides(function(j)
   bodyPart("Collar","Bisel",.25*j,1.068,-.259,.553,.116,.344,trim,A(0,0,.393*j))
   bodyPart("Capa","Ala",j*.37,.882,.307,.51,1.114,.144,body,A(2.611,0,.382*j))
  end)
 end
 if kind=="Brute" then
  disc("Body","Horno",0,.914,-.474,.735,.23,iron,Metal)
  disc("Body","Fuego",0,.914,-.583,.581,.114,eye,Neon)
  for i=-1,1 do
   bodyPart("Rejilla","Bisel",.154*i,.914,-.646,.078,.571,.096,if i==0 then dark else iron)
  end
  bodyPart("Testuz","Roca",0,1.493,-.269,.71,.623,.637,coal)
  scowl(0,1.493,-.562,.484,eye)
  mandible(0,1.346,-.568,.429,.229,.253,RGB(165,127,116))
  sides(function(j)
   tusk("Jaw",.168*j,1.377,-.706,.128,-.24*j)
   jaw("Fosa","Visor",j*.065,1.39,-.703,.06,.044,.024,ink)
   bodyPart("Veta","Roca",j*.744,1.171,0,.91,.799,.867,trim,nil,Neon)
   bodyPart("Basalto","Roca",j*.682,1.39,.02,.854,.578,.877,body,A(.02,0,-.249*j))
   bodyPart("Manguito","Roca",j*.871,1.081,-.156,.747,.58,.87,coal,A(.1,.09,.439*j))
   jewel(j*.252,1.612,.174,.259,.525,trim,.25)
  end)
  jewel(0,1.726,.149,.301,.538,eye,.173)
 elseif kind=="Burrower" then
  bodyPart("Cabeza","Suave",0,.818,-.237,.978,.816,.803,body)
  bodyPart("Casco","Domo",0,1.051,-.144,1.066,.571,.969,gold)
  bodyPart("Ala","Suave",0,1.055,-.231,1.154,.112,1.104,gold)
  lamp(1.195,-.624)
  bodyPart("Correa","Bisel",0,.885,-.203,1.064,.153,.712,coal)
  mandible(0,.554,-.58,.613,.194,.317,dark)
  sides(function(j)
   disc("Body","Gafa",j*.233,.866,-.642,.401,.171,ink)
   disc("Body","Borde",j*.233,.866,-.732,.348,.082,trim)
   disc("Body","Lente",j*.233,.866,-.767,.232,.073,ice,Neon)
   bodyPart("Reflejo","Visor",j*.226-.052,.912,-.809,.056,.091,.022,cream,A(0,0,-.41))
   jaw("Incisivo","Bisel",j*.077,.474,-.771,.126,.159,.124,cream)
   for i=-1,1,2 do bodyPart("Bigote","Bisel",j*.294,.641+i*.045,-.699,.272,.024,.044,cream,A(0,0,i*j*.21)) end
   jewel(j*.301,1.013,.406,.21,.441,ice,.582)
  end)
  bodyPart("Hocico","Suave",0,.664,-.69,.448,.205,.251,cream)
  bodyPart("Nariz","Suave",0,.694,-.82,.246,.162,.148,RGB(241,104,121))
 elseif kind=="Shield" then
  bodyPart("Casco","Suave",0,1.213,-.104,.828,.819,.713,silver)
  bodyPart("Visera","Visor",0,1.205,-.448,.675,.476,.153,ink)
  sides(function(j)
   bodyPart("Ojo","Bisel",j*.117,1.252,-.531,.278,.077,.055,eye,A(0,0,j*.366),Neon)
   bodyPart("Frente","Bisel",j*.182,1.382,-.46,.436,.139,.174,silver,A(0,0,j*.359))
   bodyPart("Hombrera","Roca",j*.509,.931,0,.44,.416,.681,trim)
   jewel(j*.472,1.098,.193,.231,.556,ice,.364)
  end)
  bodyPart("Cruz","Bisel",0,1.138,-.536,.087,.272,.054,eye,nil,Neon)
  mandible(0,1.006,-.291,.633,.169,.407,iron)
  bodyPart("Penacho","Ala",0,1.676,.19,.218,.863,.337,RGB(20,146,238),A(1.201,0,0))
  bodyPart("Soporte","Rueda",0,1.579,-.073,.226,.183,.185,gold)
  bodyPart("Escudo","Sello",0,.784,-.392,.515,.533,.148,trim)
  bodyPart("Gema","Diamante",0,.826,-.489,.298,.36,.19,ice)
 elseif kind=="Boss" then
  bodyPart("Cabeza","Roca",0,1.435,-.119,.84,.713,.667,body)
  scowl(0,1.494,-.431,.631,eye)
  mandible(0,1.292,-.404,.59,.276,.325,iron)
  for i=-1,1 do
   jaw("Barba","Diamante",i*.139,1.259,-.566,.161,.247,.152,silver,A(.144,0,-i*.38))
  end
  sides(function(j)
   bodyPart("Capa","Ala",j*.523,.772,.408,.817,1.38,.203,ruby,A(2.824,0,.399*j))
   bodyPart("Torre","Rueda",j*.679,1.246,.092,.731,.367,.367,body,A(0,0,math.pi/2))
   for i=-1,1,2 do bodyPart("Corona","Rueda",j*.679,1.272+.291*i,.092,.113,.44,.44,gold,A(0,0,math.pi/2)) end
   jewel(j*.678,1.686,.093,.239,.458,orchid,0,0)
   bodyPart("Hombrera","Roca",j*.694,.979,-.16,.562,.452,.567,body)
   bodyPart("Galón","Bisel",j*.744,1.085,-.285,.536,.122,.379,trim,A(.2,0,-j*.362))
  end)
  for i=0,4 do
   local r=i*math.pi*.4
   bodyPart("Estrella","Ala",math.sin(r)*.138,.853+math.cos(r)*.138,-.556,.292,.529,.134,gold,A(0,0,-r))
  end
  bodyPart("Corazón","Diamante",0,.882,-.642,.322,.466,.223,orchid,nil,Neon)
  crown(1.737,-.117,.798)
 end
 -- Emblemas de zona, siempre unidos al torso. Las élites llevan oro y se distinguen a distancia.
 local theme=look.theme
 local species=look.species
 local cap=if kind=="Grunt" then 1.329 elseif kind=="Swarm" then .989 elseif kind=="Charger" then 1.184 else topY
 if species=="mushroom" or (theme==2 and (kind=="Swarm" or kind=="Grunt")) then
  bodyPart("Seta","Domo",0,cap+.018,-.015,.714,.33,.693,RGB(224,52,68))
  for i=-1,1 do bodyPart("Mota","Bola",i*.201,cap+(if i==0 then .145 else .088),-.134,.104,.074,.104,cream) end
 elseif species=="crab" or species=="crabKing" or theme==3 then
  sides(function(j) jewel(j*.391,topY+.014,.32,.153,.442,RGB(252,98,115),.653) end)
 elseif species=="bee" then
  sides(function(j) bodyPart("Ala","Ala",j*.523,topY,.316,.429,.769,.127,cream,A(.491,0,-.682*j)) end)
 elseif species=="hen" then
  for i=-1,1 do bodyPart("Cresta","Roca",0,cap+.092,i*.183,.147,.271,.24,ruby) end
 elseif species=="boar" then
  sides(function(j) tusk("Jaw",j*.305,jawY+.068,jawZ-.28,.312,-.53*j) end)
 elseif species=="turtle" then
  bodyPart("Coraza","Roca",0,hip+h*.6,d*.436,w,1.102*h,.53,RGB(60,139,92))
 elseif (species=="mole" or theme==6 or theme==4) and kind~="Burrower" and kind~="Boss" then
  lamp(topY-.009,-d*.327)
 elseif theme and theme>4 and kind~="Boss" then
  sides(function(j) jewel(j*w*.35,topY-.022,.352,.19,.44,look.accent or eye,.667) end)
 end
 if (elite or look.king) and kind~="Boss" then
  sides(function(j)
   bodyPart("Hombrera dorada","Roca",sx*j,sy+.205,-.07,bw*1.28,bw*.537,bw*1.32,gold,A(0,0,-j*.312))
  end)
  if look.king then crown(cap+.163,-.071,.741) end
 end
 motor(root,groups.Body,"BodyJoint",C(0,hip*s,0))
 if groups.Adorno then
  local pivot=if kind=="Swarm" then V(0,.914,-.123) elseif kind=="Shield" then V(0,1.58,-.068) else V(0,topY-.122,.295)
  motor(groups.Body,groups.Adorno,"AdornoJoint",C(pivot*s))
 end
 motor(root,groups.Jaw,"JawJoint",C(0,jawY*s,jawZ*s))
 -- Brazos, armas y mandíbula tienen motores separados. Cada broca se mueve desde el manguito.
 local bitLen=if kind=="Swarm" then .594 elseif kind=="Charger" then .721 elseif kind=="Brute" then .812 else reach*.517
 local z=bitLen-reach
 local width=bw*(if kind=="Shooter" then 1.18 else 1.12)
 for _,j in {-1,1} do
  local group=if j<0 then "Arm" else "Fist"
  add(group,"Brazo","Suave",j*(sx-.052),sy,z*.314,width*.824,width*.864,-z*.875,dark)
  add(group,"Hombro","Roca",j*(sx-.071),sy+.067,-.062,width*1.09,width*1.121,width*1.219,body)
  disc(group,"Guante",j*sx,sy,z+.196,width*1.106,.324,body)
  disc(group,"Brazal",j*sx,sy,z+.05,width*1.157,.133,if kind=="Grunt" then iron else gold,Metal)
  motor(root,groups[group],group.."Joint",C(j*(sx-.073)*s,sy*s,.032*s))
 end
 if kind=="Swarm" or species=="crab" or species=="crabKing" then
  for _,j in {-1,1} do
   fist("Pinza","Ala",sx+j*.134,sy,z-.122,.171,.403,.213,RGB(251,127,29),A(-1.571,0,j*.45))
   fist("Púa","Broca",sx+j*.14,sy-.021,z-.318,.151,.22,.148,RGB(242,100,11),A(-1.82,0,j*.53))
  end
 elseif kind=="Shooter" then
  disc("Fist","Cañón",sx,sy,z-.254,.396,.786,dark)
  disc("Fist","Boquilla",sx,sy,z-.591,.417,.235,silver,Metal)
  disc("Fist","Plasma",sx,sy,z-.712,.288,.068,eye,Neon)
  for _,j in {-1,1} do fist("Luz","Bisel",sx+j*.19,sy,z-.241,.051,.098,.387,eye,nil,Neon) end
 elseif kind=="Shield" then
  local x=sx+.042
  fist("Escudo","Sello",x,sy,z-.12,.938,1.176,.214,gold)
  fist("Panel","Sello",x,sy,z-.22,.805,1.046,.097,body)
  fist("Gema","Diamante",x,sy,z-.336,.478,.83,.183,ice)
  fist("Poder","Diamante",x,sy,z-.424,.263,.57,.101,eye,nil,Neon)
  for _,j in {-1,1} do for _,k in {-1,1} do
   disc("Fist","Remache",x+.326*j,sy+.318*k,z-.281,.082,.041,cream)
  end end
 elseif kind=="Burrower" then
  for j=-1,1 do
   fist("Zarpa","Broca",sx+.138*j,sy-.08,z-.21,.162,.602,.192,silver,A(-1.961,0,-.137*j),Metal)
  end
 else
  local p=if kind=="Brute" then gold elseif kind=="Boss" then body else mix(body,.1)
  local sw=width*(if kind=="Brute" then 1.237 else 1.145)
  fist("Puño","Bisel",sx+.041,sy,z-.142,sw,sw*.82,.42,p,A(.192,0,-.097))
  for j=-1,1 do
   fist("Nudillo","Bisel",sx+.04+sw*.313*j,sy-.063,z-.32,sw*.303,sw*.64,sw*.411,p,A(.253,0,-.085))
  end
  fist("Pulgar","Bisel",sx-sw*.389,sy-.079,z-.185,sw*.32,sw*.47,sw*.476,p,A(-.393,.224,.247))
 end
 local bit=Instance.new("Model") bit.Name="Bit" bit.Parent=model
 local cf=C(-sx*s,sy*s,z*s)
 local hub=part(bit,"Hub","Rueda",cf*A(0,math.pi*.5,0),V(.09,bw,bw),iron,Metal)
 bit.PrimaryPart=hub
 local l=bitLen/1.093
 local axis=A(-math.pi*.5,0,0)
 local center=cf*C(0,0,-l*s*.5)*axis
 bind(hub,part(bit,"Cono","Broca",center,V(bw,l,bw),iron,Metal))
 bind(hub,part(bit,"Hélice","Rosca",center,V(bw*1.084,l*.973,bw),silver,Metal))
 bind(hub,part(bit,"Punta","Broca",cf*C(0,0,-l*s*1.008)*axis,V(bw*.215,l*.17,bw*.215),gemColor,Neon))
 motor(groups.Arm,hub,"Spin",cf)
 local tip=Instance.new("Attachment") tip.Name="Tip" tip.CFrame=root.CFrame:ToObjectSpace(C(-sx*s,sy*s,-reach*s)) tip.Parent=root
 model:SetAttribute("Size",s) model:SetAttribute("Height",top) model:SetAttribute("TipAhead",reach*s)
 model:SetAttribute("TipSide",sx*s) model:SetAttribute("Guardian",kind)
 return model
end
return Guardians
