"""Carteles ilustrados, sin Studio: ejecuta el CartelController real sobre piezas de mentira.

Comprueba: imagen, cara, título y chinchetas; que una imagen se comparte entre piezas; y que sin imagen
o sin permiso de EditableImage la pieza no se toca. Uso: py tests/luau/carteles.py
"""
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
source = (ROOT / "studio/src/client/Controllers/CartelController.lua").read_text(encoding="utf-8")
source = source.replace("return CartelController", "").replace("\r\n", "\n")
stub = """
local function inst(class)
    local o = {ClassName=class, kids={}, attrs={}}
    function o:IsA(k) return k==class or (k=="BasePart" and class=="Part") end
    function o:GetAttribute(k) return self.attrs[k] end
    function o:FindFirstChild(n) for _,c in self.kids do if c.Name==n then return c end end end
    return setmetatable(o,{__newindex=function(t,k,v) rawset(t,k,v) if k=="Parent" and v then table.insert(v.kids,t) end end})
end
local Instance={new=inst}
local UDim2={fromScale=function(x,y) return {x=x,y=y} end}
local Vector2={zero={X=0,Y=0},new=function(x,y) return {X=x,Y=y} end}
local Color3={fromRGB=function(...) return {...} end}
local Enum={NormalId={Front="F",Back="B"},SurfaceGuiSizingMode={PixelsPerStud=1},ScaleType={Crop=1},Font={FredokaOne=1},CompressionAlgorithm={Zstd=1}}
local Content={fromObject=function(o) return o end}
local made, allowed, tagged, onAdd, icons, onIcon = 0, true, {}, nil, {}, nil
local raw=buffer.create(1024+8) buffer.writeu32(raw,0,0xFF0000FF) buffer.writeu32(raw,4,0xFF00FF00) buffer.writeu8(raw,1025,1)
local services={
  AssetService={CreateEditableImage=function(_,o) assert(allowed,"sin permiso") made+=1
     return {WritePixelsBuffer=function(_,_,s,b) assert(buffer.len(b)==s.X*s.Y*4 and buffer.readu32(b,0)==0xFF0000FF and buffer.readu32(b,4)==0xFF00FF00) end} end},
  CollectionService={GetTagged=function(_,t) return if t=="CartelDibujado" then tagged else icons end,GetInstanceAddedSignal=function(_,t) return {Connect=function(_,f) if t=="CartelDibujado" then onAdd=f else onIcon=f end end} end},
  EncodingService={Base64Decode=function(_,b) return b end,DecompressBuffer=function() return raw end},
}
local images={mapa={w=4,h=2,data="x"},otro={w=4,h=2,data="x"}}
local Shared={Icons="icons",FindFirstChild=function() return "images" end}
services.ReplicatedStorage={WaitForChild=function() return Shared end}
local game={GetService=function(_,n) return services[n] end}
local pins={}
local function require(m) if m=="images" then return images end
  return {has=function(n) return n=="pinMine" end,new=function(_,n,p) table.insert(pins,{n,p.Position.x,p.Position.y}) end} end
local task={defer=function(f,...) f(...) end,spawn=function(f,...) f(...) end}
"""
cases = """
local function part(attrs) local p=inst("Part") p.attrs=attrs return p end
local a=part({Dibujo="mapa",Cara="Back",Titulo="CANTERA",Pines="pinMine,0.39,0.4;noExiste,0.1,0.1;roto"})
local b, sin, vacia=part({Dibujo="mapa"}), part({Dibujo="nada"}), part({})
tagged={a,sin,vacia}
CartelController.start()
onAdd(b) onAdd(b)
local g=a:FindFirstChild("CartelImagen")
assert(g and g.Face=="B" and g:FindFirstChild("Dibujo").ImageContent and g:FindFirstChild("Titulo").Text=="CANTERA")
assert(#pins==1 and pins[1][2]==0.39 and pins[1][3]==0.4, "solo la chincheta que existe")
assert(#b.kids==1 and b.kids[1].Face=="F" and not b.kids[1]:FindFirstChild("Titulo"))
assert(made==1, "una imagen compartida")
assert(#sin.kids==0 and #vacia.kids==0)
local globo=inst("BillboardGui") globo.attrs={Icono="pinMine"} onIcon(globo)
assert(#pins==2 and pins[2][1]=="pinMine" and pins[2][2]==0.5, "icono suelto")
local raro=inst("BillboardGui") raro.attrs={Icono="noExiste"} onIcon(raro) assert(#pins==2)
allowed=false
local c=part({Dibujo="otro"}) onAdd(c)
assert(#c.kids==0, "sin permiso la pieza queda igual")
print("Carteles OK: imagen compartida, cara, título, chinchetas y alternativa sin permiso")
"""
with tempfile.TemporaryDirectory() as folder:
    path = pathlib.Path(folder) / "carteles.luau"
    path.write_text(stub + source + cases, encoding="utf-8")
    subprocess.run(["luau", str(path)], check=True)
