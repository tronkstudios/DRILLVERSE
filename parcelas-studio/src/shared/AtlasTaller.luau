-- Arte original de la cabina. Una textura por icono, compartida entre pantallas.
-- Los datos comprimidos viajan dentro del lugar local. No requiere publicar assets.
local Atlas = {}
local sheets = {
 {"coin","bag","power","star"},
 {"drill","sell","mine","robot"},
 {"attack","guard","dodge","especial"},
 {"inventory","map","trophy","capsule"},
}
local aliases = { snowflake="snow", geode="capsule" }
local row,content,images={},{},{}
for i,set in sheets do for _,name in set do row[name]="IconosTaller"..i end end
for i,set in {
 {"home","gem","snow","ticket"},
 {"chest","settings","sound","music"},
 {"heart","lock","up","boost"},
 {"tasks","gift","payout","clock"}
} do for _,name in set do row[name]="IconosPlaza"..i end end
for i,set in {
 {"shop","sword","trade","cart"},
 {"ore","close","arrow","route"},
 {"menu","alert","info","level"},
 {"luck","speed","follow","storage"}
} do for _,name in set do row[name]="IconosRumbo"..i end end
for i,set in {
 {"scrap","vault","megavein","portal"},
 {"talk","unlock","zone","tap"},
 {"comfort","soundOff","nut","rebirth"},
 {"quest","squad","coins","xp"}
} do for _,name in set do row[name]="IconosLeyenda"..i end end
-- Correspondencia con los nombres del inventario y los premios de VeinService.
local minerals={
 "Piedra","Arcilla","Carbón","Cobre",
 "Oro","Musgorita","Corteza","Esporita",
 "Jade","Seta lunar","Concha","Coral rosa",
 "Aguamarina","Ámbar","Perla gigante","Granito",
 "Hierro","Plata","Malaquita","Diamante",
 "Amatista","Fluorita","Cuarzo","Zafiro",
 "Ópalo","Estaño","Plomo","Pirita",
 "Granate","Oro antiguo","Escarcha","Cobalto",
 "Topacio azul","Platino","Corazón helado","Obsidiana",
 "Azufre","Rubí","Magmita","Corazón de lava",
 "Arenisca","Turquesa","Lapislázuli","Cornalina",
 "Ojo del faraón","Nubita","Peridoto","Cuarzo rosa",
 "Celestita","Pluma solar","Chatarra","Circuitos",
 "Acero negro","Titanio","Chip cuántico","Pizarra",
 "Galvanita","Electrum","Cristal de rayo","Ojo del huracán",
 "Engranaje antiguo","Reloj de minero","Fósil de dragón","Corona enterrada",

}
for i,name in minerals do
 local key="m"..i
 aliases[name]=key
 row[key]="IconosMina"..string.char(65+math.floor((i-1)/16))..(1+math.floor((i-1)%16/4))
end
aliases["Estrella enterrada"]="xp"
for i=1,6 do row["r"..i]="MarcoHallazgo"..i end
local extra={}
for i,key in {"bujia1","bujia2","bujia3","bujia4","ventana","indigo","azul","verde","rojo","violeta","ambar"} do
 row[key]="ArteCabina"..i
 extra[key]=if i==5 then 352 elseif i>5 then 242 else 176
end
function Atlas.has(name)
 return row[aliases[name] or name]~=nil
end
-- Centrar la silueta visible dentro de la celda. La posición usa el contorno
-- y, en menor medida, el peso visual del dibujo. No recorta las puntas ni
-- los brillos. Una sola operación de composición por textura, al crearla.
local function centreCell(src,w,h)
 if w~=112 or h~=112 then return src end
 local x0,y0,x1,y1=w,h,0,0
 local cx,cy,mass=0,0,0
 for y=0,h-1 do
  for x=0,w-1 do
   local a=buffer.readu8(src,(y*w+x)*4+3)
   if a>35 then
    x0=math.min(x0,x) y0=math.min(y0,y)
    x1=math.max(x1,x) y1=math.max(y1,y)
    cx+=x*a cy+=y*a mass+=a
   end
  end
 end
 if mass==0 then return src end
 local function shift(lo,hi,centre,length)
  local move=(length-1)*.5-((lo+hi)*.35+centre*.3)
  return math.clamp(math.round(move),-lo,length-1-hi)
 end
 local dx,dy=shift(x0,x1,cx/mass,w),shift(y0,y1,cy/mass,h)
 if dx==0 and dy==0 then return src end
 local dst=buffer.create(w*h*4)
 local left=math.max(-dx,0)
 for y=math.max(-dy,0),math.min(h-1,h-1-dy) do
  buffer.copy(dst,((y+dy)*w+left+dx)*4,src,(y*w+left)*4,(w-math.abs(dx))*4)
 end
 return dst
end
local function read(name)
 local enc=game:GetService("EncodingService")
 local packed=require(script.Parent[row[name]])[name]
 local raw=enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(packed)),Enum.CompressionAlgorithm.Zstd)
 local count=buffer.len(raw)/4
 local width=if name:match("^r%d$") then 546 else (extra[name] or math.sqrt(count))
 local height=count/width
 assert(width>=64 and width<=546 and height>=64 and height<=352 and height%1==0)
 local image=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(width,height)})
 if not image then return nil end
 image:WritePixelsBuffer(Vector2.zero,image.Size,centreCell(raw,width,height))
 images[name]=image
 return Content.fromObject(image)
end
function Atlas.texture(key)
 local name=aliases[key] or key
 if not row[name] then return nil end
 if content[name]==nil then
  local ok,result=pcall(read,name)
  content[name]=(ok and result) or false
 end
 return content[name] or nil
end
function Atlas.new(key)
 local name=aliases[key] or key
 local texture=Atlas.texture(name)
 if not texture then return nil end
 local label=Instance.new("ImageLabel")
 label.BackgroundTransparency=1
 label.ImageContent=texture
 label.ScaleType=Enum.ScaleType.Fit
 label:SetAttribute("Dibujo",name)
 return label
end
return Atlas
